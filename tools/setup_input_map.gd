extends SceneTree
## Writes the default Input Map into project.godot so it shows up (and can be
## remapped) in Project Settings > Input Map. Safe to re-run.
##   Godot --headless --path . -s res://tools/setup_input_map.gd

## A gamepad event with this device answers every gamepad.
const ALL_PADS := -1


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
	# Restart and pause answer every gamepad, so either player can use them in a local match.
	_set_action("restart", [_key(KEY_R), _joy_button(JOY_BUTTON_BACK, ALL_PADS)])
	_set_action("menu", [_key(KEY_ESCAPE), _joy_button(JOY_BUTTON_START, ALL_PADS)])
	# The brass ratchet spool: lock or free the drum.
	_set_action("ratchet", [_key(KEY_E), _joy_button(JOY_BUTTON_X)])
	# Chasing a cut kite: hold to ride the bike on the road.
	_set_action("bike", [_key(KEY_SHIFT), _joy_button(JOY_BUTTON_B)])
	# Local two-player: each player has their own actions. Player 1 is on the left of the
	# keyboard and the first gamepad, player 2 on the right of the keyboard and the second
	# gamepad. Single player keeps the actions above (which also take the arrow keys).
	_set_action("p1_pull", [_key(KEY_SPACE), _joy_button(JOY_BUTTON_A, 0), _joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0, 0)])
	_set_action("p1_steer_left", [_key(KEY_A), _joy_axis(JOY_AXIS_LEFT_X, -1.0, 0), _joy_button(JOY_BUTTON_DPAD_LEFT, 0)])
	_set_action("p1_steer_right", [_key(KEY_D), _joy_axis(JOY_AXIS_LEFT_X, 1.0, 0), _joy_button(JOY_BUTTON_DPAD_RIGHT, 0)])
	_set_action("p1_reel", [_key(KEY_S), _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0, 0)])
	_set_action("p1_helper_launch", [_key(KEY_H), _joy_button(JOY_BUTTON_Y, 0)])
	_set_action("p1_ratchet", [_key(KEY_E), _joy_button(JOY_BUTTON_X, 0)])
	_set_action("p1_bike", [_key(KEY_SHIFT, KEY_LOCATION_LEFT), _joy_button(JOY_BUTTON_B, 0)])
	_set_action("p2_pull", [_key(KEY_ENTER), _key(KEY_KP_ENTER), _joy_button(JOY_BUTTON_A, 1),
		_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0, 1)])
	# Player 2 also has keypad keys, for keyboards that drop chords on the arrows.
	_set_action("p2_steer_left", [_key(KEY_LEFT), _key(KEY_KP_4), _joy_axis(JOY_AXIS_LEFT_X, -1.0, 1), _joy_button(JOY_BUTTON_DPAD_LEFT, 1)])
	_set_action("p2_steer_right", [_key(KEY_RIGHT), _key(KEY_KP_6), _joy_axis(JOY_AXIS_LEFT_X, 1.0, 1), _joy_button(JOY_BUTTON_DPAD_RIGHT, 1)])
	_set_action("p2_reel", [_key(KEY_DOWN), _key(KEY_KP_2), _joy_axis(JOY_AXIS_TRIGGER_LEFT, 1.0, 1)])
	_set_action("p2_helper_launch", [_key(KEY_SHIFT, KEY_LOCATION_RIGHT), _joy_button(JOY_BUTTON_Y, 1)])
	# Mac keyboards have no right Ctrl: right Alt (Option) works too.
	_set_action("p2_ratchet", [_key(KEY_CTRL, KEY_LOCATION_RIGHT), _key(KEY_ALT, KEY_LOCATION_RIGHT),
		_key(KEY_KP_0), _joy_button(JOY_BUTTON_X, 1)])
	# Right Shift is player 2's helper, so their bike is the slash key beside it.
	_set_action("p2_bike", [_key(KEY_SLASH), _key(KEY_KP_PERIOD), _joy_button(JOY_BUTTON_B, 1)])
	var err := ProjectSettings.save()
	print("Input map saved: ", error_string(err))
	quit(0 if err == OK else 1)


func _set_action(action: String, events: Array) -> void:
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": events})


func _key(code: Key, location := KEY_LOCATION_UNSPECIFIED) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.location = location
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


## A gamepad button; `pad` picks one gamepad (0 = the first, ALL_PADS = any), the default is
## the first.
func _joy_button(button: JoyButton, pad := 0) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = pad
	return e


func _joy_axis(axis: JoyAxis, value: float, pad := 0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = pad
	return e
