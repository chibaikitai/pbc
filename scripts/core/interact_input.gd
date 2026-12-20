class_name InteractInput
extends RefCounted
## Rules for the "interact" action ([E] or a left click / touchpad tap, see project.godot).
## Screens (message, dialogue, results) take any interact press. In the 3D world a click only
## interacts while the mouse is captured: the click that re-locks the pointer (browser Pointer
## Lock, after Esc) or a click inside the bag UI must not also open a door or drop an item.


## True when the event is a fresh interact press (no key repeat), from the key or the mouse.
static func is_press(event: InputEvent) -> bool:
	return event.is_action_pressed(&"interact") and not event.is_echo()


## True when the event should interact with the 3D world. mouse_captured: whether the
## pointer is locked to the view (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED).
static func is_world_press(event: InputEvent, mouse_captured: bool) -> bool:
	if not is_press(event):
		return false
	return mouse_captured or not event is InputEventMouseButton


## Prompt line for a screen: the usual "[E] Continue" plus "(or click)".
static func screen_prompt(prompt_key: String) -> String:
	return GameText.format(prompt_key, [InputLabels.for_action(&"interact")]) \
			+ GameText.get_text("screen.click_suffix")
