extends Control
## Ship Fitting Bay (GDD §10, §11.3, §21.2):
## Toggled by Tab or external button. Renders an EVE-style circular ring around
## an ASCII hull diagram, surrounded by PG / Logic / Charge budget bars and
## fitted module slots in strict Palette. mouse_filter is IGNORE when closed.

signal closed
signal fitting_changed

const HULL_ASCII := {
	"diver": [
		"    __/^\\__     ",
		"*=[==(o)====]=> ",
		"    '-\\_/-'     ",
	],
	"corvette": [
		"      ___/=\\___       ",
		"*=<[===(o)======]>==> ",
		"  \\__/^\\__/^\\__/      ",
		"    '  '   '          ",
	],
	"frigate": [
		"       ____/[##]\\____       ",
		"  *==<[====(o)========]>===>",
		"       \\==|==|==|==|=/      ",
		"        \\_/  \\_/  \\_/       ",
	],
	"cruiser": [
		"        _______/[###]\\_______       ",
		"   ___/====[]=====[]=====[]==\\___   ",
		"*=<[=====(o)=================]>====>",
		"   \\==[]=====[]=====[]=====[]==/    ",
		"     \\__/ \\__/ \\__/ \\__/ \\__/       ",
		"       \"    \"    \"    \"    \"        ",
	],
}

var sub: Node = null

var _paused_by_me := false
var _selected_idx := 0
var _slot_rects: Array[Rect2] = []
var _close_rect := Rect2()
var _weapon_btn_rect := Rect2()
var _flash := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	_flash = ""
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	else:
		_paused_by_me = false
	queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).physical_keycode
		if kc == KEY_TAB or (InputMap.has_action("fitting") and event.is_action_pressed("fitting")):
			toggle()
			get_viewport().set_input_as_handled()
			return
		if not visible:
			return
		if kc == KEY_ESCAPE:
			close()
			get_viewport().set_input_as_handled()
		elif kc == KEY_UP or kc == KEY_W:
			var slots: Array = _build_slots_data().slots
			if slots.size() > 0:
				_selected_idx = (_selected_idx - 1 + slots.size()) % slots.size()
				queue_redraw()
		elif kc == KEY_DOWN or kc == KEY_S:
			var slots: Array = _build_slots_data().slots
			if slots.size() > 0:
				_selected_idx = (_selected_idx + 1) % slots.size()
				queue_redraw()
		elif kc == KEY_3:
			_toggle_weapon()
			queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if _close_rect.has_point(pos):
			close()
			return
		if _weapon_btn_rect.has_point(pos):
			_toggle_weapon()
			queue_redraw()
			return
		for i in _slot_rects.size():
			if _slot_rects[i].has_point(pos):
				_selected_idx = i
				queue_redraw()
				return


func _toggle_weapon() -> void:
	if Game.has_method("toggle_weapon"):
		var nxt := String(Game.call("toggle_weapon"))
		_flash = "Primary weapon -> %s" % ("Pulse Laser (EC)" if nxt == "pulse_laser" else "Dart Tube (Ammo)")
		fitting_changed.emit()
		return
	var cur := String(Game.get("equipped_weapon")) if Game.get("equipped_weapon") != null else "dart"
	var nxt := "pulse_laser" if cur == "dart" else "dart"
	if Game.get("equipped_weapon") != null:
		Game.set("equipped_weapon", nxt)
		_flash = "Primary weapon -> %s" % ("Pulse Laser (EC)" if nxt == "pulse_laser" else "Dart Tube (Ammo)")
		fitting_changed.emit()
	else:
		_flash = "Weapon swap awaits Game.equipped_weapon hook."


func _active_sub() -> Node:
	if sub != null and is_instance_valid(sub):
		return sub
	return get_tree().get_first_node_in_group("player_sub")


func _bar(v: float, n: int, on := "#", off := ".") -> String:
	var k := clampi(int(round(clampf(v, 0.0, 1.0) * n)), 0, n)
	return "[" + on.repeat(k) + off.repeat(n - k) + "]"


func _build_slots_data() -> Dictionary:
	var hull_id := String(Game.get("hull_id")) if Game.get("hull_id") != null else "diver_mk1"
	var hull_class := "diver"
	var hull_name := "DIVER MK I"
	var pg_max := 40.0
	var lu_max := 25.0
	var ec_max := 100.0
	var pressure_rating := 1
	var cargo_cap := 120
	var fit_errors: Array[String] = []

	var s := _active_sub()
	if s:
		if s.get("max_charge") != null:
			ec_max = float(s.get("max_charge"))
		if s.get("hull_rating") != null:
			pressure_rating = int(s.get("hull_rating"))

	var slots: Array[Dictionary] = []
	var pg_used := 0.0
	var lu_used := 0.0

	var weap := String(Game.get("equipped_weapon")) if Game.get("equipped_weapon") != null else "dart"
	var has_fitting := ResourceLoader.exists("res://scripts/fitting/fitting.gd") and ResourceLoader.exists("res://scripts/fitting/hull_def.gd")
	if has_fitting:
		var hull_cls: Variant = load("res://scripts/fitting/hull_def.gd")
		var fit_cls: Variant = load("res://scripts/fitting/fitting.gd")
		var mod_cls: Variant = load("res://scripts/fitting/module_def.gd") if ResourceLoader.exists("res://scripts/fitting/module_def.gd") else null
		if hull_cls != null and hull_cls.has_method("get_hull"):
			var hd: Variant = hull_cls.call("get_hull", hull_id)
			if hd != null:
				hull_name = String(hd.get("name")).to_upper()
				hull_class = String(hd.get("hull_class")) if hd.get("hull_class") != null else "diver"
				pg_max = float(hd.get("pg"))
				lu_max = float(hd.get("logic"))
				ec_max = float(hd.get("max_charge"))
				pressure_rating = int(hd.get("rating"))

		var active_ids: Array[String] = []
		var raw_fitted: Variant = Game.get("fitted_modules")
		if raw_fitted is Array:
			for mid in raw_fitted:
				active_ids.append(String(mid))
		if weap == "pulse_laser" and not active_ids.has("pulse_laser"):
			active_ids.append("pulse_laser")
		if Game.upgrade != "" and not active_ids.has(Game.upgrade):
			active_ids.append(Game.upgrade)

		if fit_cls != null and fit_cls.has_method("from_ids"):
			var fit: Variant = fit_cls.call("from_ids", hull_id, active_ids)
			if fit != null:
				pg_used = float(fit.get("pg_used"))
				lu_used = float(fit.get("logic_used"))
				ec_max *= float(fit.get("charge_mult"))
				pressure_rating += int(fit.get("pressure_bonus"))
				var errs: Variant = fit.get("errors")
				if errs is Array:
					for e in errs:
						fit_errors.append(String(e))

		if mod_cls != null and mod_cls.has_method("get_module"):
			var counts := {"high": 0, "mid": 0, "low": 0}
			for mid in active_ids:
				var md: Variant = mod_cls.call("get_module", mid)
				if md != null:
					var sl_t := String(md.get("slot"))
					counts[sl_t] = int(counts.get(sl_t, 0)) + 1
					slots.append({
						"code": "%s%d" % [sl_t.to_upper().substr(0, 1), counts[sl_t]],
						"slot": sl_t.to_upper(),
						"name": String(md.get("name")),
						"pg": float(md.get("pg")),
						"lu": float(md.get("logic")),
						"desc": String(md.get("desc")),
					})

		# Pad standard hull slot cards so the EVE ring stays balanced even with few modules fitted.
		if slots.size() < 6:
			if weap == "dart":
				slots.insert(0, {
					"code": "H0", "slot": "HIGH · BOW",
					"name": "Dart Tube Mk I", "pg": 4.0, "lu": 3.0,
					"desc": "Kinetic dart launcher · uses cargo ammo",
				})
				pg_used += 4.0
				lu_used += 3.0
			for empty_def in [
				{"code": "H", "slot": "HIGH", "name": "[EMPTY HIGH SLOT]", "desc": "Available bow mount"},
				{"code": "M", "slot": "MID", "name": "[EMPTY MID SLOT]", "desc": "Available sail system"},
				{"code": "L", "slot": "LOW", "name": "[EMPTY LOW SLOT]", "desc": "Available ballast bay"},
			]:
				if slots.size() >= 6:
					break
				slots.append({
					"code": empty_def.code, "slot": empty_def.slot,
					"name": empty_def.name, "pg": 0.0, "lu": 0.0, "desc": empty_def.desc,
				})

	# Fallback representation if fitting scripts are unavailable.
	if slots.is_empty():
		var w_entry := {
			"code": "H1", "slot": "HIGH · BOW",
			"name": "Pulse Laser" if weap == "pulse_laser" else "Dart Tube Mk I",
			"pg": 12.0 if weap == "pulse_laser" else 4.0,
			"lu": 8.0 if weap == "pulse_laser" else 3.0,
			"desc": "Energy weapon driven by Engine Charge and Desperation Curve" if weap == "pulse_laser" else "Kinetic dart launcher · uses cargo ammo",
		}
		var drill_mk2 := Game.upgrade == "drill2"
		var d_entry := {
			"code": "H2", "slot": "HIGH · DRILL",
			"name": "Lattice Drill Mk II" if drill_mk2 else "Lattice Drill Mk I",
			"pg": 6.0 if drill_mk2 else 4.0,
			"lu": 6.0 if drill_mk2 else 4.0,
			"desc": "+35% lock band, +45% lock speed" if drill_mk2 else "Phase-Lock mining emitter",
		}
		var m1 := {"code": "M1", "slot": "MID · SAIL", "name": "Cavitation Shield", "pg": 5.0, "lu": 4.0, "desc": "Passive regenerating cavitation barrier"}
		var has_drone := Game.upgrade == "drone"
		var m2 := {
			"code": "M2", "slot": "MID · SAIL",
			"name": "Pilotfish Drone" if has_drone else "Sonar Ping Array",
			"pg": 8.0 if has_drone else 2.0,
			"lu": 7.0 if has_drone else 3.0,
			"desc": "Auto-intercepts nearby hostiles" if has_drone else "Active harmonic pulse revealing veins & walls",
		}
		var l1 := {"code": "L1", "slot": "LOW · BALLAST", "name": "Pressure Bulkhead", "pg": 6.0, "lu": 2.0, "desc": "Depth rating reinforcement"}
		var l2 := {"code": "L2", "slot": "LOW · BALLAST", "name": "[EMPTY SLOT]", "pg": 0.0, "lu": 0.0, "desc": "Available ballast bay mount"}
		slots = [w_entry, d_entry, m1, m2, l1, l2]
		for sl in slots:
			pg_used += float(sl.pg)
			lu_used += float(sl.lu)

	return {
		"hull_class": hull_class,
		"hull_name": hull_name,
		"pg_used": pg_used, "pg_max": pg_max,
		"lu_used": lu_used, "lu_max": lu_max,
		"ec_max": ec_max,
		"pressure_rating": pressure_rating,
		"cargo_cap": cargo_cap,
		"errors": fit_errors,
		"slots": slots,
	}


func _draw_budget_bar(font: Font, pos: Vector2, width: float, label: String, used: float, total: float, unit: String) -> void:
	var ratio := used / maxf(total, 1.0)
	var over := used > total
	var col := Palette.AMBER if (over or ratio > 0.9) else Palette.TEAL
	draw_string(font, pos, "%-14s %5.1f / %5.1f %s" % [label, used, total, unit], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
	var bar_r := Rect2(pos.x, pos.y + 8.0, width, 12.0)
	draw_rect(bar_r, Palette.NAVY_DEEP, true)
	draw_rect(bar_r, Color(col, 0.5), false, 1.0)
	var fill_w := clampf(ratio, 0.0, 1.0) * (width - 2.0)
	if fill_w > 0.0:
		draw_rect(Rect2(pos.x + 1.0, pos.y + 9.0, fill_w, 10.0), col, true)


func _draw() -> void:
	if not visible:
		return
	var vs := get_viewport_rect().size
	var font := Palette.mono_font
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY, 0.92))

	var pw := minf(1240.0, vs.x - 80.0)
	var ph := minf(820.0, vs.y - 80.0)
	var ox := (vs.x - pw) * 0.5
	var oy := (vs.y - ph) * 0.5
	draw_rect(Rect2(ox, oy, pw, ph), Color(Palette.NAVY_DEEP, 0.72), true)
	draw_rect(Rect2(ox, oy, pw, ph), Color(Palette.TEAL, 0.55), false, 1.5)

	var data := _build_slots_data()
	var slots: Array[Dictionary] = data.slots
	_selected_idx = clampi(_selected_idx, 0, maxi(0, slots.size() - 1))

	# Header
	draw_string(font, Vector2(ox + 28, oy + 38), "SHIP FITTING BAY  ·  %s  ·  PRESSURE MK %s (SAFE TO TIER %s)" % [
		data.hull_name, WorldLaws.roman(data.pressure_rating), WorldLaws.roman(data.pressure_rating + 1)],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Palette.TEAL)
	_close_rect = Rect2(ox + pw - 210, oy + 14, 184, 32)
	draw_rect(_close_rect, Palette.NAVY, true)
	draw_rect(_close_rect, Palette.AMBER, false, 1.2)
	draw_string(font, Vector2(_close_rect.position.x + 14, _close_rect.position.y + 22), "[TAB / ESC] CLOSE",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.AMBER)

	# Top PG / Logic / Charge budget bars
	var bar_w := (pw - 112.0) / 3.0
	var bar_y := oy + 76.0
	_draw_budget_bar(font, Vector2(ox + 28, bar_y), bar_w, "POWER GRID", data.pg_used, data.pg_max, "MW")
	_draw_budget_bar(font, Vector2(ox + 56 + bar_w, bar_y), bar_w, "LOGIC UNIT", data.lu_used, data.lu_max, "LU")

	var s := _active_sub()
	var ec_cur: float = float(s.get("charge")) if (s and s.get("charge") != null) else float(data.ec_max)
	_draw_budget_bar(font, Vector2(ox + 84 + bar_w * 2.0, bar_y), bar_w, "ENGINE CHARGE", ec_cur, float(data.ec_max), "EC")

	# Center EVE-style fitting ring & ASCII hull diagram
	var ring_c := Vector2(ox + pw * 0.5, oy + ph * 0.50)
	var ring_r := minf(pw * 0.20, ph * 0.27)
	draw_circle(ring_c, ring_r, Color(Palette.NAVY, 0.85))
	draw_arc(ring_c, ring_r, 0.0, TAU, 72, Color(Palette.TEAL, 0.55), 1.5, true)
	draw_arc(ring_c, ring_r * 0.82, 0.0, TAU, 64, Color(Palette.VIOLET.lightened(0.35), 0.5), 1.0, true)
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var p1 := ring_c + Vector2.RIGHT.rotated(ang) * (ring_r - 6.0)
		var p2 := ring_c + Vector2.RIGHT.rotated(ang) * (ring_r + 4.0)
		draw_line(p1, p2, Color(Palette.TEAL, 0.45), 1.0)

	var ascii_lines: Array = HULL_ASCII.get(data.hull_class, HULL_ASCII["diver"])
	var h_font_sz := 18
	var line_h := float(h_font_sz) * 1.25
	var max_chars := 0
	for ln in ascii_lines:
		max_chars = maxi(max_chars, String(ln).length())
	var char_w := font.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, h_font_sz).x
	var h_origin := ring_c - Vector2(float(max_chars) * char_w * 0.5, float(ascii_lines.size()) * line_h * 0.5)
	for row_i in ascii_lines.size():
		var row_str := String(ascii_lines[row_i])
		var row_pos := h_origin + Vector2(0.0, float(row_i + 1) * line_h)
		draw_string(font, row_pos, row_str, HORIZONTAL_ALIGNMENT_LEFT, -1, h_font_sz, Palette.FOAM)
		var pilot_col := row_str.find("(o)")
		if pilot_col >= 0:
			draw_string(font, row_pos + Vector2(float(pilot_col + 1) * char_w, 0.0), "o",
					HORIZONTAL_ALIGNMENT_LEFT, -1, h_font_sz, Palette.AMBER)

	# Defense & cargo readout directly below the ring
	var sh_cur := float(s.get("shield")) if s else 150.0
	var ar_cur := float(s.get("armor")) if s else 200.0
	var st_cur := float(s.get("structure")) if s else 200.0
	var def_txt := "SHLD %d · ARMR %d · STRC %d · CARGO %d m3" % [int(sh_cur), int(ar_cur), int(st_cur), data.cargo_cap]
	var def_w := font.get_string_size(def_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2(ring_c.x - def_w * 0.5, ring_c.y + ring_r + 24.0), def_txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)

	# Fitted module slots arranged left & right of the ring with radial leader lines
	_slot_rects.clear()
	var left_x := ox + 28.0
	var right_x := ring_c.x + ring_r + 36.0
	var card_w := (ring_c.x - ring_r - 36.0) - left_x
	var card_h := 66.0
	var half := ceili(float(slots.size()) * 0.5)
	for i in slots.size():
		var sl: Dictionary = slots[i]
		var on_right := i >= half
		var row := i - half if on_right else i
		var cx := right_x if on_right else left_x
		var cy := oy + 148.0 + float(row) * (card_h + 14.0)
		var r := Rect2(cx, cy, card_w, card_h)
		_slot_rects.append(r)

		var selected := (i == _selected_idx)
		var empty := String(sl.name).begins_with("[EMPTY")
		var border_col := Palette.AMBER if selected else (Color(Palette.TEAL, 0.35) if empty else Palette.TEAL)
		draw_rect(r, Color(Palette.VIOLET_DEEP, 0.72) if selected else Color(Palette.NAVY, 0.8), true)
		draw_rect(r, border_col, false, 1.5 if selected else 1.0)

		# Leader line from card edge to ring perimeter
		var anchor := Vector2(cx if on_right else cx + card_w, cy + card_h * 0.5)
		var dir := (anchor - ring_c).normalized()
		var ring_pt := ring_c + dir * ring_r
		draw_line(anchor, ring_pt, Color(Palette.AMBER if selected else Palette.TEAL, 0.55 if selected else 0.25), 1.2)
		draw_circle(ring_pt, 3.0, Palette.AMBER if selected else Palette.TEAL)

		draw_string(font, Vector2(cx + 10, cy + 20), "[%s] %s" % [sl.code, sl.slot],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.AMBER if selected else Color(Palette.TEAL, 0.8))
		draw_string(font, Vector2(cx + 10, cy + 40), String(sl.name),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Palette.FOAM, 0.45) if empty else Palette.FOAM)
		draw_string(font, Vector2(cx + 10, cy + 58), "PG %.0f MW  ·  LU %.0f" % [float(sl.pg), float(sl.lu)],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(Palette.TEAL, 0.7))

	# Bottom inspector & quick actions
	var foot_y := oy + ph - 82.0
	draw_line(Vector2(ox + 28, foot_y), Vector2(ox + pw - 28, foot_y), Color(Palette.TEAL, 0.35), 1.0)
	if slots.size() > 0:
		var sel: Dictionary = slots[_selected_idx]
		draw_string(font, Vector2(ox + 28, foot_y + 26), "SELECTED [%s] %s — %s" % [sel.code, sel.name, sel.desc],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.FOAM)
	_weapon_btn_rect = Rect2(ox + 28, foot_y + 38, 330, 28)
	draw_rect(_weapon_btn_rect, Palette.NAVY, true)
	draw_rect(_weapon_btn_rect, Palette.AMBER, false, 1.0)
	draw_string(font, Vector2(_weapon_btn_rect.position.x + 10, _weapon_btn_rect.position.y + 19),
			"[3] TOGGLE DART TUBE / PULSE LASER", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER)
	var hint_txt := _flash if _flash != "" else "READ-ONLY MODULE TELEMETRY · REFIT MODULES/HULL AT STATION OR HAB POD · [3]/[V] DART<->LASER FREE"
	draw_string(font, Vector2(ox + 376, foot_y + 57), hint_txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.AMBER if _flash != "" else Color(Palette.TEAL, 0.75))
