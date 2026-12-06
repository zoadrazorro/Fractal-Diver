extends Node
## Builds the input map in code so project.godot stays readable.


func _init() -> void:
	_action("move_left", 0.2, [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", 0.2, [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("move_up", 0.2, [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_down", 0.2, [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("aim_left", 0.25, [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("aim_right", 0.25, [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("aim_up", 0.25, [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("aim_down", 0.25, [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_action("boost", 0.5, [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("sonar", 0.5, [_key(KEY_SPACE), _mouse(MOUSE_BUTTON_RIGHT), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("dive", 0.2, [_key(KEY_Q), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("ascend", 0.2, [_key(KEY_E), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_action("fire", 0.5, [_mouse(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("interact", 0.5, [_key(KEY_F), _button(JOY_BUTTON_X)])
	# In flight. Every modal screen pauses the tree or sets Game.docked, so the
	# gameplay actions below never fire underneath a menu that reuses a button.
	_action("toggle_weapon", 0.5, [_key(KEY_V), _button(JOY_BUTTON_Y)])
	_action("fitting", 0.5, [_key(KEY_TAB), _button(JOY_BUTTON_BACK)])
	_action("inventory", 0.5, [_key(KEY_I), _button(JOY_BUTTON_START)])
	_action("use_charge_cell", 0.5, [_key(KEY_C), _button(JOY_BUTTON_RIGHT_STICK)])
	_action("warp_home", 0.5, [_key(KEY_T), _button(JOY_BUTTON_LEFT_STICK)])
	_action("skip_tutorial", 0.5, [_key(KEY_F1)])
	_action("identify", 0.5, [_key(KEY_U), _button(JOY_BUTTON_Y)])
	_action("plant_beacon", 0.5, [_key(KEY_B)])
	_action("codex", 0.5, [_key(KEY_K)])
	_action("atlas", 0.5, [_key(KEY_M)])
	# Held with choice_1..5 in flight: Overdrive that module slot instead of using it.
	_action("overdrive_modifier", 0.5, [_key(KEY_CTRL)])

	# Fitting screen views (the screen pauses the tree while open).
	# S is also menu_down; the fitting screen checks fitting_view_skills first.
	_action("fitting_view_fitting", 0.5, [_key(KEY_C)])
	_action("fitting_view_pilot", 0.5, [_key(KEY_P)])
	_action("fitting_view_skills", 0.5, [_key(KEY_S)])
	_action("pilot_respec", 0.5, [_key(KEY_R)])
	# Inventory: toggle the stored-artifact list. A is also menu_left, which the
	# inventory does not use.
	_action("inventory_artifacts", 0.5, [_key(KEY_A)])
	# Abyss Atlas (pauses the tree, so the shoulder buttons can't boost or ping).
	_action("atlas_zoom_cycle", 0.5, [_key(KEY_Z)])
	_action("atlas_zoom_in", 0.5, [_key(KEY_EQUAL), _key(KEY_KP_ADD), _key(KEY_BRACKETRIGHT), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("atlas_zoom_out", 0.5, [_key(KEY_MINUS), _key(KEY_KP_SUBTRACT), _key(KEY_BRACKETLEFT), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("atlas_reset_view", 0.5, [_key(KEY_R), _button(JOY_BUTTON_Y)])

	# Menus and overlays (main menu, dock, fitting, inventory, comms).
	_action("menu_up", 0.5, [_key(KEY_UP), _key(KEY_W), _button(JOY_BUTTON_DPAD_UP)])
	_action("menu_down", 0.5, [_key(KEY_DOWN), _key(KEY_S), _button(JOY_BUTTON_DPAD_DOWN)])
	_action("menu_left", 0.5, [_key(KEY_LEFT), _key(KEY_A), _button(JOY_BUTTON_DPAD_LEFT)])
	_action("menu_right", 0.5, [_key(KEY_RIGHT), _key(KEY_D), _button(JOY_BUTTON_DPAD_RIGHT)])
	_action("menu_confirm", 0.5, [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_action("menu_back", 0.5, [_key(KEY_ESCAPE), _button(JOY_BUTTON_B)])
	_action("menu_new", 0.5, [_key(KEY_N), _button(JOY_BUTTON_Y)])
	_action("menu_delete", 0.5, [_key(KEY_BACKSPACE), _key(KEY_DELETE), _button(JOY_BUTTON_X)])   # press twice to confirm
	for i in CHOICE_COUNT:
		_action(StringName("choice_%d" % (i + 1)), 0.5, [_key((KEY_1 + i) as Key)])

	# Dock screen.
	_action("buy_1", 0.5, [_key(KEY_1), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("buy_2", 0.5, [_key(KEY_2), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("undock", 0.5, [_key(KEY_ENTER), _key(KEY_KP_ENTER), _button(JOY_BUTTON_A)])
	_action("dock_accept", 0.5, [_key(KEY_SPACE), _button(JOY_BUTTON_Y)])
	_action("dock_turn_in", 0.5, [_key(KEY_T), _button(JOY_BUTTON_B)])
	_action("dock_save", 0.5, [_key(KEY_S)])
	_action("dock_cycle_hull", 0.5, [_key(KEY_H)])
	_action("dock_main_menu", 0.5, [_key(KEY_M)])

	_action("debug_hurt", 0.5, [_key(KEY_H)])
	_action("debug_repair", 0.5, [_key(KEY_R)])


const CHOICE_COUNT := 9


## Index (0-based) of the `choice_N` action this event presses, or -1.
## Numbered list picks (market rows, stored modules, comms options) go through this.
func choice_index(event: InputEvent) -> int:
	for i in CHOICE_COUNT:
		if event.is_action_pressed(StringName("choice_%d" % (i + 1))):
			return i
	return -1


func _action(action_name: StringName, deadzone: float, events: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	for ev in events:
		InputMap.action_add_event(action_name, ev)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
