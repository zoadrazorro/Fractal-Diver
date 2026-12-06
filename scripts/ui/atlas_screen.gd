extends Control
## Abyss Atlas Terminal Overlay (GDD §21.2, §23 M7):
## Toggled via "atlas" input action ([M]) or open()/close()/toggle().
## Renders the ±1500 m Abyss Disc with polar range rings, sonar-painted dithered
## sectors, fixed DiscLayout landmarks, known deposits (+ respawn timers),
## route/ghost paths, sub position, and right-hand charting telemetry & zoom.

signal closed

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")
const SkillTreesScript := preload("res://scripts/fitting/skill_trees.gd")

const DISC_RADIUS_M := AbyssField.MAP_RADIUS_M
const CHART_ANGULAR_BINS := 12
const CHART_RADIAL_BINS := 4
const CHART_TOTAL_PER_DISC := CHART_ANGULAR_BINS * CHART_RADIAL_BINS
const ZOOM_LEVELS: Array[float] = [1.0, 1.5, 2.0]
const RING_RADII_M: Array[float] = [500.0, 1000.0, 1500.0]

var sub: Node2D
var deposits: Node2D
var blocked_nodes: Array[Control] = []

var zoom_idx := 0:
	set(v):
		zoom_idx = clampi(v, 0, ZOOM_LEVELS.size() - 1)
		if is_equal_approx(ZOOM_LEVELS[zoom_idx], 1.0):
			_pan_m = Vector2.ZERO
		else:
			_pan_m = _clamp_pan(_pan_m)
		queue_redraw()

var zoom: float:
	get:
		return ZOOM_LEVELS[zoom_idx]
	set(v):
		var best_i := 0
		var best_d := INF
		for i in ZOOM_LEVELS.size():
			var d := absf(ZOOM_LEVELS[i] - v)
			if d < best_d:
				best_d = d
				best_i = i
		zoom_idx = best_i

var _paused_by_me := false
var _pan_m := Vector2.ZERO
var _dragging := false
var _drag_last := Vector2.ZERO
var _map_rect := Rect2()
var _map_center := Vector2.ZERO
var _disc_radius_px := 100.0
var _scrolls: Dictionary = {}
var _scroll_zones: Array[Dictionary] = []
var _click_actions: Array[Dictionary] = []
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = _get_font()
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _get_font() -> Font:
	if _font != null:
		return _font
	var tree := get_tree()
	if tree != null:
		var pal := tree.root.get_node_or_null("Palette")
		if pal != null:
			var mf: Variant = pal.get("mono_font")
			if mf is Font:
				_font = mf as Font
				return _font
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"DejaVu Sans Mono", "Liberation Mono", "Noto Sans Mono",
		"Ubuntu Mono", "Consolas", "Courier New", "monospace",
	])
	_font = sf
	return _font


func _game() -> Node:
	var tree := get_tree()
	return tree.root.get_node_or_null("Game") if tree != null else null


func _depth() -> Node:
	var tree := get_tree()
	return tree.root.get_node_or_null("Depth") if tree != null else null


func _g_get(prop: String, fallback: Variant = null) -> Variant:
	var g := _game()
	if g == null:
		return fallback
	var v: Variant = g.get(prop)
	return v if v != null else fallback


func _is_blocked() -> bool:
	if bool(_g_get("docked", false)):
		return true
	for n in blocked_nodes:
		if n != null and is_instance_valid(n) and n.visible:
			return true
	return false


func toggle() -> void:
	if visible:
		close()
	elif not _is_blocked():
		open()


func open() -> void:
	if visible or _is_blocked():
		return
	_dragging = false
	_scrolls.clear()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var tree := get_tree()
	if tree != null and not tree.paused:
		tree.paused = true
		_paused_by_me = true
	else:
		_paused_by_me = false
	queue_redraw()


func close() -> void:
	if not visible:
		return
	_dragging = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var tree := get_tree()
	if _paused_by_me and tree != null:
		tree.paused = false
		_paused_by_me = false
	closed.emit()
	queue_redraw()


func set_zoom_index(idx: int) -> void:
	var prev_idx := zoom_idx
	zoom_idx = clampi(idx, 0, ZOOM_LEVELS.size() - 1)
	if prev_idx == 0 and zoom_idx > 0 and _pan_m == Vector2.ZERO and sub != null and is_instance_valid(sub):
		_pan_m = _clamp_pan(sub.position / AbyssField.PX_PER_M)
	queue_redraw()


func zoom_in() -> void:
	set_zoom_index(zoom_idx + 1)


func zoom_out() -> void:
	set_zoom_index(zoom_idx - 1)


func reset_view() -> void:
	_pan_m = Vector2.ZERO
	zoom_idx = 0
	queue_redraw()


func _clamp_pan(pan: Vector2) -> Vector2:
	if is_equal_approx(zoom, 1.0):
		return Vector2.ZERO
	var max_pan := DISC_RADIUS_M * (1.0 - 0.55 / zoom)
	if pan.length() > max_pan:
		return pan.normalized() * max_pan
	return pan


func _is_key(event: InputEvent, code: Key) -> bool:
	if not (event is InputEventKey):
		return false
	var k := event as InputEventKey
	return k.physical_keycode == code or k.keycode == code


func _action_or_key(event: InputEvent, action: StringName, fallback_key: Key) -> bool:
	if InputMap.has_action(action):
		return event.is_action_pressed(action)
	return _is_key(event, fallback_key)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return

	var wstep := UiText.wheel_step(event)
	if wstep != 0:
		var mb := event as InputEventMouseButton
		for z in _scroll_zones:
			var zr: Rect2 = z.get("rect", Rect2())
			if zr.has_point(mb.position) and int(z.get("total", 0)) > int(z.get("visible", 1)):
				if UiText.handle_wheel_zones(event, _scroll_zones, _scrolls):
					queue_redraw()
					accept_event()
					return
		if wstep < 0:
			zoom_in()
		else:
			zoom_out()
		accept_event()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				for act in _click_actions:
					var r: Rect2 = act.rect
					if r.has_point(mb.position):
						(act.cb as Callable).call()
						queue_redraw()
						accept_event()
						return
				if _map_rect.has_point(mb.position) and zoom > 1.0:
					_dragging = true
					_drag_last = mb.position
					accept_event()
					return
			else:
				_dragging = false
				return

	if event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta_px := mm.position - _drag_last
		_drag_last = mm.position
		if _disc_radius_px > 1.0:
			_pan_m = _clamp_pan(_pan_m - delta_px * (DISC_RADIUS_M / _disc_radius_px))
			queue_redraw()
		accept_event()


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	if _action_or_key(event, &"atlas", KEY_M):
		if visible or not _is_blocked():
			toggle()
			var vp := get_viewport()
			if vp != null:
				vp.set_input_as_handled()
		return
	if not visible:
		return

	var handled := true
	if _action_or_key(event, &"menu_back", KEY_ESCAPE):
		close()
	elif _is_key(event, KEY_Z):
		set_zoom_index((zoom_idx + 1) % ZOOM_LEVELS.size())
	elif _is_key(event, KEY_EQUAL) or _is_key(event, KEY_KP_ADD) or _is_key(event, KEY_BRACKETRIGHT):
		zoom_in()
	elif _is_key(event, KEY_MINUS) or _is_key(event, KEY_KP_SUBTRACT) or _is_key(event, KEY_BRACKETLEFT):
		zoom_out()
	elif _action_or_key(event, &"choice_1", KEY_1):
		set_zoom_index(0)
	elif _action_or_key(event, &"choice_2", KEY_2):
		set_zoom_index(1)
	elif _action_or_key(event, &"choice_3", KEY_3):
		set_zoom_index(2)
	elif _is_key(event, KEY_R):
		reset_view()
	elif zoom > 1.0 and (_action_or_key(event, &"menu_left", KEY_LEFT) or _action_or_key(event, &"menu_right", KEY_RIGHT)
			or _action_or_key(event, &"menu_up", KEY_UP) or _action_or_key(event, &"menu_down", KEY_DOWN)):
		var pan_step := 180.0 / zoom
		var delta_m := Vector2.ZERO
		if _action_or_key(event, &"menu_left", KEY_LEFT):
			delta_m.x -= pan_step
		if _action_or_key(event, &"menu_right", KEY_RIGHT):
			delta_m.x += pan_step
		if _action_or_key(event, &"menu_up", KEY_UP):
			delta_m.y -= pan_step
		if _action_or_key(event, &"menu_down", KEY_DOWN):
			delta_m.y += pan_step
		_pan_m = _clamp_pan(_pan_m + delta_m)
	elif _action_or_key(event, &"menu_up", KEY_UP):
		_scroll_directory(-1)
	elif _action_or_key(event, &"menu_down", KEY_DOWN):
		_scroll_directory(1)
	else:
		handled = false

	if handled:
		queue_redraw()
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func _scroll_directory(step: int) -> void:
	for z in _scroll_zones:
		if str(z.get("key", "")) == "atlas_directory":
			var cur := int(_scrolls.get("atlas_directory", 0))
			_scrolls["atlas_directory"] = UiText.clamp_scroll(
				cur + step, int(z.get("total", 0)), int(z.get("visible", 1))
			)
			return


func _m_to_screen(pos_m: Vector2) -> Vector2:
	return _map_center + ((pos_m - _pan_m) / DISC_RADIUS_M) * _disc_radius_px


func _px_to_screen(world_px: Vector2) -> Vector2:
	return _m_to_screen(world_px / AbyssField.PX_PER_M)


func _clip_poly_edge(pts: PackedVector2Array, edge_idx: int, rect: Rect2) -> PackedVector2Array:
	if pts.is_empty():
		return pts
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var a_in := _inside_edge(a, edge_idx, rect)
		var b_in := _inside_edge(b, edge_idx, rect)
		if a_in and b_in:
			out.append(b)
		elif a_in and not b_in:
			out.append(_intersect_edge(a, b, edge_idx, rect))
		elif not a_in and b_in:
			out.append(_intersect_edge(a, b, edge_idx, rect))
			out.append(b)
	return out


func _inside_edge(p: Vector2, edge_idx: int, rect: Rect2) -> bool:
	match edge_idx:
		0: return p.x >= rect.position.x
		1: return p.x <= rect.end.x
		2: return p.y >= rect.position.y
		_: return p.y <= rect.end.y


func _intersect_edge(a: Vector2, b: Vector2, edge_idx: int, rect: Rect2) -> Vector2:
	var d := b - a
	var t := 0.0
	match edge_idx:
		0: t = (rect.position.x - a.x) / d.x if absf(d.x) > 1e-6 else 0.0
		1: t = (rect.end.x - a.x) / d.x if absf(d.x) > 1e-6 else 0.0
		2: t = (rect.position.y - a.y) / d.y if absf(d.y) > 1e-6 else 0.0
		_: t = (rect.end.y - a.y) / d.y if absf(d.y) > 1e-6 else 0.0
	return a + d * clampf(t, 0.0, 1.0)


func _clip_poly_to_map(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts
	for edge_idx in 4:
		out = _clip_poly_edge(out, edge_idx, _map_rect)
		if out.size() < 3:
			return PackedVector2Array()
	return out


func _clip_segment_to_map(a: Vector2, b: Vector2) -> PackedVector2Array:
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	var p := [-d.x, d.x, -d.y, d.y]
	var q := [a.x - _map_rect.position.x, _map_rect.end.x - a.x, a.y - _map_rect.position.y, _map_rect.end.y - a.y]
	for i in 4:
		var pi: float = p[i]
		var qi: float = q[i]
		if absf(pi) < 1e-6:
			if qi < 0.0:
				return PackedVector2Array()
		else:
			var r := qi / pi
			if pi < 0.0:
				if r > t1:
					return PackedVector2Array()
				if r > t0:
					t0 = r
			else:
				if r < t0:
					return PackedVector2Array()
				if r < t1:
					t1 = r
	return PackedVector2Array([a + d * t0, a + d * t1])


func _draw_clipped_polyline_px(pts_px: PackedVector2Array, col: Color, width: float = 1.4) -> void:
	if pts_px.size() < 2:
		return
	for i in pts_px.size() - 1:
		var seg := _clip_segment_to_map(_px_to_screen(pts_px[i]), _px_to_screen(pts_px[i + 1]))
		if seg.size() == 2:
			draw_line(seg[0], seg[1], col, width, true)


func _draw_clipped_ring(radius_m: float, col: Color, width: float = 1.0, dashed: bool = false) -> void:
	var steps := 96
	for i in steps:
		if dashed and i % 2 == 1:
			continue
		var a0 := TAU * float(i) / float(steps)
		var a1 := TAU * float(i + 1) / float(steps)
		var p0 := _m_to_screen(Vector2.RIGHT.rotated(a0) * radius_m)
		var p1 := _m_to_screen(Vector2.RIGHT.rotated(a1) * radius_m)
		var seg := _clip_segment_to_map(p0, p1)
		if seg.size() == 2:
			draw_line(seg[0], seg[1], col, width, true)


func _glyph(font: Font, at: Vector2, ch: String, col: Color, size: int = 16) -> void:
	if not _map_rect.grow(-8.0).has_point(at):
		return
	var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, at + Vector2(-w * 0.5, float(size) * 0.35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _map_label(font: Font, at: Vector2, text: String, col: Color, size: int = 11) -> void:
	if not _map_rect.grow(-10.0).has_point(at):
		return
	var max_w := maxf(24.0, _map_rect.end.x - at.x - 6.0)
	UiText.draw_fit(self, font, at, text, max_w, size, col, 9)


func _add_button(r: Rect2, label: String, col: Color, cb: Callable, fill: Color = Palette.NAVY_DEEP) -> void:
	draw_rect(r, Color(fill, 0.90), true)
	draw_rect(r, col, false, 1.2)
	UiText.draw_fit(self, _font, Vector2(r.position.x + 6.0, r.position.y + r.size.y * 0.68),
			label, maxf(10.0, r.size.x - 12.0), 13, col, 9, HORIZONTAL_ALIGNMENT_CENTER)
	_click_actions.append({"rect": r, "cb": cb})


func _wildcard_respawn_timers_unlocked() -> bool:
	if sub != null and is_instance_valid(sub):
		var fit: Variant = sub.get("fitting")
		if fit != null:
			var sb: Variant = fit.get("skill_bonuses")
			if sb is Dictionary and bool((sb as Dictionary).get("atlas_respawn_timers", false)):
				return true
	var raw_sk: Variant = _g_get("skill_ranks", {})
	var sk: Dictionary = raw_sk as Dictionary if raw_sk is Dictionary else {}
	if int(sk.get("sonar", 0)) >= 3:
		return true
	var raw_mm: Variant = _g_get("module_mastery", {})
	var mm: Dictionary = {}
	if raw_mm is Dictionary:
		for mk in (raw_mm as Dictionary):
			var mv: Variant = (raw_mm as Dictionary)[mk]
			mm[mk] = int((mv as Dictionary).get("level", 0)) if mv is Dictionary else int(mv)
	var ng := int(_g_get("ng_cycle", 0))
	var bon := SkillTreesScript.compute_bonuses(sk, mm, "diver", ng)
	return bool(bon.get("atlas_respawn_timers", false))


func _deposit_respawn_s(dep: Dictionary) -> float:
	for tk in ["respawn_s", "respawn_remaining", "respawn_timer", "respawn_t", "respawn_in"]:
		if dep.has(tk) and dep.get(tk) != null:
			return float(dep.get(tk))
	return -1.0


func _next_rim_color() -> Color:
	var d := _depth()
	if d != null and d.has_method("next_biome"):
		var nb: Variant = d.call("next_biome")
		if nb != null and nb.get("rim") is Color:
			return nb.get("rim") as Color
	return Palette.AMBER


func _current_tier_sublevel() -> Vector2i:
	var d := _depth()
	var t := int(d.get("current_tier")) if (d != null and d.get("current_tier") != null) else int(_g_get("current_tier", 1))
	var s := int(d.get("current_sublevel")) if (d != null and d.get("current_sublevel") != null) else int(_g_get("current_sublevel", 1))
	return Vector2i(maxi(1, t), maxi(0, s))


func _biome_title(tier_i: int, sub_i: int) -> String:
	var d := _depth()
	if d != null:
		var b: Variant = d.get("biome")
		if b != null and b.get("title") != null:
			return str(b.get("title"))
	return BiomeDef.for_sublevel(tier_i, sub_i).title


func _draw_charted_sectors(tier_i: int, sub_i: int) -> Dictionary:
	var raw_charted: Variant = _g_get("charted_sectors", {})
	if not (raw_charted is Dictionary):
		return {}
	var disc_key := "%d_%d" % [tier_i, sub_i]
	var raw_disc: Variant = (raw_charted as Dictionary).get(disc_key, {})
	if not (raw_disc is Dictionary):
		return {}
	var disc_map := raw_disc as Dictionary
	var sector_w_m := DISC_RADIUS_M / float(CHART_RADIAL_BINS)
	var sector_a := TAU / float(CHART_ANGULAR_BINS)
	var arc_steps := 5
	for raw_key in disc_map.keys():
		if not bool(disc_map[raw_key]):
			continue
		var parts := str(raw_key).split(",")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var a_bin := int(parts[0])
		var r_bin := int(parts[1])
		if a_bin < 0 or a_bin >= CHART_ANGULAR_BINS or r_bin < 0 or r_bin >= CHART_RADIAL_BINS:
			continue
		var r0 := float(r_bin) * sector_w_m
		var r1 := float(r_bin + 1) * sector_w_m
		var a0 := float(a_bin) * sector_a
		var a1 := float(a_bin + 1) * sector_a

		var wedge := PackedVector2Array()
		for i in arc_steps + 1:
			var ang := lerpf(a0, a1, float(i) / float(arc_steps))
			wedge.append(_m_to_screen(Vector2.RIGHT.rotated(ang) * r1))
		for i in range(arc_steps, -1, -1):
			var ang := lerpf(a0, a1, float(i) / float(arc_steps))
			wedge.append(_m_to_screen(Vector2.RIGHT.rotated(ang) * r0))
		var clipped := _clip_poly_to_map(wedge)
		if clipped.size() >= 3:
			draw_colored_polygon(clipped, Color(Palette.TEAL, 0.11))
			draw_polyline(clipped + PackedVector2Array([clipped[0]]), Color(Palette.TEAL, 0.22), 1.0, true)

		# Soft dithered sonar paint inside the sector wedge.
		var r_steps := 4
		var a_steps := 4 + r_bin * 2
		for ri in r_steps:
			var rm := lerpf(r0 + 28.0, r1 - 24.0, (float(ri) + 0.5) / float(r_steps))
			for ai in a_steps:
				var ang := lerpf(a0, a1, (float(ai) + 0.5 + (0.35 if ri % 2 == 1 else 0.0)) / float(a_steps))
				var sp := _m_to_screen(Vector2.RIGHT.rotated(ang) * rm)
				if _map_rect.grow(-4.0).has_point(sp):
					var is_bright := ((ri + ai + a_bin) % 2 == 0)
					var d_sz := 2.6 if is_bright else 1.8
					var d_col := Color(Palette.TEAL, 0.36) if is_bright else Color(Palette.FOAM, 0.18)
					draw_rect(Rect2(sp - Vector2(d_sz * 0.5, d_sz * 0.5), Vector2(d_sz, d_sz)), d_col, true)
	return disc_map


func _draw_layout_landmarks(font: Font, directory: Array[String]) -> void:
	var g := _game()
	var layout: Variant = g.get("layout") if g != null else null
	if layout == null:
		return
	var next_rim := _next_rim_color()

	var basins: Variant = layout.get("landing_basins")
	if basins is Array:
		for lb in (basins as Array):
			if lb is Dictionary and (lb as Dictionary).get("pos") is Vector2:
				var mp := _m_to_screen((lb as Dictionary).get("pos") as Vector2)
				_glyph(font, mp, "○", Color(Palette.TEAL, 0.78), 14)

	var ups: Variant = layout.get("up_currents")
	if ups is Array:
		for up in (ups as Array):
			if up is Dictionary and (up as Dictionary).get("pos") is Vector2:
				var up_m: Vector2 = (up as Dictionary).get("pos") as Vector2
				var mp := _m_to_screen(up_m)
				_glyph(font, mp, "△", Palette.FOAM, 15)
				directory.append("△ Up-Current @ (%d, %d)m" % [roundi(up_m.x), roundi(up_m.y)])

	var trenches: Variant = layout.get("dive_trenches")
	if trenches is Array:
		for tr in (trenches as Array):
			if not (tr is Dictionary):
				continue
			var trd := tr as Dictionary
			if trd.get("mouth") is Vector2 and trd.get("mid") is Vector2 and trd.get("tail") is Vector2:
				var m_m := trd.get("mouth") as Vector2
				var mid_m := trd.get("mid") as Vector2
				var t_m := trd.get("tail") as Vector2
				var pts := [_m_to_screen(m_m), _m_to_screen(mid_m), _m_to_screen(t_m)]
				for i in 2:
					var seg := _clip_segment_to_map(pts[i], pts[i + 1])
					if seg.size() == 2:
						draw_line(seg[0], seg[1], Color(next_rim, 0.65), 2.2, true)
				_glyph(font, pts[0], "▽", Palette.AMBER, 16)
				directory.append("▽ Dive Trench #%d @ %dm" % [int(trd.get("id", 0)) + 1, roundi(m_m.length())])

	if bool(layout.get("has_great_trench")):
		var gp_var: Variant = layout.get("great_trench_pos_m")
		var gp_m: Vector2 = gp_var as Vector2 if gp_var is Vector2 else Vector2.ZERO
		_glyph(font, _m_to_screen(gp_m), "◎", Palette.AMBER, 19)
		directory.append("◎ Great Trench @ (%d, %d)m" % [roundi(gp_m.x), roundi(gp_m.y)])

	var pods: Variant = layout.get("habitation_pods")
	if pods is Array:
		for hp in (pods as Array):
			if hp is Dictionary and (hp as Dictionary).get("pos") is Vector2:
				var hp_d := hp as Dictionary
				var hp_m := hp_d.get("pos") as Vector2
				var hmp := _m_to_screen(hp_m)
				if _map_rect.grow(-8.0).has_point(hmp):
					draw_rect(Rect2(hmp - Vector2(7.0, 7.0), Vector2(14.0, 14.0)), Color(Palette.TEAL, 0.45), false, 1.1)
				_glyph(font, hmp, "H", Palette.TEAL, 13)
				var pname := str(hp_d.get("name", "HAB POD"))
				directory.append("H %s @ %dm" % [pname, roundi(hp_m.length())])

	if bool(layout.get("has_station")):
		var st_m := Vector2.ZERO
		var st_px: Variant = g.get("station_pos") if g != null else null
		if st_px is Vector2:
			st_m = (st_px as Vector2) / AbyssField.PX_PER_M
		elif layout.get("station_pos_m") is Vector2:
			st_m = layout.get("station_pos_m") as Vector2
		var sp := _m_to_screen(st_m)
		var cargo_ore := int(_g_get("cargo_ore", 0))
		_glyph(font, sp, "P", Palette.AMBER if cargo_ore > 0 else Palette.FOAM, 17)
		var st_name := WorldLawsScript.station_name(_current_tier_sublevel().x)
		directory.append("P Station %s @ %dm" % [st_name, roundi(st_m.length())])


func _draw_deposits(font: Font, directory: Array[String]) -> void:
	var last_deps: Variant = _g_get("last_deposits", PackedVector2Array())
	if last_deps is PackedVector2Array:
		for p in (last_deps as PackedVector2Array):
			_glyph(font, _px_to_screen(p), "◇", Color(Palette.VIOLET.lightened(0.45), 0.72), 13)

	if deposits == null or not is_instance_valid(deposits):
		return
	var dep_list: Variant = deposits.get("deposits")
	if not (dep_list is Array):
		return

	var show_all_timers := _wildcard_respawn_timers_unlocked()
	for raw in (dep_list as Array):
		if not (raw is Dictionary):
			continue
		var d := raw as Dictionary
		var pos_px: Vector2 = d.get("pos") as Vector2 if d.get("pos") is Vector2 else (
			(d.get("pos_m") as Vector2) * AbyssField.PX_PER_M if d.get("pos_m") is Vector2 else Vector2.ZERO
		)
		var mined := bool(d.get("mined", false))
		var known := bool(d.get("known", false)) or float(d.get("reveal", 0.0)) > 0.0
		var is_lm := bool(d.get("landmark", false))
		var mp := _px_to_screen(pos_px)
		var dname := str(d.get("name", "DEPOSIT"))
		var timer_s := _deposit_respawn_s(d)

		if mined:
			if (known or is_lm) and (timer_s >= 0.0 or show_all_timers):
				_glyph(font, mp, "◇", Color(Palette.AMBER if is_lm else Palette.TEAL, 0.55), 14)
				var t_lbl := "%ds" % ceili(timer_s) if timer_s >= 0.0 else "TIDAL"
				_map_label(font, mp + Vector2(9.0, 4.0), t_lbl, Palette.AMBER, 11)
				directory.append("◇ %s [%s]" % [dname, t_lbl])
			continue

		if not known:
			continue

		var col := Palette.AMBER if is_lm else Palette.TEAL
		var alpha := 1.0 if float(d.get("reveal", 0.0)) > 0.0 else (0.85 if is_lm else 0.72)
		_glyph(font, mp, "◆", Color(col, alpha), 18 if is_lm else 14)
		if is_lm and dname.length() >= 1:
			var tag := dname.substr(dname.length() - 1, 1)
			_map_label(font, mp + Vector2(9.0, -4.0), tag, Color(Palette.AMBER, alpha), 11)
		directory.append("◆ %s (%d ore)" % [dname, int(d.get("amount", 0))])


func _draw() -> void:
	if not visible:
		return
	var font := _get_font()
	_click_actions.clear()
	_scroll_zones.clear()

	var vs := get_viewport_rect().size
	if vs.x < 100.0 or vs.y < 100.0:
		vs = Vector2(maxf(vs.x, 800.0), maxf(vs.y, 600.0))
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.88), true)

	var w := minf(1680.0, maxf(480.0, vs.x - 48.0))
	var h := minf(980.0, maxf(360.0, vs.y - 48.0))
	var ox := (vs.x - w) * 0.5
	var oy := (vs.y - h) * 0.5
	var frame := Rect2(ox, oy, w, h)
	draw_rect(frame, Color(Palette.NAVY, 0.96), true)
	UiText.draw_window_bg(self, frame)
	draw_rect(frame, Palette.TEAL, false, 1.6)

	var ts := _current_tier_sublevel()
	var tier_i := ts.x
	var sub_i := ts.y
	var roman_t := WorldLawsScript.roman(tier_i)
	var sub_name := WorldLawsScript.sublevel_name(tier_i, sub_i)
	var biome_title := _biome_title(tier_i, sub_i)
	var d := _depth()
	var depth_m := float(d.get("depth_m")) if (d != null and d.get("depth_m") != null) else 0.0
	var tide_i := int(_g_get("tide", 0))

	var hx := ox + 22.0
	var hy := oy + 32.0
	var close_r := Rect2(frame.end.x - 162.0, oy + 12.0, 140.0, 28.0)
	UiText.draw_fit(self, font, Vector2(hx, hy),
			"ABYSS ATLAS  ·  TIER %s %s  ·  %s  ·  DEPTH %.0f m  ·  TIDE %d" % [
				roman_t, sub_name.to_upper(), biome_title.to_upper(), depth_m, tide_i
			],
			close_r.position.x - hx - 12.0, 17, Palette.TEAL, 11)
	_add_button(close_r, "[M / ESC] CLOSE", Palette.AMBER, close)

	# Split: Left polar Abyss Disc map, Right telemetry sidebar.
	var top_y := oy + 50.0
	var bot_y := frame.end.y - 34.0
	var inner_h := maxf(180.0, bot_y - top_y)
	var sidebar_w := clampf(w * 0.30, 290.0, 440.0)
	var map_w := maxf(200.0, w - 44.0 - sidebar_w - 18.0)
	_map_rect = Rect2(hx, top_y, map_w, inner_h)
	var side_rect := Rect2(_map_rect.end.x + 18.0, top_y, sidebar_w, inner_h)

	# Map viewport background & frame.
	draw_rect(_map_rect, Color(Palette.NAVY_DEEP, 0.78), true)
	draw_rect(_map_rect, Color(Palette.TEAL, 0.55), false, 1.2)
	var base_radius := minf(_map_rect.size.x, _map_rect.size.y) * 0.45
	_disc_radius_px = base_radius * zoom
	_map_center = _map_rect.get_center()

	# 1. Charted sonar-painted dithered cells.
	var disc_map := _draw_charted_sectors(tier_i, sub_i)

	# 2. Polar range rings (500 m, 1000 m, 1500 m Disc Rim) + Eye crosshair.
	for rm in RING_RADII_M:
		var is_rim := is_equal_approx(rm, DISC_RADIUS_M)
		var ring_col := Color(Palette.TEAL, 0.68 if is_rim else 0.26)
		_draw_clipped_ring(rm, ring_col, 1.5 if is_rim else 1.0, is_rim)
		var lbl_pos := _m_to_screen(Vector2(rm * 0.707, -rm * 0.707))
		_map_label(font, lbl_pos + Vector2(4.0, -4.0), "%dm RIM" % int(rm) if is_rim else "%dm" % int(rm),
				Color(Palette.TEAL, 0.75 if is_rim else 0.52), 10)

	var eye_p := _m_to_screen(Vector2.ZERO)
	for axis_seg in [
		[eye_p + Vector2(-8.0, 0.0), eye_p + Vector2(8.0, 0.0)],
		[eye_p + Vector2(0.0, -8.0), eye_p + Vector2(0.0, 8.0)],
	]:
		var seg := _clip_segment_to_map(axis_seg[0], axis_seg[1])
		if seg.size() == 2:
			draw_line(seg[0], seg[1], Color(Palette.TEAL, 0.45), 1.0, true)

	# 3. Routes (last_route ghost, current route) and last_deaths.
	var last_route: Variant = _g_get("last_route", PackedVector2Array())
	if last_route is PackedVector2Array:
		_draw_clipped_polyline_px(last_route as PackedVector2Array, Color(Palette.VIOLET.lightened(0.45), 0.72), 1.5)
	var cur_route: Variant = _g_get("route", PackedVector2Array())
	if cur_route is PackedVector2Array:
		_draw_clipped_polyline_px(cur_route as PackedVector2Array, Color(Palette.TEAL, 0.48), 1.6)
	var last_deaths: Variant = _g_get("last_deaths", PackedVector2Array())
	if last_deaths is PackedVector2Array:
		for dp in (last_deaths as PackedVector2Array):
			_glyph(font, _px_to_screen(dp), "x", Palette.AMBER, 16)

	# 4. Fixed landmarks & deposits.
	var directory: Array[String] = []
	_draw_layout_landmarks(font, directory)
	_draw_deposits(font, directory)

	# 5. Player sub position (@).
	if sub != null and is_instance_valid(sub):
		var sp := _px_to_screen(sub.position)
		_glyph(font, sp, "@", Palette.FOAM, 18)
		var aim_v: Variant = sub.get("aim_dir")
		if aim_v is Vector2:
			_glyph(font, sp + (aim_v as Vector2).normalized() * 12.0, "·", Palette.AMBER, 13)

	# Map corner scale badge.
	UiText.draw_fit(self, font, Vector2(_map_rect.position.x + 10.0, _map_rect.position.y + 18.0),
			"ABYSS DISC ±%d m  ·  ZOOM %.1fx" % [int(DISC_RADIUS_M), zoom],
			_map_rect.size.x - 20.0, 12, Color(Palette.FOAM, 0.85), 9)

	# ── Right-hand Telemetry Sidebar ───────────────────────────────────────────
	draw_rect(side_rect, Color(Palette.NAVY_DEEP, 0.76), true)
	draw_rect(side_rect, Color(Palette.TEAL, 0.45), false, 1.2)
	var sx := side_rect.position.x + 14.0
	var sw := maxf(80.0, side_rect.size.x - 28.0)
	var sy := side_rect.position.y + 22.0

	UiText.draw_fit(self, font, Vector2(sx, sy), "SECTOR TELEMETRY", sw, 14, Palette.AMBER, 10)
	sy += 20.0
	UiText.draw_fit(self, font, Vector2(sx, sy), "TIER %s  ·  %s" % [roman_t, sub_name.to_upper()], sw, 13, Palette.FOAM, 10)
	sy += 17.0
	UiText.draw_fit(self, font, Vector2(sx, sy), biome_title.to_upper(), sw, 12, Palette.TEAL, 9)
	sy += 22.0

	# Tier Charting % & Milestones (GDD §23 M7).
	var g := _game()
	var chart_pct := 0.0
	if g != null and g.has_method("tier_chart_pct"):
		chart_pct = float(g.call("tier_chart_pct", tier_i))
	UiText.draw_fit(self, font, Vector2(sx, sy), "TIER %s CHARTING: %.1f%%" % [roman_t, chart_pct], sw, 13, Palette.TEAL, 10)
	sy += 8.0
	var bar_r := Rect2(sx, sy, sw, 10.0)
	draw_rect(bar_r, Color(Palette.NAVY, 0.9), true)
	draw_rect(Rect2(sx, sy, sw * clampf(chart_pct / 100.0, 0.0, 1.0), 10.0), Palette.TEAL, true)
	draw_rect(bar_r, Color(Palette.TEAL, 0.55), false, 1.0)
	sy += 24.0
	UiText.draw_fit(self, font, Vector2(sx, sy), "THIS DISC SECTORS: %d / %d" % [disc_map.size(), CHART_TOTAL_PER_DISC],
			sw, 11, Color(Palette.FOAM, 0.8), 9)
	sy += 22.0

	var rewards_raw: Variant = _g_get("chart_rewards_claimed", {})
	var rewards: Dictionary = rewards_raw as Dictionary if rewards_raw is Dictionary else {}
	var m50_ok := bool(rewards.get("t%d_50" % tier_i, false)) or chart_pct >= 50.0
	var m100_ok := bool(rewards.get("t%d_100" % tier_i, false)) or chart_pct >= 100.0
	UiText.draw_fit(self, font, Vector2(sx, sy), "CHART MILESTONES:", sw, 13, Palette.AMBER, 10)
	sy += 18.0
	UiText.draw_fit(self, font, Vector2(sx, sy),
			"50%% BLUEPRINT: %s" % ("CLAIMED" if m50_ok else "%.1f%% TO GO" % maxf(0.0, 50.0 - chart_pct)),
			sw, 12, Palette.TEAL if m50_ok else Color(Palette.FOAM, 0.78), 9)
	sy += 17.0
	UiText.draw_fit(self, font, Vector2(sx, sy),
			"100%% RARE GEAR: %s" % ("CLAIMED" if m100_ok else "%.1f%% TO GO" % maxf(0.0, 100.0 - chart_pct)),
			sw, 12, Palette.TEAL if m100_ok else Color(Palette.FOAM, 0.78), 9)
	sy += 24.0

	# Zoom selector (1.0x, 1.5x, 2.0x).
	UiText.draw_fit(self, font, Vector2(sx, sy), "ZOOM SELECTOR (WHEEL / [1-3]):", sw, 12, Palette.AMBER, 9)
	sy += 8.0
	var btn_gap := 6.0
	var btn_w := (sw - btn_gap * 2.0) / 3.0
	for i in ZOOM_LEVELS.size():
		var active := (i == zoom_idx)
		var br := Rect2(sx + float(i) * (btn_w + btn_gap), sy, btn_w, 24.0)
		var idx_ref := i
		_add_button(
			br, "%.1fx" % ZOOM_LEVELS[i],
			Palette.AMBER if active else Palette.TEAL,
			func() -> void: set_zoom_index(idx_ref),
			Palette.VIOLET_DEEP if active else Palette.NAVY_DEEP
		)
	sy += 32.0
	if zoom > 1.0 or _pan_m != Vector2.ZERO:
		_add_button(Rect2(sx, sy, sw, 22.0), "[R] RESET PAN / ZOOM", Palette.FOAM, reset_view)
		sy += 30.0
	else:
		sy += 6.0

	# Scrollable Landmark / Deposit Directory + Legend.
	UiText.draw_fit(self, font, Vector2(sx, sy), "CHARTED SIGNALS & LEGEND:", sw, 12, Palette.AMBER, 9)
	sy += 16.0
	if directory.is_empty():
		directory.append("No fixed signals on this disc.")
	directory.append("── LEGEND ──")
	directory.append("@ Sub   P Station   H Hab Pod")
	directory.append("▽ Dive  △ Up-Cur    ○ Basin")
	directory.append("◎ Eye   ◆ Deposit   ◇ Ghost/Mined")
	directory.append("x Death ░ Sonar-Charted Sector")
	var dir_text := "\n".join(directory)
	var line_h := 16.0
	var avail_h := maxf(32.0, side_rect.end.y - 14.0 - sy + 10.0)
	var vis_lines := clampi(floori(avail_h / line_h), 2, 24)
	var dir_res := UiText.draw_wrapped_scrolled(
		self, font, Vector2(sx, sy), dir_text, sw, 11, Color(Palette.FOAM, 0.85),
		line_h, vis_lines, int(_scrolls.get("atlas_directory", 0)), Palette.TEAL
	)
	_scrolls["atlas_directory"] = int(dir_res.scroll)
	_scroll_zones.append({
		"rect": Rect2(sx, sy - 11.0, sw, float(vis_lines) * line_h),
		"key": "atlas_directory",
		"total": int(dir_res.total_lines),
		"visible": vis_lines,
	})

	UiText.draw_fit(self, font, Vector2(hx, frame.end.y - 12.0),
			"[M / ESC] Close  ·  [Wheel / Z / 1-3] Zoom  ·  [Drag / Arrows] Pan  ·  [R] Reset",
			w - 44.0, 12, Color(Palette.TEAL, 0.8), 9)
