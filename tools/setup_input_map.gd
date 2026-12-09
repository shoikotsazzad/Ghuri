extends SceneTree
## Writes the default Input Map into project.godot so it shows up (and can be
## remapped) in Project Settings > Input Map. Safe to re-run.
##   Godot --headless --path . -s res://tools/setup_input_map.gd


func _initialize() -> void:
	_set_action("pull", [
		_key(KEY_SPACE), _mouse(MOUSE_BUTTON_LEFT),
		_joy_button(JOY_BUTTON_A), _joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0),
	])
	_set_action("steer_left", [
		_key(KEY_A), _key(KEY_LEFT),
		_joy_axis(JOY_AXIS_LEFT_X, -1.0), _joy_button(JOY_BUTTON_DPAD_LEFT),
	])
	_set_action("steer_right", [
		_key(KEY_D), _key(KEY_RIGHT),
		_joy_axis(JOY_AXIS_LEFT_X, 1.0), _joy_button(JOY_BUTTON_DPAD_RIGHT),
	])
	_set_action("reel", [
		_key(KEY_S), _key(KEY_DOWN), _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0),
	])
	_set_action("helper_launch", [_key(KEY_H), _joy_button(JOY_BUTTON_Y)])
	_set_action("restart", [_key(KEY_R), _joy_button(JOY_BUTTON_BACK)])
	_set_action("menu", [_key(KEY_ESCAPE), _joy_button(JOY_BUTTON_START)])
	var err := ProjectSettings.save()
	print("Input map saved: ", error_string(err))
	quit(0 if err == OK else 1)


func _set_action(action: String, events: Array) -> void:
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": events})


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _joy_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _joy_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
