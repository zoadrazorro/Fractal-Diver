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
	_action("buy_1", 0.5, [_key(KEY_1), _button(JOY_BUTTON_DPAD_LEFT)])
	_action("buy_2", 0.5, [_key(KEY_2), _button(JOY_BUTTON_DPAD_RIGHT)])
	_action("undock", 0.5, [_key(KEY_ENTER), _key(KEY_KP_ENTER), _button(JOY_BUTTON_A)])
	_action("inventory", 0.5, [_key(KEY_I)])
	_action("debug_hurt", 0.5, [_key(KEY_H)])
	_action("debug_repair", 0.5, [_key(KEY_R)])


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
