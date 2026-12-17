class_name InputLabels
extends RefCounted
## Builds on-screen key names from the InputMap so HUD hints follow any rebinding.


static func for_action(action: StringName) -> String:
	if action == &"" or not InputMap.has_action(action):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			if key_event.physical_keycode != KEY_NONE:
				return key_event.as_text_physical_keycode()
			return key_event.as_text_keycode()
	return "?"


static func for_actions(actions: Array) -> String:
	var parts: PackedStringArray = []
	for action: StringName in actions:
		if action != &"":
			parts.append(for_action(action))
	return " / ".join(parts)
