extends Node
## Registers the game's input actions (keyboard + gamepad) so every scene can use them by name.

const BINDINGS := {
	"move_right": [KEY_D, KEY_RIGHT],  # throttle on the ground, nose-down in the air
	"move_left": [KEY_A, KEY_LEFT],  # brake/reverse on the ground, nose-up in the air
	"rocket": [KEY_SHIFT, KEY_W, KEY_UP],  # either Shift; W/Up spare Windows players Sticky Keys
	"brake": [KEY_SPACE],  # hard brake, never reverses; holds the bus still on hills
	"reset": [KEY_R],
	"horn": [KEY_H],
	"pause": [KEY_ESCAPE, KEY_P],
	"zoom_in": [KEY_EQUAL, KEY_KP_ADD],
	"zoom_out": [KEY_MINUS, KEY_KP_SUBTRACT],
}

const JOY_BUTTONS := {
	"ui_accept": [JOY_BUTTON_A],
	"ui_cancel": [JOY_BUTTON_B],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"rocket": [JOY_BUTTON_A, JOY_BUTTON_RIGHT_SHOULDER],
	"brake": [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER],
	"reset": [JOY_BUTTON_Y],
	"horn": [JOY_BUTTON_X],
	"pause": [JOY_BUTTON_START],
}

const JOY_AXES := {
	"move_right": [[JOY_AXIS_LEFT_X, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"move_left": [[JOY_AXIS_LEFT_X, -1.0]],
	"brake": [[JOY_AXIS_TRIGGER_LEFT, 1.0]],
}


func _enter_tree() -> void:
	for action in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key in BINDINGS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			if not InputMap.action_has_event(action, ev):
				InputMap.action_add_event(action, ev)
	# Include built-in menu actions, which have their own keyboard bindings.
	for action in JOY_BUTTONS:
		for btn in JOY_BUTTONS[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = btn
			if not InputMap.action_has_event(action, jb):
				InputMap.action_add_event(action, jb)
	for action in JOY_AXES:
		for pair in JOY_AXES[action]:
			var ja := InputEventJoypadMotion.new()
			ja.axis = pair[0]
			ja.axis_value = pair[1]
			if not InputMap.action_has_event(action, ja):
				InputMap.action_add_event(action, ja)
