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
var _slot_scroll := 0
var _desc_scroll := 0
var _last_slot_count := 0
var _foot_y := 0.0
var _slot_rects: Array[Rect2] = []
var _slot_rect_indices: Array[int] = []
var _close_rect := Rect2()
var _weapon_btn_rect := Rect2()
var _tab_fitting_rect := Rect2()
var _tab_pilot_rect := Rect2()
var _attr_btn_rects: Dictionary = {}
var _respec_btn_rect := Rect2()
var _view_mode := "fitting"
var _flash := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	_flash = ""
	_slot_scroll = 0
	_desc_scroll = 0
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
	if event.is_pressed() and not event.is_echo():
		if event.is_action_pressed("fitting"):
			toggle()
			get_viewport().set_input_as_handled()
			return
		if not visible:
			return
		if event.is_action_pressed("menu_back"):
			close()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and ((event as InputEventKey).physical_keycode == KEY_P or (event as InputEventKey).physical_keycode == KEY_C):
			_view_mode = "pilot" if _view_mode == "fitting" else "fitting"
			_flash = ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif _view_mode == "pilot":
			if event.is_action_pressed("choice_1"):
				_try_spend_attr("hull")
			elif event.is_action_pressed("choice_2"):
				_try_spend_attr("drive")
			elif event.is_action_pressed("choice_3"):
				_try_spend_attr("sync")
			elif event.is_action_pressed("choice_4"):
				_try_spend_attr("cognition")
			elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_R:
				_try_respec()
			queue_redraw()
		elif event.is_action_pressed("menu_up"):
			var slots: Array = _build_slots_data().slots
			if slots.size() > 0:
				_selected_idx = (_selected_idx - 1 + slots.size()) % slots.size()
				_desc_scroll = 0
				_sync_slot_scroll(slots.size())
				queue_redraw()
		elif event.is_action_pressed("menu_down"):
			var slots: Array = _build_slots_data().slots
			if slots.size() > 0:
				_selected_idx = (_selected_idx + 1) % slots.size()
				_desc_scroll = 0
				_sync_slot_scroll(slots.size())
				queue_redraw()
		elif event.is_action_pressed("choice_3") or event.is_action_pressed("toggle_weapon"):
			_toggle_weapon()
			queue_redraw()


func _sync_slot_scroll(total_slots: int) -> void:
	var vis_per_side := 5
	var max_vis := vis_per_side * 2
	if total_slots <= max_vis:
		_slot_scroll = 0
		return
	var row := _selected_idx / 2
	var total_rows := ceili(float(total_slots) * 0.5)
	if row < _slot_scroll:
		_slot_scroll = row
	elif row >= _slot_scroll + vis_per_side:
		_slot_scroll = row - vis_per_side + 1
	_slot_scroll = UiText.clamp_scroll(_slot_scroll, total_rows, vis_per_side)


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var step := UiText.wheel_step(event)
	if step != 0:
		var pos := (event as InputEventMouseButton).position
		if pos.y >= _foot_y and _foot_y > 0.0:
			_desc_scroll = maxi(0, _desc_scroll + step)
		elif _last_slot_count > 0:
			_selected_idx = clampi(_selected_idx + step, 0, _last_slot_count - 1)
			_desc_scroll = 0
			_sync_slot_scroll(_last_slot_count)
		queue_redraw()
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		if _close_rect.has_point(pos):
			close()
			return
		if _tab_fitting_rect.has_point(pos):
			_view_mode = "fitting"
			_flash = ""
			queue_redraw()
			return
		if _tab_pilot_rect.has_point(pos):
			_view_mode = "pilot"
			_flash = ""
			queue_redraw()
			return
		if _view_mode == "pilot":
			for aid in _attr_btn_rects:
				if (_attr_btn_rects[aid] as Rect2).has_point(pos):
					_try_spend_attr(str(aid))
					queue_redraw()
					return
			if _respec_btn_rect.has_point(pos):
				_try_respec()
				queue_redraw()
				return
			return
		if _weapon_btn_rect.has_point(pos):
			_toggle_weapon()
			queue_redraw()
			return
		for i in _slot_rects.size():
			if _slot_rects[i].has_point(pos):
				_selected_idx = _slot_rect_indices[i] if i < _slot_rect_indices.size() else i
				_desc_scroll = 0
				queue_redraw()
				return


func _toggle_weapon() -> void:
	if Game.has_method("toggle_weapon"):
		var nxt := String(Game.call("toggle_weapon"))
		_flash = "Primary weapon -> %s" % Game.weapon_label(nxt)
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


func _try_spend_attr(attr_id: String) -> void:
	if Game.spend_attr(attr_id, 1):
		_flash = "+1 %s allocated (%d remaining)." % [attr_id.to_upper(), Game.pilot_unspent]
		fitting_changed.emit()
	else:
		_flash = "No unspent Pilot Attribute points available."


func _try_respec() -> void:
	var res: Dictionary = Game.respec_pilot()
	if bool(res.get("ok", false)):
		_flash = "Neural Recalibration complete: %d pts refunded (-%d qb)." % [int(res.refunded), int(res.cost)]
		fitting_changed.emit()
	else:
		_flash = str(res.get("reason", "Unable to recalibrate."))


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
		elif weap == "sonic_emitter" and not active_ids.has("sonic_emitter"):
			active_ids.append("sonic_emitter")
		if Game.upgrade != "" and not active_ids.has(Game.upgrade):
			active_ids.append(Game.upgrade)

		var attrs: Dictionary = Game.pilot_attrs if Game.get("pilot_attrs") is Dictionary else {}
		if fit_cls != null and fit_cls.has_method("from_ids"):
			var fit: Variant = fit_cls.call("from_ids", hull_id, active_ids, attrs)
			if fit != null:
				pg_used = float(fit.get("pg_used"))
				lu_used = float(fit.get("logic_used"))
				pg_max += float(fit.get("pilot_pg_bonus"))
				lu_max += float(fit.get("pilot_logic_bonus"))
				ec_max = ec_max * float(fit.get("charge_mult")) + float(fit.get("pilot_charge_flat"))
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
	UiText.draw_fit(self, font, pos, "%-14s %5.1f / %5.1f %s" % [label, used, total, unit], width, 16, col, 11)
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
	var frame := Rect2(ox, oy, pw, ph)
	draw_rect(frame, Color(Palette.NAVY_DEEP, 0.72), true)
	UiText.draw_window_bg(self, frame)
	draw_rect(frame, Color(Palette.TEAL, 0.55), false, 1.5)

	var data := _build_slots_data()
	var slots: Array[Dictionary] = data.slots
	_selected_idx = clampi(_selected_idx, 0, maxi(0, slots.size() - 1))

	# Header + Mode Tabs
	var hdr_title := "PILOT CHARACTER SHEET  ·  LV %d" % Game.pilot_level if _view_mode == "pilot" else "SHIP FITTING BAY  ·  %s  ·  PRESSURE MK %s (SAFE TO TIER %s)" % [
		data.hull_name, WorldLaws.roman(data.pressure_rating), WorldLaws.roman(data.pressure_rating + 1)]
	_tab_fitting_rect = Rect2(ox + pw - 566, oy + 14, 152, 32)
	_tab_pilot_rect = Rect2(ox + pw - 404, oy + 14, 184, 32)
	_close_rect = Rect2(ox + pw - 210, oy + 14, 184, 32)
	UiText.draw_fit(self, font, Vector2(ox + 28, oy + 38), hdr_title,
			pw - 610.0, 22, Palette.TEAL, 14)

	var fit_on := _view_mode == "fitting"
	draw_rect(_tab_fitting_rect, Palette.VIOLET_DEEP if fit_on else Palette.NAVY, true)
	draw_rect(_tab_fitting_rect, Palette.AMBER if fit_on else Color(Palette.TEAL, 0.5), false, 1.3 if fit_on else 1.0)
	UiText.draw_fit(self, font, Vector2(_tab_fitting_rect.position.x + 10, _tab_fitting_rect.position.y + 22),
			"[C] SHIP BAY", _tab_fitting_rect.size.x - 20.0, 14, Palette.AMBER if fit_on else Palette.TEAL)

	var pil_on := _view_mode == "pilot"
	var unsp: int = Game.pilot_unspent
	var pil_col := Palette.AMBER if (pil_on or unsp > 0) else Palette.TEAL
	draw_rect(_tab_pilot_rect, Palette.VIOLET_DEEP if pil_on else Palette.NAVY, true)
	draw_rect(_tab_pilot_rect, pil_col, false, 1.3 if (pil_on or unsp > 0) else 1.0)
	var pil_lbl := "[P] PILOT (+%d)" % unsp if unsp > 0 else "[P] PILOT SHEET"
	UiText.draw_fit(self, font, Vector2(_tab_pilot_rect.position.x + 10, _tab_pilot_rect.position.y + 22),
			pil_lbl, _tab_pilot_rect.size.x - 20.0, 14, pil_col)

	draw_rect(_close_rect, Palette.NAVY, true)
	draw_rect(_close_rect, Palette.AMBER, false, 1.2)
	draw_string(font, Vector2(_close_rect.position.x + 14, _close_rect.position.y + 22), "[TAB / ESC] CLOSE",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.AMBER)

	if _view_mode == "pilot":
		_draw_pilot_sheet(font, ox, oy, pw, ph, data)
		return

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
	_slot_rect_indices.clear()
	_last_slot_count = slots.size()
	var left_x := ox + 28.0
	var right_x := ring_c.x + ring_r + 36.0
	var card_w := (ring_c.x - ring_r - 36.0) - left_x
	var card_h := 66.0
	var vis_per_side := 5
	var total_rows := ceili(float(slots.size()) * 0.5)
	_slot_scroll = UiText.clamp_scroll(_slot_scroll, total_rows, vis_per_side)
	var start_i := _slot_scroll * 2
	var end_i := mini(slots.size(), start_i + vis_per_side * 2)
	for i in range(start_i, end_i):
		var sl: Dictionary = slots[i]
		var local_i := i - start_i
		var on_right := (local_i % 2) == 1
		var row := local_i / 2
		var cx := right_x if on_right else left_x
		var cy := oy + 148.0 + float(row) * (card_h + 14.0)
		var r := Rect2(cx, cy, card_w, card_h)
		_slot_rects.append(r)
		_slot_rect_indices.append(i)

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

		var inner := card_w - 20.0
		UiText.draw_fit(self, font, Vector2(cx + 10, cy + 20), "[%s] %s" % [sl.code, sl.slot],
				inner, 13, Palette.AMBER if selected else Color(Palette.TEAL, 0.8))
		UiText.draw_fit(self, font, Vector2(cx + 10, cy + 40), String(sl.name),
				inner, 16, Color(Palette.FOAM, 0.45) if empty else Palette.FOAM, 11)
		UiText.draw_fit(self, font, Vector2(cx + 10, cy + 58), "PG %.0f MW  ·  LU %.0f" % [float(sl.pg), float(sl.lu)],
				inner, 13, Color(Palette.TEAL, 0.7))

	if total_rows > vis_per_side:
		UiText.draw_scrollbar(self, Rect2(ox + pw - 16.0, oy + 148.0, 6.0, float(vis_per_side) * (card_h + 14.0) - 14.0),
				_slot_scroll, total_rows, vis_per_side, Palette.TEAL)

	# Bottom inspector & quick actions
	var foot_y := oy + ph - 96.0
	_foot_y = foot_y
	draw_line(Vector2(ox + 28, foot_y), Vector2(ox + pw - 28, foot_y), Color(Palette.TEAL, 0.35), 1.0)
	if slots.size() > 0:
		var sel: Dictionary = slots[_selected_idx]
		var desc_res := UiText.draw_wrapped_scrolled(self, font, Vector2(ox + 28, foot_y + 22),
				"SELECTED [%s] %s — %s" % [sel.code, sel.name, sel.desc],
				pw - 56.0, 14, Palette.FOAM, 17.0, 2, _desc_scroll, Palette.AMBER)
		_desc_scroll = int(desc_res.scroll)
	_weapon_btn_rect = Rect2(ox + 28, oy + ph - 44.0, 330, 28)
	draw_rect(_weapon_btn_rect, Palette.NAVY, true)
	draw_rect(_weapon_btn_rect, Palette.AMBER, false, 1.0)
	var cur_w := String(Game.get("equipped_weapon")) if Game.get("equipped_weapon") != null else "dart"
	var w_short := Game.weapon_short_label(cur_w) if Game.has_method("weapon_short_label") else cur_w.to_upper()
	UiText.draw_fit(self, font, Vector2(_weapon_btn_rect.position.x + 10, _weapon_btn_rect.position.y + 19),
			"[3/V] CYCLE WEAPON (%s)" % w_short, _weapon_btn_rect.size.x - 20.0, 14, Palette.AMBER)
	var hint_txt := _flash if _flash != "" else "READ-ONLY TELEMETRY · [WHEEL] SCROLL SLOTS/DESC · REFIT AT STATION OR HAB POD"
	UiText.draw_fit(self, font, Vector2(ox + 376, oy + ph - 25.0), hint_txt,
			pw - 376.0 - 28.0, 14, Palette.AMBER if _flash != "" else Color(Palette.TEAL, 0.75), 10)


func _draw_pilot_sheet(font: Font, ox: float, oy: float, pw: float, ph: float, _data: Dictionary) -> void:
	_slot_rects.clear()
	_slot_rect_indices.clear()
	_attr_btn_rects.clear()
	var s := _active_sub()
	var fit: Variant = s.get("fitting") if s else null
	if fit == null:
		fit = Fitting.from_ids(Game.hull_id, Game.fitted_modules, Game.pilot_attrs)
	var ch_ratio := float(s.call("charge_ratio")) if (s and s.has_method("charge_ratio")) else 1.0
	var sheet := PilotStats.derived_sheet(fit, Game.pilot_attrs, Depth.current_tier, Game.upgrade, ch_ratio)

	var lv: int = Game.pilot_level
	var xp: int = Game.pilot_xp
	var need: int = Game.xp_to_next()
	var unspent: int = Game.pilot_unspent
	var xp_frac := clampf(float(xp) / maxf(1.0, float(need)), 0.0, 1.0)
	_draw_budget_bar(font, Vector2(ox + 28, oy + 76), pw * 0.56, "PILOT LV %d XP" % lv, float(xp), float(need), "XP")
	var pts_col := Palette.AMBER if unspent > 0 else Palette.TEAL
	UiText.draw_fit(self, font, Vector2(ox + 48 + pw * 0.56, oy + 86),
			"UNSPENT ATTRIBUTE POINTS: %d   (%.0f%% TO LV %d)" % [unspent, xp_frac * 100.0, lv + 1],
			pw * 0.40 - 28.0, 16, pts_col, 11)

	# Left column: 4 Core Attributes + Neural Recalibration (Respec)
	var left_x := ox + 28.0
	var left_w := pw * 0.44 - 20.0
	var y := oy + 128.0
	UiText.draw_fit(self, font, Vector2(left_x, y), "CORE ATTRIBUTES ([1-4] OR CLICK +1)", left_w, 16, Palette.TEAL, 12)
	y += 14.0
	var keys := PilotStats.ATTR_IDS
	for idx in keys.size():
		var aid: String = keys[idx]
		var spec: Dictionary = PilotStats.ATTR_SPECS[aid]
		var val := int(Game.pilot_attrs.get(aid, 0))
		var card := Rect2(left_x, y, left_w, 82.0)
		draw_rect(card, Color(Palette.NAVY, 0.82), true)
		draw_rect(card, Color(Palette.TEAL, 0.45), false, 1.0)
		UiText.draw_fit(self, font, Vector2(card.position.x + 12, card.position.y + 24),
				"[%d] %s (%s) : %d" % [idx + 1, str(spec.name), str(spec.role), val],
				left_w - 86.0, 16, Palette.FOAM, 12)
		var btn := Rect2(card.end.x - 68.0, card.position.y + 8.0, 56.0, 26.0)
		_attr_btn_rects[aid] = btn
		var b_col := Palette.AMBER if unspent > 0 else Color(Palette.TEAL, 0.35)
		draw_rect(btn, Palette.VIOLET_DEEP if unspent > 0 else Palette.NAVY_DEEP, true)
		draw_rect(btn, b_col, false, 1.2)
		UiText.draw_fit(self, font, Vector2(btn.position.x + 14, btn.position.y + 19), "+1", btn.size.x - 16.0, 15, b_col)
		UiText.draw_wrapped(self, font, Vector2(card.position.x + 12, card.position.y + 46),
				str(spec.desc), left_w - 24.0, 13, Color(Palette.TEAL, 0.85), 16.0)
		y += 92.0

	var spent := PilotStats.total_spent(Game.pilot_attrs)
	var r_cost := PilotStats.respec_cost(lv)
	var can_respec := Game.at_station_bank() and spent > 0 and Game.qbits >= r_cost
	_respec_btn_rect = Rect2(left_x, y + 6.0, left_w, 34.0)
	var r_col := Palette.AMBER if can_respec else Color(Palette.TEAL, 0.45)
	draw_rect(_respec_btn_rect, Palette.NAVY, true)
	draw_rect(_respec_btn_rect, r_col, false, 1.2)
	var r_txt := "[R] NEURAL RECALIBRATION (%d qb)" % r_cost
	if not Game.at_station_bank():
		r_txt = "[R] RESPEC AT BENTHIC STATION (%d qb)" % r_cost
	UiText.draw_fit(self, font, Vector2(_respec_btn_rect.position.x + 12, _respec_btn_rect.position.y + 23),
			r_txt, left_w - 24.0, 14, r_col, 11)

	# Right column: Derived Character Sheet
	var right_x := left_x + left_w + 28.0
	var right_w := (ox + pw - 28.0) - right_x
	var ry := oy + 128.0
	UiText.draw_fit(self, font, Vector2(right_x, ry), "DERIVED TELEMETRY (%s)" % str(sheet.hull_name).to_upper(), right_w, 16, Palette.TEAL, 12)
	ry += 14.0
	var panel_r := Rect2(right_x, ry, right_w, ph - 196.0)
	draw_rect(panel_r, Color(Palette.NAVY, 0.82), true)
	draw_rect(panel_r, Color(Palette.TEAL, 0.45), false, 1.0)
	var lines: Array[String] = [
		"DEFENSE LAYERS   · EHP %.0f  (SHLD %.0f / ARMR %.0f / STRC %.0f)" % [sheet.ehp_total, sheet.shield_max, sheet.armor_max, sheet.struct_max],
		"PRESSURE RATING  · MK %s (Headroom %+d tier(s) at current depth)" % [WorldLaws.roman(int(sheet.pressure_rating)), int(sheet.pressure_headroom)],
		"ABYSSAL RESIST   · %+.0f%% global tier penalty" % float(sheet.abyssal_resist_penalty_pct),
		"PROPULSION       · %.1f m/s max cruise   · Tracking %+.0f%%" % [float(sheet.speed_mps), float(sheet.tracking_pct)],
		"",
		"KINETIC MULT     · x%.2f   · Dart Tube ~%.1f DPS" % [float(sheet.kin_dmg_mult), float(sheet.kin_dps)],
		"ENERGY/RES MULT  · x%.2f   · Pulse Laser ~%.1f DPS" % [float(sheet.energy_dmg_mult), float(sheet.laser_dps)],
		"SONIC PULSE DPS  · %s" % (("%.1f DPS" % float(sheet.sonic_dps)) if bool(sheet.sonic_active) else "Not Fitted"),
		"CRIT TELEMETRY   · %.1f%% chance   · x%.2f damage" % [float(sheet.crit_chance_pct), float(sheet.crit_mult)],
		"",
		"FITTING HEADROOM · PG %+0.1f MW   · Logic %+0.1f LU" % [float(sheet.pg_headroom), float(sheet.lu_headroom)],
		"ENGINE CHARGE    · %.0f EC max   · %.1f / s regen" % [float(sheet.ec_max), float(sheet.ec_regen)],
		"PHASE-LOCK BAND  · %+.1f%% total width modifier" % float(sheet.lock_band_bonus_pct),
		"SALVAGE & QBITS  · SF +%.0f%% (Rare eff %.1f%%) · QF +%.0f%%" % [float(sheet.salvage_find_pct), float(sheet.effective_rare_sf), float(sheet.qbit_find_pct)],
	]
	var ly := ry + 26.0
	for ln in lines:
		if ln == "":
			ly += 10.0
			continue
		var col := Palette.FOAM if ln.begins_with("DEFENSE") or ln.begins_with("KINETIC") or ln.begins_with("CRIT") else Palette.TEAL
		UiText.draw_fit(self, font, Vector2(right_x + 14, ly), ln, right_w - 28.0, 14, col, 11)
		ly += 24.0

	var hint_txt := _flash if _flash != "" else "[P / C] BACK TO SHIP BAY  ·  [1-4] SPEND POINTS  ·  [R] RESPEC AT STATION"
	UiText.draw_fit(self, font, Vector2(ox + 28, oy + ph - 25.0), hint_txt,
			pw - 56.0, 14, Palette.AMBER if _flash != "" else Color(Palette.TEAL, 0.75), 11)
