extends Node
## Autoload "Controls".
## Registers all input actions in code so the project works identically on
## keyboard, mouse, touch (emulated as mouse) and gamepad without relying on
## hand-edited [input] sections in project.godot.

const ACTIONS := {
	"move_left": ["key:A", "key:LEFT", "axis:0:-1"],
	"move_right": ["key:D", "key:RIGHT", "axis:0:1"],
	"move_up": ["key:W", "key:UP", "axis:1:-1"],
	"move_down": ["key:S", "key:DOWN", "axis:1:1"],
	"fire": ["key:SPACE", "mouse:LEFT", "joy:A"],
	"pause": ["key:ESCAPE", "key:P", "joy:START"],
	"confirm": ["key:ENTER", "key:KP_ENTER", "key:SPACE", "mouse:LEFT", "joy:A"],
	"restart": ["key:R", "joy:B"],
	"toggle_fullscreen": ["key:F11"],
	"mute": ["key:M"],
}


func _enter_tree() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		for spec in ACTIONS[action]:
			var ev := _make_event(spec)
			if ev != null:
				InputMap.action_add_event(action, ev)


func _make_event(spec: String) -> InputEvent:
	var parts := spec.split(":")
	match parts[0]:
		"key":
			var ev := InputEventKey.new()
			ev.physical_keycode = OS.find_keycode_from_string(parts[1])
			return ev
		"mouse":
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT if parts[1] == "LEFT" else MOUSE_BUTTON_RIGHT
			return ev
		"joy":
			var ev := InputEventJoypadButton.new()
			ev.button_index = JOY_BUTTON_A if parts[1] == "A" else (JOY_BUTTON_B if parts[1] == "B" else JOY_BUTTON_START)
			return ev
		"axis":
			var ev := InputEventJoypadMotion.new()
			ev.axis = int(parts[1])
			ev.axis_value = float(parts[2])
			return ev
	return null
