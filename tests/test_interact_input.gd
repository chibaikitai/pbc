extends "res://tests/unit_test_base.gd"
## #190: a left mouse click (also a touchpad tap) works as [E] (the "interact" action).


func _click(button: MouseButton, pressed: bool = true) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event


func _key_e(pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = pressed
	event.echo = echo
	return event


func test_left_click_is_bound_to_interact() -> void:
	var has_click: bool = false
	for event: InputEvent in InputMap.action_get_events(&"interact"):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			has_click = true
	check(has_click, "interact has a left mouse button event")
	check(_click(MOUSE_BUTTON_LEFT).is_action_pressed(&"interact"), "left click presses interact")
	check(_key_e().is_action_pressed(&"interact"), "E still presses interact")


func test_other_buttons_are_not_interact() -> void:
	check(not InteractInput.is_press(_click(MOUSE_BUTTON_RIGHT)), "right click")
	check(not InteractInput.is_press(_click(MOUSE_BUTTON_WHEEL_UP)), "wheel")
	check(not InteractInput.is_press(_click(MOUSE_BUTTON_LEFT, false)), "release")


func test_screens_take_any_press() -> void:
	check(InteractInput.is_press(_click(MOUSE_BUTTON_LEFT)), "click")
	check(InteractInput.is_press(_key_e()), "key")
	check(not InteractInput.is_press(_key_e(true, true)), "key repeat")


func test_world_click_needs_captured_mouse() -> void:
	check(InteractInput.is_world_press(_click(MOUSE_BUTTON_LEFT), true), "click with pointer locked")
	check(not InteractInput.is_world_press(_click(MOUSE_BUTTON_LEFT), false), "click that locks the pointer")
	check(InteractInput.is_world_press(_key_e(), false), "E works with a free mouse")
	check(InteractInput.is_world_press(_key_e(), true), "E works with pointer locked")
	check(not InteractInput.is_world_press(_key_e(true, true), true), "key repeat")
	check(not InteractInput.is_world_press(_click(MOUSE_BUTTON_RIGHT), true), "right click")


func test_prompt_names_key_and_click() -> void:
	check_eq(InputLabels.for_action(&"interact"), "E", "key label stays E")
	check_eq(InteractInput.screen_prompt("screen.continue_prompt"), "[E] Continue   (or click)", "continue")
	check_eq(InteractInput.screen_prompt("screen.start_prompt"), "[E] Start   (or click)", "start")
