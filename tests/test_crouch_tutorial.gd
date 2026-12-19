extends "res://tests/unit_test_base.gd"
## The crouch tutorial (#183): shown once per session before the player goes to bed; only the
## crouch key continues it.

const ScreenScene: PackedScene = preload("res://scenes/ui/message_screen.tscn")

var _continued: int = 0


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _on_continued() -> void:
	_continued += 1


func _press(screen: MessageScreen, action: StringName) -> bool:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	return screen.handle_event(event)


func _is_ascii(text: String) -> bool:
	for i: int in text.length():
		if text.unicode_at(i) >= 128:
			return false
	return true


func test_step_is_added_last_and_has_a_message() -> void:
	check(ScreenFlow.Step.CROUCH_TUTORIAL > ScreenFlow.Step.MISSION3_INTRO, "added last")
	check_eq(ScreenFlow.STEP_MESSAGE_KEYS.get(ScreenFlow.Step.CROUCH_TUTORIAL), &"crouch_tutorial", "message key")
	check(ScreenTexts.has_message(&"crouch_tutorial"), "message exists")


func test_text_names_the_keys_and_is_plain_ascii() -> void:
	var key: StringName = &"crouch_tutorial"
	check_eq(ScreenTexts.get_continue_action(key), &"crouch", "crouch continues it")
	check_eq(ScreenTexts.get_continue_action(&"mission1_intro"), &"interact", "others use interact")
	var body: String = ScreenTexts.with_keys(ScreenTexts.get_body(key))
	var crouch_key: String = InputLabels.for_action(&"crouch")
	check(crouch_key != "?", "crouch has a key")
	check(body.contains("[%s]" % crouch_key), "body names the crouch key")
	check(not body.contains("{"), "no placeholder left")
	check(body.to_lower().contains("desk"), "body mentions taking cover under a desk")
	check(GameText.has_text(ScreenTexts.get_prompt_key(key)), "prompt text exists")
	for text: String in [ScreenTexts.get_title(key), body, ScreenTexts.get_label(key),
			ScreenTexts.get_goal(key), GameText.get_text(ScreenTexts.get_prompt_key(key))]:
		check(text != "" and _is_ascii(text), "plain ASCII: %s" % text)


func test_only_the_crouch_key_continues() -> void:
	var screen: MessageScreen = ScreenScene.instantiate()
	_add(screen)
	_continued = 0
	screen.continued.connect(_on_continued)
	var key: StringName = &"crouch_tutorial"
	screen.show_message(ScreenTexts.get_title(key), ScreenTexts.with_keys(ScreenTexts.get_body(key)),
			ScreenTexts.get_prompt_key(key), ScreenTexts.get_style(key), ScreenTexts.get_continue_action(key))
	check(screen.prompt_label.text.contains("[%s]" % InputLabels.for_action(&"crouch")), "prompt names the crouch key")
	check(not _press(screen, &"interact"), "[E] does not skip it")
	check(screen.visible and _continued == 0, "still open after [E]")
	check(_press(screen, &"crouch"), "crouch continues")
	check(not screen.visible and _continued == 1, "closed after crouching")
	# The next message goes back to the interact key.
	screen.show_message("Well done", "You appear to be uninjured.")
	check(not _press(screen, &"crouch"), "crouch does not close a normal message")
	check(_press(screen, &"interact"), "interact closes a normal message")
	_free(screen)


func test_shown_once_per_session() -> void:
	ScreenFlow.set_crouch_tutorial_done(false)
	check(ScreenFlow.crouch_tutorial_needed(), "needed on the first run")
	ScreenFlow.set_crouch_tutorial_done(true)
	check(not ScreenFlow.crouch_tutorial_needed(), "not needed after it was done (Play Again)")
	ScreenFlow.set_crouch_tutorial_done(false)
