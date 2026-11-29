## Klavye kısayolları (yalnızca kolaylık; oyun fare/dokunmatikle oynanır).
class_name InputSetup
extends RefCounted

const KEYS := {
	&"toggle_build": [KEY_B],
	&"rotate_piece": [KEY_R],
	&"cycle_piece": [KEY_T],
	&"cancel": [KEY_ESCAPE],
	&"pause": [KEY_SPACE],
	&"speed_1": [KEY_1],
	&"speed_2": [KEY_2],
	&"speed_4": [KEY_3],
	&"confirm": [KEY_ENTER, KEY_KP_ENTER],
}


static func ensure() -> void:
	for action: StringName in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k: Key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
