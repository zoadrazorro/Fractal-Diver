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
var _tab_skills_rect := Rect2()
var _attr_btn_rects: Dictionary = {}
var _respec_btn_rect := Rect2()
var _skill_tree_rects: Dictionary = {}
var _skill_node_rects: Array[Dictionary] = []
var _mastery_rect := Rect2()
var _mastery_scroll := 0
var _mastery_total := 0
var _mastery_vis := 4
var _skill_tree_id := "weapons"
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
		elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_C:
			_view_mode = "fitting"
			_flash = ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_P:
			_view_mode = "pilot" if _view_mode != "pilot" else "fitting"
			_flash = ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_S:
			_view_mode = "skills" if _view_mode != "skills" else "fitting"
			_flash = ""
			queue_redraw()
			get_viewport().set_input_as_handled()
		elif _view_mode == "skills":
			_handle_skills_key(event)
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
		if _view_mode == "skills":
			if _mastery_rect.has_point(pos) or _mastery_total > _mastery_vis:
				_mastery_scroll = UiText.clamp_scroll(_mastery_scroll + step, _mastery_total, _mastery_vis)
				queue_redraw()
				accept_event()
				return
		elif _view_mode == "fitting":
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
		if _tab_skills_rect.has_point(pos):
			_view_mode = "skills"
			_flash = ""
			queue_redraw()
			return
		if _view_mode == "skills":
			for tid in _skill_tree_rects:
				if (_skill_tree_rects[tid] as Rect2).has_point(pos):
					_skill_tree_id = str(tid)
					_flash = ""
					queue_redraw()
					return
			for nr in _skill_node_rects:
				if (nr.rect as Rect2).has_point(pos):
					_try_unlock_skill(str(nr.tree), str(nr.branch), int(nr.row), str(nr.name))
					queue_redraw()
					return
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


func _available_weapons() -> Array[String]:
	var list: Array[String] = []
	if Game.has_method("available_weapons"):
		for w in Game.call("available_weapons"):
			list.append(String(w))
	else:
		list = ["dart", "pulse_laser"]
	var raw_fitted: Variant = Game.get("fitted_modules")
	if raw_fitted is Array and ResourceLoader.exists("res://scripts/fitting/module_def.gd"):
		var mod_cls: Variant = load("res://scripts/fitting/module_def.gd")
		for mid in raw_fitted:
			var id := String(mid)
			if list.has(id):
				continue
			var md: Variant = mod_cls.call("get_module", id) if mod_cls != null else null
			if md != null and String(md.get("slot")) == "high" and String(md.get("mod_type")) != "harvester" and not id.begins_with("drill"):
				if float(md.get("dps")) > 0.0 or String(md.get("damage_type")) != "" or id in ["pulse_laser", "sonic_emitter"]:
					list.append(id)
	return list


func _weapon_label(id: String) -> String:
	if id in ["dart", "pulse_laser", "sonic_emitter"] and Game.has_method("weapon_label"):
		return String(Game.call("weapon_label", id))
	if ResourceLoader.exists("res://scripts/fitting/module_def.gd"):
		var mod_cls: Variant = load("res://scripts/fitting/module_def.gd")
		var md: Variant = mod_cls.call("get_module", id) if mod_cls != null else null
		if md != null:
			var dt := String(md.get("damage_type"))
			return "%s (%s)" % [String(md.get("name")), dt.capitalize() if dt != "" else "Weapon"]
	return id.capitalize()


func _weapon_short_label(id: String) -> String:
	if id in ["dart", "pulse_laser", "sonic_emitter"] and Game.has_method("weapon_short_label"):
		return String(Game.call("weapon_short_label", id))
	if ResourceLoader.exists("res://scripts/fitting/module_def.gd"):
		var mod_cls: Variant = load("res://scripts/fitting/module_def.gd")
		var md: Variant = mod_cls.call("get_module", id) if mod_cls != null else null
		if md != null:
			return String(md.get("name")).to_upper()
	return id.to_upper()


func _toggle_weapon() -> void:
	var list := _available_weapons()
	var cur := String(Game.get("equipped_weapon")) if Game.get("equipped_weapon") != null else "dart"
	if list.size() <= 3 and Game.has_method("toggle_weapon") and list.all(func(x: String) -> bool: return x in ["dart", "pulse_laser", "sonic_emitter"]):
		var nxt := String(Game.call("toggle_weapon"))
		_flash = "Primary weapon -> %s" % _weapon_label(nxt)
		fitting_changed.emit()
		return
	var idx := list.find(cur)
	var nxt: String = list[(idx + 1) % list.size()] if idx >= 0 else list[0]
	if Game.get("equipped_weapon") != null:
		Game.set("equipped_weapon", nxt)
		if Game.has_signal("weapon_toggled"):
			Game.weapon_toggled.emit(nxt)
		_flash = "Primary weapon -> %s" % _weapon_label(nxt)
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


func _mastery_levels() -> Dictionary:
	var out: Dictionary = {}
	var raw: Variant = Game.get("module_mastery")
	if raw is Dictionary:
		for k in (raw as Dictionary):
			var v: Variant = (raw as Dictionary)[k]
			out[k] = int((v as Dictionary).get("level", 0)) if v is Dictionary else int(v)
	return out


func _build_slots_data() -> Dictionary:
	var hull_id := String(Game.get("hull_id")) if Game.get("hull_id") != null else "diver_mk1"
	var hull_class := "diver"
	var hull_name := "DIVER MK I"
	var pg_max := 40.0
	var lu_max := 25.0
	var ec_max := 100.0
	var pressure_rating := 1
	var cargo_cap := 120
	var cap_high := 2
	var cap_mid := 2
	var cap_low := 2
	var cap_core := 1
	var cap_graft := 1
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
				if hd.get("cargo_cap") != null:
					cargo_cap = int(hd.get("cargo_cap"))
				if hd.get("high_slots") != null:
					cap_high = int(hd.get("high_slots"))
				if hd.get("mid_slots") != null:
					cap_mid = int(hd.get("mid_slots"))
				if hd.get("low_slots") != null:
					cap_low = int(hd.get("low_slots"))
				if hd.get("core_slots") != null:
					cap_core = int(hd.get("core_slots"))
				if hd.get("graft_slots") != null:
					cap_graft = int(hd.get("graft_slots"))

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
		var s_ranks: Dictionary = Game.skill_ranks if Game.get("skill_ranks") is Dictionary else {}
		var m_mastery: Dictionary = _mastery_levels()
		var ng_c: int = int(Game.ng_cycle) if Game.get("ng_cycle") != null else 0
		if fit_cls != null and fit_cls.has_method("from_ids"):
			var fit: Variant = fit_cls.call("from_ids", hull_id, active_ids, attrs, s_ranks, m_mastery, ng_c)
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

		var counts := {"high": 0, "mid": 0, "low": 0, "core": 0, "graft": 0}
		if mod_cls != null and mod_cls.has_method("get_module"):
			for mid in active_ids:
				var md: Variant = mod_cls.call("get_module", mid)
				if md != null:
					var sl_t := String(md.get("slot"))
					counts[sl_t] = int(counts.get(sl_t, 0)) + 1
					var slot_label := "CORE BAY" if sl_t == "core" else ("BIO GRAFT" if sl_t == "graft" else sl_t.to_upper())
					slots.append({
						"code": "%s%d" % [sl_t.to_upper().substr(0, 1), counts[sl_t]],
						"slot": slot_label,
						"name": String(md.get("name")),
						"pg": float(md.get("pg")),
						"lu": float(md.get("logic")),
						"desc": String(md.get("desc")),
					})

		if weap == "dart" and counts["high"] < cap_high:
			slots.insert(0, {
				"code": "H0", "slot": "HIGH · BOW",
				"name": "Dart Tube Mk I", "pg": 4.0, "lu": 3.0,
				"desc": "Kinetic dart launcher · uses cargo ammo",
			})
			pg_used += 4.0
			lu_used += 3.0

		# Pad every hull slot category (High, Mid, Low, Core, Graft) up to hull capacity.
		var empty_specs := [
			{"key": "high", "cap": cap_high, "code": "H", "slot": "HIGH", "name": "[EMPTY HIGH SLOT]", "desc": "Available bow mount"},
			{"key": "mid", "cap": cap_mid, "code": "M", "slot": "MID", "name": "[EMPTY MID SLOT]", "desc": "Available sail system"},
			{"key": "low", "cap": cap_low, "code": "L", "slot": "LOW", "name": "[EMPTY LOW SLOT]", "desc": "Available ballast bay"},
			{"key": "core", "cap": cap_core, "code": "C", "slot": "CORE BAY", "name": "[EMPTY CORE SLOT]", "desc": "Core Bay mount (QAD / Voidic Reactor / Wormhole / Recursion Engine)"},
			{"key": "graft", "cap": cap_graft, "code": "G", "slot": "BIO GRAFT", "name": "[EMPTY GRAFT SLOT]", "desc": "Bio-Graft augmentation bay"},
		]
		for es in empty_specs:
			var k := String(es.key)
			var cap := int(es.cap)
			while int(counts.get(k, 0)) < cap:
				counts[k] = int(counts.get(k, 0)) + 1
				slots.append({
					"code": "%s%d" % [String(es.code), int(counts[k])],
					"slot": String(es.slot),
					"name": String(es.name),
					"pg": 0.0,
					"lu": 0.0,
					"desc": String(es.desc),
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
		"cap_high": cap_high, "cap_mid": cap_mid, "cap_low": cap_low,
		"cap_core": cap_core, "cap_graft": cap_graft,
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
	var hdr_title := "SHIP FITTING BAY  ·  %s  ·  PRESSURE MK %s (SAFE TO TIER %s)" % [
		data.hull_name, WorldLaws.roman(data.pressure_rating), WorldLaws.roman(data.pressure_rating + 1)]
	if _view_mode == "pilot":
		hdr_title = "PILOT CHARACTER SHEET  ·  LV %d" % Game.pilot_level
	elif _view_mode == "skills":
		hdr_title = "SKILL TREES & MASTERY  ·  CLEARANCE TIER %s  ·  NG+%d" % [
			WorldLaws.roman(Game.clearance_tier()), int(Game.ng_cycle)]
	_tab_fitting_rect = Rect2(ox + pw - 710, oy + 14, 136, 32)
	_tab_pilot_rect = Rect2(ox + pw - 564, oy + 14, 168, 32)
	_tab_skills_rect = Rect2(ox + pw - 386, oy + 14, 172, 32)
	_close_rect = Rect2(ox + pw - 204, oy + 14, 176, 32)
	UiText.draw_fit(self, font, Vector2(ox + 28, oy + 38), hdr_title,
			pw - 746.0, 20, Palette.TEAL, 12)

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

	var skl_on := _view_mode == "skills"
	var total_sp := 0
	for k in ["weapons", "armor", "wildcard"]:
		total_sp += int(Game.synapse_points.get(k, 0))
	var skl_col := Palette.AMBER if (skl_on or total_sp > 0) else Palette.TEAL
	draw_rect(_tab_skills_rect, Palette.VIOLET_DEEP if skl_on else Palette.NAVY, true)
	draw_rect(_tab_skills_rect, skl_col, false, 1.3 if (skl_on or total_sp > 0) else 1.0)
	var skl_lbl := "[S] SKILLS (+%d)" % total_sp if total_sp > 0 else "[S] SKILL TREES"
	UiText.draw_fit(self, font, Vector2(_tab_skills_rect.position.x + 10, _tab_skills_rect.position.y + 22),
			skl_lbl, _tab_skills_rect.size.x - 20.0, 14, skl_col)

	draw_rect(_close_rect, Palette.NAVY, true)
	draw_rect(_close_rect, Palette.AMBER, false, 1.2)
	UiText.draw_fit(self, font, Vector2(_close_rect.position.x + 10, _close_rect.position.y + 22),
			"[TAB / ESC] CLOSE", _close_rect.size.x - 20.0, 14, Palette.AMBER)

	if _view_mode == "pilot":
		_draw_pilot_sheet(font, ox, oy, pw, ph, data)
		return
	if _view_mode == "skills":
		_draw_skills_tab(font, ox, oy, pw, ph)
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
	var def_txt := "SHLD %d · ARMR %d · STRC %d · CARGO %d m3 · C:%d G:%d" % [
		int(sh_cur), int(ar_cur), int(st_cur), data.cargo_cap, int(data.get("cap_core", 1)), int(data.get("cap_graft", 1))]
	UiText.draw_fit(self, font, Vector2(ring_c.x - ring_r - 28.0, ring_c.y + ring_r + 24.0), def_txt,
			(ring_r + 28.0) * 2.0, 13, Palette.TEAL, 9, HORIZONTAL_ALIGNMENT_CENTER)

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
	var w_short := _weapon_short_label(cur_w)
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
		fit = Fitting.from_ids(Game.hull_id, Game.fitted_modules, Game.pilot_attrs, Game.skill_ranks, _mastery_levels(), Game.ng_cycle)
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

	var hint_txt := _flash if _flash != "" else "[P / C / S] SWITCH TAB  ·  [1-4] SPEND POINTS  ·  [R] RESPEC AT STATION"
	UiText.draw_fit(self, font, Vector2(ox + 28, oy + ph - 25.0), hint_txt,
			pw - 56.0, 14, Palette.AMBER if _flash != "" else Color(Palette.TEAL, 0.75), 11)


func _try_unlock_skill(tree_id: String, branch_id: String, row: int, node_name: String = "") -> void:
	var res: Dictionary = Game.unlock_skill_node(tree_id, branch_id, row)
	if bool(res.get("ok", false)):
		var nm := node_name if node_name != "" else "%s R%d" % [branch_id.capitalize(), row]
		_flash = "Unlocked %s (%s · Row %d)!" % [nm, tree_id.to_upper(), row]
		fitting_changed.emit()
	else:
		_flash = str(res.get("reason", "Cannot unlock skill node."))


func _handle_skills_key(event: InputEvent) -> void:
	var tree_order := ["weapons", "armor", "wildcard"]
	if event.is_action_pressed("menu_right"):
		var idx := tree_order.find(_skill_tree_id)
		_skill_tree_id = tree_order[(idx + 1) % tree_order.size()]
		_flash = ""
		return
	if event.is_action_pressed("menu_left"):
		var idx := tree_order.find(_skill_tree_id)
		_skill_tree_id = tree_order[wrapi(idx - 1, 0, tree_order.size())]
		_flash = ""
		return
	var c := InputSetup.choice_index(event)
	if c >= 0 and c < 5:
		var t_def: Dictionary = SkillTrees.tree_def().get(_skill_tree_id, {})
		var branches: Array = t_def.get("branches", [])
		if c < branches.size():
			var bd: Dictionary = branches[c] as Dictionary
			var bid := str(bd.get("id", ""))
			var max_r := SkillTrees.max_row_for_cycle(int(Game.ng_cycle))
			var next_row := 1
			for r in range(1, max_r + 1):
				if not Game.has_skill_node(_skill_tree_id, bid, r):
					next_row = r
					break
			var nd := SkillTrees.recursive_node_def(_skill_tree_id, bid, next_row)
			_try_unlock_skill(_skill_tree_id, bid, next_row, str(nd.get("name", "")))


func _draw_skills_tab(font: Font, ox: float, oy: float, pw: float, ph: float) -> void:
	_slot_rects.clear()
	_slot_rect_indices.clear()
	_attr_btn_rects.clear()
	_skill_tree_rects.clear()
	_skill_node_rects.clear()

	# Branch tree selector tabs: WEAPONS, ARMOR, WILDCARD + live Synapse Points
	var tree_ids: Array[String] = ["weapons", "armor", "wildcard"]
	var t_defs := SkillTrees.tree_def()
	var tab_x := ox + 28.0
	var tab_y := oy + 66.0
	var tab_w := 180.0
	for tid: String in tree_ids:
		var td: Dictionary = t_defs.get(tid, {})
		var sp_cnt := int(Game.synapse_points.get(tid, 0))
		var sel: bool = (_skill_tree_id == tid)
		var r := Rect2(tab_x, tab_y, tab_w, 30.0)
		_skill_tree_rects[tid] = r
		var col := Palette.AMBER if (sel or sp_cnt > 0) else Palette.TEAL
		draw_rect(r, Palette.VIOLET_DEEP if sel else Palette.NAVY, true)
		draw_rect(r, col, false, 1.4 if sel else 1.0)
		UiText.draw_fit(self, font, Vector2(r.position.x + 10.0, r.position.y + 20.0),
				"%s (%d SP)" % [str(td.get("name", tid.to_upper())), sp_cnt], r.size.x - 20.0, 13, col, 10)
		tab_x += tab_w + 10.0

	var ng_c := int(Game.ng_cycle)
	var max_r := SkillTrees.max_row_for_cycle(ng_c)
	var clearance := Game.clearance_tier()
	var ng_tag := "NG+%d RECURSIVE ACTIVE (ROWS 6-%d · x%.2f)" % [ng_c, max_r, Game.recursion_bonus()] if ng_c > 0 else "NG+ RECURSIVE: ROWS 6+ IN NG+ (CLEARANCE T%d)" % clearance
	var sp_summary := "SYNAPSE W:%d  A:%d  X:%d   ·   %s" % [
		int(Game.synapse_points.get("weapons", 0)),
		int(Game.synapse_points.get("armor", 0)),
		int(Game.synapse_points.get("wildcard", 0)),
		ng_tag,
	]
	UiText.draw_fit(self, font, Vector2(tab_x + 8.0, tab_y + 20.0), sp_summary,
			(ox + pw - 28.0) - (tab_x + 8.0), 13, Palette.AMBER if ng_c > 0 else Palette.TEAL, 10)

	# 5 Branches x 5 Rows (+ NG+ Recursive row slot)
	var cur_tree: Dictionary = t_defs.get(_skill_tree_id, {})
	var branches: Array = cur_tree.get("branches", [])
	var grid_y := oy + 108.0
	var mastery_top := oy + ph - 142.0
	var grid_h := mastery_top - grid_y - 8.0
	var col_gap := 10.0
	var col_w := (pw - 56.0 - col_gap * 4.0) / 5.0
	var show_rec_slot := ng_c > 0
	var row_slots := 6 if show_rec_slot else 5
	var ng_note_h := 0.0 if show_rec_slot else 16.0
	var row_gap := 5.0
	var card_h := clampf((grid_h - 24.0 - ng_note_h - float(row_slots - 1) * row_gap) / float(row_slots), 46.0, 88.0)

	for b_idx in branches.size():
		var bd: Dictionary = branches[b_idx] as Dictionary
		var bid := str(bd.get("id", ""))
		var bx := ox + 28.0 + float(b_idx) * (col_w + col_gap)
		UiText.draw_fit(self, font, Vector2(bx, grid_y + 15.0),
				"[%d] %s" % [b_idx + 1, str(bd.get("name", bid)).to_upper()], col_w, 13, Palette.AMBER, 10)

		var rows_to_draw: Array[int] = [1, 2, 3, 4, 5]
		if show_rec_slot:
			var rec_r := 6
			for rr in range(6, max_r + 1):
				rec_r = rr
				if not Game.has_skill_node(_skill_tree_id, bid, rr):
					break
			rows_to_draw.append(rec_r)

		var cy := grid_y + 24.0
		for r_num in rows_to_draw:
			var nd := SkillTrees.recursive_node_def(_skill_tree_id, bid, r_num)
			var unlocked := Game.has_skill_node(_skill_tree_id, bid, r_num)
			var prev_ok := (r_num == 1) or Game.has_skill_node(_skill_tree_id, bid, r_num - 1)
			var is_next := (not unlocked) and prev_ok and (r_num <= clearance) and (r_num <= 5 or ng_c > 0)
			var is_ks := bool(nd.get("keystone", false))

			var status_str := ""
			var st_col := Color(Palette.FOAM, 0.45)
			var fill_col := Color(Palette.NAVY, 0.80)
			var border_col := Color(Palette.TEAL, 0.30)
			if unlocked:
				status_str = "[UNLOCKED]" if r_num <= 5 else "[UNLOCKED · NG+ RECURSIVE]"
				st_col = Palette.AMBER if is_ks else Palette.TEAL
				fill_col = Color(Palette.VIOLET_DEEP, 0.62)
				border_col = Palette.AMBER if is_ks else Palette.TEAL
			elif is_next:
				status_str = "[%d] [NEXT]%s" % [b_idx + 1, " · NG+ RECURSIVE" if r_num >= 6 else ""]
				st_col = Palette.AMBER
				fill_col = Color(Palette.VIOLET_DEEP, 0.78)
				border_col = Palette.AMBER
			elif r_num >= 6 and ng_c <= 0:
				status_str = "NG+ RECURSIVE"
				st_col = Palette.VIOLET.lightened(0.45)
				border_col = Color(Palette.VIOLET.lightened(0.35), 0.5)
			elif r_num > clearance:
				status_str = "[LOCKED · TIER %d]" % r_num
			else:
				status_str = "[LOCKED · R%d]" % (r_num - 1)

			var card_r := Rect2(bx, cy, col_w, card_h)
			draw_rect(card_r, fill_col, true)
			draw_rect(card_r, border_col, false, 1.4 if (is_next or (unlocked and is_ks)) else 1.0)
			_skill_node_rects.append({
				"rect": card_r, "tree": _skill_tree_id, "branch": bid,
				"row": r_num, "name": str(nd.get("name", "")),
			})

			var inner := col_w - 14.0
			var ks_tag := " ★" if is_ks else ""
			UiText.draw_fit(self, font, Vector2(bx + 7.0, cy + 15.0),
					"R%d%s · %s" % [r_num, ks_tag, status_str], inner, 11, st_col, 9)
			UiText.draw_fit(self, font, Vector2(bx + 7.0, cy + 31.0),
					str(nd.get("name", "")), inner, 13, Palette.FOAM if (unlocked or is_next) else Color(Palette.FOAM, 0.60), 10)
			UiText.draw_fit(self, font, Vector2(bx + 7.0, cy + 45.0),
					str(nd.get("desc", "")), inner, 11, Color(Palette.TEAL, 0.88) if (unlocked or is_next) else Color(Palette.TEAL, 0.50), 9)
			cy += card_h + row_gap

		if not show_rec_slot:
			UiText.draw_fit(self, font, Vector2(bx, cy + 12.0),
					"NG+ RECURSIVE R6+: %s" % str(bd.get("core_stat", "")), col_w, 10, Palette.VIOLET.lightened(0.45), 9)

	# Bottom Module Mastery readout
	_mastery_rect = Rect2(ox + 28.0, mastery_top, pw - 56.0, 88.0)
	draw_rect(_mastery_rect, Color(Palette.NAVY, 0.85), true)
	draw_rect(_mastery_rect, Color(Palette.TEAL, 0.45), false, 1.0)
	var m_keys := Game.module_mastery.keys()
	m_keys.sort()
	_mastery_total = m_keys.size()
	_mastery_vis = 3
	_mastery_scroll = UiText.clamp_scroll(_mastery_scroll, _mastery_total, _mastery_vis)
	UiText.draw_fit(self, font, Vector2(_mastery_rect.position.x + 12.0, mastery_top + 18.0),
			"MODULE MASTERY (%d families · +2%% primary stat & +1 Synapse Pt/lv · capped at Clearance T%d)" % [m_keys.size(), clearance],
			_mastery_rect.size.x - 24.0, 12, Palette.AMBER if m_keys.size() > 0 else Palette.TEAL, 10)
	if m_keys.is_empty():
		UiText.draw_fit(self, font, Vector2(_mastery_rect.position.x + 12.0, mastery_top + 42.0),
				"No Module Mastery XP recorded yet — mine veins, fire weapons, and survive hits to level module families.",
				_mastery_rect.size.x - 24.0, 12, Color(Palette.FOAM, 0.6), 10)
	else:
		var m_end := mini(m_keys.size(), _mastery_scroll + _mastery_vis)
		var my := mastery_top + 38.0
		for i in range(_mastery_scroll, m_end):
			var fid := str(m_keys[i])
			var entry: Dictionary = Game.module_mastery.get(fid, {}) as Dictionary
			var lv := int(entry.get("level", 0))
			var xp := int(entry.get("xp", 0))
			var need := 100 * (lv + 1)
			var m_tree := str(entry.get("tree", "wildcard")).to_upper()
			var row_txt := "%-22s  LV %d (+%d%%)   XP %d/%d   [%s]" % [fid.to_upper(), lv, lv * 2, xp, need, m_tree]
			UiText.draw_fit(self, font, Vector2(_mastery_rect.position.x + 12.0, my),
					row_txt, _mastery_rect.size.x - 36.0, 12, Palette.FOAM, 10)
			my += 18.0
		if _mastery_total > _mastery_vis:
			UiText.draw_scrollbar(self, Rect2(_mastery_rect.end.x - 10.0, mastery_top + 24.0, 6.0, 56.0),
					_mastery_scroll, _mastery_total, _mastery_vis, Palette.TEAL)

	var hint_txt := _flash if _flash != "" else "[1-5 / CLICK] UNLOCK [NEXT] NODE  ·  [LEFT/RIGHT] SWITCH TREE  ·  [WHEEL] SCROLL MASTERY  ·  [C / P] SWITCH TAB"
	UiText.draw_fit(self, font, Vector2(ox + 28.0, oy + ph - 25.0), hint_txt,
			pw - 56.0, 14, Palette.AMBER if _flash != "" else Color(Palette.TEAL, 0.75), 10)
