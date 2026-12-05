extends Control
## Diegetic onboarding mission ("CONTRACT 00: SHALLOWS CHECKOUT") briefed by
## Agent Vesper in a bottom-left ASCII portrait terminal panel. Non-blocking
## (mouse_filter = IGNORE) so twin-stick flight and combat work unimpeded.

signal mission_completed(reward_qbits: int)
signal mission_skipped

const PANEL_W := 624.0
const PANEL_H := 224.0
const PAD := 14.0
const PORTRAIT_W := 178.0
const REWARD_QBITS := 150
const AsciiPortraitScript := preload("res://scripts/ui/ascii_portrait.gd")

const TYPE_CPS := 64.0
const STEP_FLASH_S := 0.85
const DONE_TOAST_S := 3.6

var sub: Node2D
var krill: Node2D
var fitting_screen: Control

var active := true
var completed := false
var step_idx := 0

var _moved_dist := 0.0
var _last_sub_pos := Vector2.ZERO
var _has_pos := false
var _boosted := false
var _sonar_done := false
var _weapon_toggled := false
var _start_weapon := "dart"
var _enemy_killed := false
var _start_kills := 0
var _mined_done := false
var _start_locks := 0
var _start_ore := 0
var _docked_done := false
var _fitting_opened := false
var _fitting_closed_after := false
var _krill_spawned_for_step := false

var _type_t := 0.0
var _blink_t := 0.0
var _anim_t := 0.0
var _step_flash_t := 0.0
var _done_t := -1.0
var _done_msg := ""
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font
	_capture_baselines()


func _capture_baselines() -> void:
	_start_weapon = str(Game.get("equipped_weapon"))
	_start_kills = int(Game.stats.get("krill_killed", 0))
	_start_locks = int(Game.stats.get("locks_completed", 0))
	_start_ore = int(Game.stats.get("ore_mined", 0))


## Return the static ASCII portrait rows for verification or reuse.
func get_portrait_rows() -> Array:
	return AsciiPortraitScript.portrait_rows("vesper")


## Reset onboarding state when switching save slots or starting a new game.
func sync_with_game() -> void:
	if bool(Game.get("tutorial_completed")):
		active = false
		completed = true
		_done_t = -1.0
	else:
		active = true
		completed = false
		step_idx = 0
		_moved_dist = 0.0
		_has_pos = false
		_boosted = false
		_sonar_done = false
		_weapon_toggled = false
		_enemy_killed = false
		_mined_done = false
		_docked_done = false
		_fitting_opened = false
		_fitting_closed_after = false
		_krill_spawned_for_step = false
		_done_t = -1.0
		_type_t = 0.0
		_capture_baselines()
	queue_redraw()


func step_title() -> String:
	match step_idx:
		0:
			return "STEP 1/5 · HELM & SONAR"
		1:
			return "STEP 2/5 · WEAPONS & THREAT"
		2:
			return "STEP 3/5 · PHASE-LOCK EXTRACTION"
		3:
			return "STEP 4/5 · RETURN TO PRIMUS"
		4:
			return "STEP 5/5 · FITTING & TRENCHES"
		_:
			return "CONTRACT 00 COMPLETE"


func skip_mission() -> void:
	if not active and _done_t < 0.0:
		return
	active = false
	completed = false
	_done_msg = "DISPATCH DISMISSED [F1]"
	_done_t = 1.8
	mission_skipped.emit()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or completed:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_F1:
			skip_mission()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_anim_t += delta
	_blink_t += delta
	_type_t += delta
	_step_flash_t = maxf(0.0, _step_flash_t - delta)

	if _done_t >= 0.0:
		_done_t -= delta
		queue_redraw()
		return

	if not active or completed:
		return

	# Track step criteria even while modal screens open (Dock / Fitting).
	match step_idx:
		0:
			_tick_step_helm_sonar()
		1:
			_tick_step_combat()
		2:
			_tick_step_mining()
		3:
			_tick_step_dock()
		4:
			_tick_step_fitting()

	queue_redraw()


func _tick_step_helm_sonar() -> void:
	if sub != null:
		if not _has_pos:
			_last_sub_pos = sub.position
			_has_pos = true
		else:
			_moved_dist += sub.position.distance_to(_last_sub_pos)
			_last_sub_pos = sub.position
	if Input.is_action_pressed("boost") or _moved_dist >= 320.0:
		if _moved_dist >= 90.0:
			_boosted = true
	if int(Game.stats.get("sonar_pings", 0)) > 0:
		_sonar_done = true
	if _boosted and _sonar_done:
		_advance_step()


func _tick_step_combat() -> void:
	if not _krill_spawned_for_step and sub != null and krill != null and krill.has_method("spawn_near"):
		var existing := {}
		if krill.has_method("nearest"):
			existing = krill.call("nearest", sub.position, 650.0)
		if existing.is_empty():
			var aim: Vector2 = sub.get("aim_dir") if sub.get("aim_dir") is Vector2 else Vector2.RIGHT
			krill.call("spawn_near", sub.position + aim.normalized() * 320.0, 2)
		_krill_spawned_for_step = true

	if str(Game.get("equipped_weapon")) != _start_weapon or Input.is_key_pressed(KEY_V):
		_weapon_toggled = true
	if int(Game.stats.get("krill_killed", 0)) > _start_kills:
		_enemy_killed = true
	if _weapon_toggled and _enemy_killed:
		_advance_step()


func _tick_step_mining() -> void:
	var locks_now := int(Game.stats.get("locks_completed", 0))
	var ore_now := int(Game.stats.get("ore_mined", 0))
	if locks_now > _start_locks or ore_now > _start_ore or Game.cargo_ore > 0:
		_mined_done = true
	if _mined_done:
		_advance_step()


func _tick_step_dock() -> void:
	if (Game.docked and str(Game.get("dock_kind")) == "station") or Game.expedition_index > 1:
		_docked_done = true
		_advance_step()


func _tick_step_fitting() -> void:
	var fit_open := fitting_screen != null and fitting_screen.visible
	if fit_open:
		_fitting_opened = true
	elif _fitting_opened and not Game.docked:
		_fitting_closed_after = true
	if _fitting_opened and _fitting_closed_after:
		_finish_mission()


func _advance_step() -> void:
	step_idx += 1
	_type_t = 0.0
	_step_flash_t = STEP_FLASH_S
	_capture_baselines()
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", "lock_tick", 0.02, -3.0)


func _finish_mission() -> void:
	active = false
	completed = true
	Game.qbits += REWARD_QBITS
	Game.qbits_changed.emit(Game.qbits)
	if "tutorial_completed" in Game:
		Game.set("tutorial_completed", true)
	_done_msg = "CONTRACT 00 COMPLETE · +%d qb PAYOUT" % REWARD_QBITS
	_done_t = DONE_TOAST_S
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.call("play_sfx", "lock_perfect", 0.02, 0.0)
	mission_completed.emit(REWARD_QBITS)


func _step_content() -> Dictionary:
	match step_idx:
		0:
			return {
				"msg": "Handler Vesper at Primus. Check helms and sweep the reef so we don't dive blind.",
				"tasks": [
					{"done": _boosted, "label": "Move & Boost ([WASD] + [SHIFT])"},
					{"done": _sonar_done, "label": "Pulse Sonar ([SPACE] or [RMB])"},
				],
			}
		1:
			return {
				"msg": "Echoes wake Koch Krill. Cycle mounts between Dart & Pulse Laser and drop one.",
				"tasks": [
					{"done": _weapon_toggled, "label": "Switch weapon Dart/Laser ([V])"},
					{"done": _enemy_killed, "label": "Destroy 1 hostile ([LMB])"},
				],
			}
		2:
			return {
				"msg": "Good kill. Fly to a pulsing deposit (◆), hold [F], and balance inside the band.",
				"tasks": [
					{"done": _mined_done, "label": "Extract ore via Phase-Lock ([F])"},
				],
			}
		3:
			return {
				"msg": "Ore stowed. Follow the amber radar arrow back to Station Primus (P) and dock.",
				"tasks": [
					{"done": _docked_done, "label": "Return to Station Primus & Dock ([F])"},
				],
			}
		_:
			return {
				"msg": "Haul logged. Check Ship Fitting [TAB]; later, dive trenches [Q] and ascend [E].",
				"tasks": [
					{"done": _fitting_opened, "label": "Open & inspect Ship Fitting ([TAB])"},
					{"done": _fitting_closed_after, "label": "Close Fitting bay to clear Contract 00"},
				],
			}


func _draw() -> void:
	if Game.docked or bool(Game.get("descent_active")) or get_tree().paused:
		return
	if fitting_screen != null and fitting_screen.visible:
		return

	var vs := get_viewport_rect().size
	if _done_t >= 0.0:
		_draw_completion_toast(vs)
		return
	if not active or completed:
		return

	var rect := Rect2(20.0, vs.y - PANEL_H - 20.0, PANEL_W, PANEL_H)
	var border_col := Palette.AMBER if _step_flash_t > 0.0 else Color(Palette.TEAL, 0.72)
	draw_rect(rect, Color(Palette.NAVY, 0.90), true)
	draw_rect(rect, border_col, false, 1.5)

	# Header bar.
	var hdr_rect := Rect2(rect.position.x, rect.position.y, rect.size.x, 26.0)
	draw_rect(hdr_rect, Color(Palette.VIOLET_DEEP, 0.72), true)
	draw_line(
		Vector2(rect.position.x, rect.position.y + 26.0),
		Vector2(rect.end.x, rect.position.y + 26.0),
		Color(Palette.TEAL, 0.45), 1.0
	)
	draw_string(_font, Vector2(rect.position.x + PAD, rect.position.y + 18.0),
			"CONTRACT 00 · %s" % step_title(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.AMBER)
	draw_string(_font, Vector2(rect.end.x - 116.0, rect.position.y + 18.0),
			"[F1] SKIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.75))

	# Left column: ASCII Portrait Frame.
	var pbox := Rect2(rect.position.x + PAD, rect.position.y + 34.0, PORTRAIT_W, PANEL_H - 46.0)
	_draw_portrait(pbox)

	# Right column: Agent dialogue + live mission checklist.
	var tx := pbox.end.x + 16.0
	var tw := rect.end.x - tx - PAD
	var info := _step_content()
	var full_msg: String = info.msg
	var shown_chars := mini(full_msg.length(), int(_type_t * TYPE_CPS))
	var shown_msg := full_msg.substr(0, shown_chars)

	draw_string(_font, Vector2(tx, rect.position.y + 46.0),
			"AGENT VESPER // PRIMUS DISPATCH",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.FOAM)
	var msg_y := _draw_wrapped(Vector2(tx, rect.position.y + 68.0), shown_msg, tw, 18.0, 14, Color(Palette.TEAL, 0.95))

	var task_y := maxf(msg_y + 10.0, rect.position.y + 132.0)
	for task in info.tasks:
		var is_done: bool = bool(task.done)
		var mark := "[X] " if is_done else "[ ] "
		var col := Palette.AMBER if is_done else Palette.FOAM
		draw_string(_font, Vector2(tx, task_y), mark + str(task.label),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		task_y += 22.0

	draw_string(_font, Vector2(tx, rect.end.y - 12.0),
			"PAYOUT +%d qb  ·  DEPTH %.0fm  ·  T1 SHALLOWS" % [REWARD_QBITS, Depth.depth_m],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.78))


func _draw_portrait(box: Rect2) -> void:
	AsciiPortraitScript.draw_portrait(self, box, "vesper", _anim_t, _blink_t, _type_t < 1.6)


func _draw_wrapped(origin: Vector2, text_str: String, max_w: float, line_h: float, font_size: int, col: Color) -> float:
	var words := text_str.split(" ")
	var line := ""
	var y := origin.y
	for w in words:
		var cand := w if line == "" else (line + " " + w)
		if _font.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_w and line != "":
			draw_string(_font, Vector2(origin.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
			y += line_h
			line = w
		else:
			line = cand
	if line != "":
		draw_string(_font, Vector2(origin.x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		y += line_h
	return y


func _draw_completion_toast(vs: Vector2) -> void:
	var alpha := clampf(_done_t / 0.8, 0.0, 1.0)
	var r := Rect2(20.0, vs.y - 66.0, 440.0, 46.0)
	draw_rect(r, Color(Palette.NAVY, 0.90 * alpha), true)
	draw_rect(r, Color(Palette.AMBER, 0.85 * alpha), false, 1.5)
	draw_string(_font, Vector2(r.position.x + 14.0, r.position.y + 28.0),
			_done_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.AMBER, alpha))
