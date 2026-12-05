extends Control
## Terminal Main Menu with 3 persistent Save/Load Slots (GDD §21.3):
##   - Slot 1..3 showing Tier, Sublevel, Hull, Banked Qbits, Agent progress
##   - New Expedition (with deterministic seed selector), Continue/Load, Delete
##   - Automatically bypassed in headless test runs unless opened explicitly.

signal slot_started(slot_idx: int, is_new: bool)

const WorldLawsScript := preload("res://scripts/world/world_laws.gd")

const SEEDS := [1337.0, 2718.0, 3141.0, 4669.0, 1618.0]
const MAX_SLOTS := 3

var active := false
var selected_slot := 1
var seed_idx := 0
var confirm_delete := false

var _font: Font
var _slot_rects: Array[Rect2] = []
var _del_rects: Array[Rect2] = []
var _play_rect := Rect2()
var _seed_rect := Rect2()
var _flash := ""
var _paused_by_me := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = Palette.mono_font
	visible = false

	# Skip interactive menu in headless test runs so SceneTree tests run cleanly.
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--skip-menu" in args:
		return
	open_menu()


func open_menu() -> void:
	active = true
	visible = true
	confirm_delete = false
	_flash = ""
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	# Pre-select the first populated slot, else Slot 1.
	selected_slot = 1
	for s in range(1, MAX_SLOTS + 1):
		var info: Dictionary = Game.slot_summary(s)
		if bool(info.get("exists", false)):
			selected_slot = s
			break
	queue_redraw()


func close_menu() -> void:
	active = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if _paused_by_me:
		get_tree().paused = false
		_paused_by_me = false
	queue_redraw()


func start_new_slot(slot_idx: int, custom_seed: float = -1.0) -> void:
	var s := clampi(slot_idx, 1, MAX_SLOTS)
	var chosen_seed: float = custom_seed if custom_seed > 0.0 else float(SEEDS[seed_idx])
	Game.reset_new_game(s, chosen_seed)
	Depth.set_sublevel(1, 1, false)
	close_menu()
	slot_started.emit(s, true)


func load_existing_slot(slot_idx: int) -> bool:
	var s := clampi(slot_idx, 1, MAX_SLOTS)
	if not Game.load_slot(s):
		return false
	Depth.set_sublevel(Game.current_tier, Game.current_sublevel, false)
	close_menu()
	slot_started.emit(s, false)
	return true


func delete_existing_slot(slot_idx: int) -> bool:
	var ok := Game.delete_slot(slot_idx)
	confirm_delete = false
	_flash = "Slot %d erased." % slot_idx if ok else "Slot %d already empty." % slot_idx
	queue_redraw()
	return ok


func _activate_selected() -> void:
	var info: Dictionary = Game.slot_summary(selected_slot)
	if bool(info.get("exists", false)):
		load_existing_slot(selected_slot)
	else:
		start_new_slot(selected_slot)


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		for i in _del_rects.size():
			if _del_rects[i].has_point(mb.position):
				selected_slot = i + 1
				var info: Dictionary = Game.slot_summary(selected_slot)
				if bool(info.get("exists", false)):
					if confirm_delete:
						delete_existing_slot(selected_slot)
					else:
						confirm_delete = true
						_flash = "Click [DEL] or press [BACKSPACE] again to erase Slot %d." % selected_slot
						queue_redraw()
				accept_event()
				return
		for i in _slot_rects.size():
			if _slot_rects[i].has_point(mb.position):
				if selected_slot == i + 1:
					_activate_selected()
				else:
					selected_slot = i + 1
					confirm_delete = false
					_flash = ""
					queue_redraw()
				accept_event()
				return
		if _play_rect.has_point(mb.position):
			_activate_selected()
			accept_event()
			return
		if _seed_rect.has_point(mb.position):
			seed_idx = (seed_idx + 1) % SEEDS.size()
			queue_redraw()
			accept_event()
			return


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_UP or kc == KEY_W:
			selected_slot = wrapi(selected_slot - 2, 0, MAX_SLOTS) + 1
			confirm_delete = false
			_flash = ""
			queue_redraw()
		elif kc == KEY_DOWN or kc == KEY_S:
			selected_slot = wrapi(selected_slot, 0, MAX_SLOTS) + 1
			confirm_delete = false
			_flash = ""
			queue_redraw()
		elif kc == KEY_1:
			selected_slot = 1
			confirm_delete = false
			queue_redraw()
		elif kc == KEY_2:
			selected_slot = 2
			confirm_delete = false
			queue_redraw()
		elif kc == KEY_3:
			selected_slot = 3
			confirm_delete = false
			queue_redraw()
		elif kc == KEY_TAB or kc == KEY_RIGHT or kc == KEY_D:
			seed_idx = (seed_idx + 1) % SEEDS.size()
			queue_redraw()
		elif kc == KEY_LEFT or kc == KEY_A:
			seed_idx = wrapi(seed_idx - 1, 0, SEEDS.size())
			queue_redraw()
		elif kc == KEY_N:
			start_new_slot(selected_slot)
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			_activate_selected()
		elif kc == KEY_BACKSPACE or kc == KEY_DELETE:
			var info: Dictionary = Game.slot_summary(selected_slot)
			if bool(info.get("exists", false)):
				if confirm_delete:
					delete_existing_slot(selected_slot)
				else:
					confirm_delete = true
					_flash = "Press [BACKSPACE] again to confirm erasing Slot %d." % selected_slot
					queue_redraw()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not active:
		return
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(Palette.NAVY_DEEP, 0.88), true)

	var panel_w := minf(760.0, vs.x - 80.0)
	var panel_h := 560.0
	var ox := (vs.x - panel_w) * 0.5
	var oy := (vs.y - panel_h) * 0.5
	var frame := Rect2(ox, oy, panel_w, panel_h)
	draw_rect(frame, Color(Palette.NAVY, 0.94), true)
	draw_rect(frame, Color(Palette.TEAL, 0.72), false, 2.0)

	# Title banner inside Main Menu.
	draw_string(_font, Vector2(ox + 28.0, oy + 46.0),
			"FRACTAL DIVER  //  ABYSSAL EXPEDITION TERMINAL",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Palette.FOAM)
	draw_string(_font, Vector2(ox + 28.0, oy + 72.0),
			"Select a pilot slot to dive, or start a fresh Abyssal seed.",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.TEAL, 0.85))

	_slot_rects.clear()
	_del_rects.clear()
	var y := oy + 98.0
	var card_h := 100.0
	for s in range(1, MAX_SLOTS + 1):
		var r := Rect2(ox + 28.0, y, panel_w - 56.0, card_h)
		_slot_rects.append(r)
		var sel := (s == selected_slot)
		var info: Dictionary = Game.slot_summary(s)
		var exists := bool(info.get("exists", false))

		draw_rect(r, Color(Palette.VIOLET_DEEP, 0.42 if sel else 0.16), true)
		draw_rect(r, Palette.AMBER if sel else Color(Palette.TEAL, 0.40), false, 2.0 if sel else 1.0)

		var tag := "SLOT %d  ·  %s" % [s, "ACTIVE PILOT" if exists else "EMPTY BERTH"]
		draw_string(_font, Vector2(r.position.x + 16.0, r.position.y + 26.0),
				tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Palette.AMBER if sel else Palette.FOAM)

		var del_rect := Rect2(r.end.x - 94.0, r.position.y + 10.0, 80.0, 26.0)
		_del_rects.append(del_rect)

		if exists:
			var t_str := WorldLawsScript.roman(int(info.get("tier", 1)))
			var sub_str := WorldLawsScript.sublevel_name(int(info.get("tier", 1)), int(info.get("sublevel", 1))).to_upper()
			var hull_str := str(info.get("hull_id", "diver_mk1")).to_upper()
			var qb := int(info.get("qbits", 0))
			var exp := int(info.get("expedition", 1))
			var chains := int(info.get("chains_done", 0))
			draw_string(_font, Vector2(r.position.x + 16.0, r.position.y + 52.0),
					"TIER %s %s  ·  %s  ·  BANK %d qb  ·  EXP %02d  ·  CHAINS %d" % [
						t_str, sub_str, hull_str, qb, exp, chains
					], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)
			draw_string(_font, Vector2(r.position.x + 16.0, r.position.y + 76.0),
					"SEED %.0f  ·  LAST DOCK %s" % [
						float(info.get("world_seed", 1337.0)), str(info.get("timestamp", ""))
					], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.FOAM, 0.65))
			draw_rect(del_rect, Color(Palette.NAVY_DEEP, 0.85), true)
			draw_rect(del_rect, Color(Palette.AMBER if (sel and confirm_delete) else Palette.VIOLET, 0.7), false, 1.0)
			draw_string(_font, Vector2(del_rect.position.x + 14.0, del_rect.position.y + 18.0),
					"[DEL]", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.AMBER if (sel and confirm_delete) else Palette.FOAM)
		else:
			draw_string(_font, Vector2(r.position.x + 16.0, r.position.y + 54.0),
					"Press [ENTER] or click to launch new expedition on seed %.0f" % SEEDS[seed_idx],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(Palette.TEAL, 0.85))
			draw_string(_font, Vector2(r.position.x + 16.0, r.position.y + 76.0),
					"Begins at Benthic Station Primus · Tier I Mid · Agent Vesper Contract 00",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.FOAM, 0.55))

		y += card_h + 14.0

	# Bottom action bar.
	var sel_exists := bool(Game.slot_summary(selected_slot).get("exists", false))
	_play_rect = Rect2(ox + 28.0, frame.end.y - 92.0, 260.0, 42.0)
	draw_rect(_play_rect, Color(Palette.TEAL, 0.18), true)
	draw_rect(_play_rect, Palette.AMBER, false, 1.5)
	draw_string(_font, Vector2(_play_rect.position.x + 18.0, _play_rect.position.y + 27.0),
			"[ENTER] CONTINUE SLOT %d" % selected_slot if sel_exists else "[ENTER] NEW DIVE · SLOT %d" % selected_slot,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.FOAM)

	_seed_rect = Rect2(ox + 308.0, frame.end.y - 92.0, 220.0, 42.0)
	draw_rect(_seed_rect, Color(Palette.NAVY_DEEP, 0.85), true)
	draw_rect(_seed_rect, Color(Palette.TEAL, 0.6), false, 1.0)
	draw_string(_font, Vector2(_seed_rect.position.x + 14.0, _seed_rect.position.y + 27.0),
			"[A/D] SEED: %.0f" % SEEDS[seed_idx],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Palette.TEAL)

	if _flash != "":
		draw_string(_font, Vector2(ox + 28.0, frame.end.y - 104.0), _flash,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Palette.AMBER)

	draw_string(_font, Vector2(ox + 28.0, frame.end.y - 24.0),
			"[1/2/3 or W/S] Select   [ENTER] Launch   [N] Fresh Start on Slot   [DEL/BKSP] Erase   [A/D] Seed",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Palette.TEAL, 0.72))
