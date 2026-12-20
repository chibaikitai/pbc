extends "res://tests/unit_test_base.gd"
## The full-screen message card (missions and Screen 10): label, title, key point rows, goal box.

const ScreenScene: PackedScene = preload("res://scenes/ui/message_screen.tscn")


## Adds a node to the tree. The runner works in SceneTree._initialize(), before the root
## enters the tree, so _ready() may not have run yet: run it by hand in that case.
func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func test_body_lines_become_key_point_rows() -> void:
	var screen: MessageScreen = ScreenScene.instantiate()
	_add(screen)
	var key: StringName = &"mission2_intro"
	screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_marked_body(key),
			ScreenTexts.get_prompt_key(key), ScreenTexts.get_style(key))
	check_eq(screen.point_count(), 4, "one row per body line")
	check_eq(screen.point_label(0).get_plain_text(), "A fire has started near your building.", "row text without tags")
	check_eq(screen.point_label(0).get_keywords(), ["fire"] as Array[String], "key word in the row")
	check(not screen.point_label(0).get_parsed_text().contains("[kw]"), "tags are not shown")
	check(screen.label_chip.visible and screen.label_chip.text == "MISSION 2", "label shown")
	check(screen.goal_panel.visible, "goal box shown")
	check_eq(screen.goal_label.get_plain_text(), "Get out of the building.", "goal text")
	check_eq(screen.goal_label.get_parsed_text(), "Get out of the building.", "goal shows no tags")
	check_eq(screen.prompt_label.text.begins_with("[") and screen.prompt_label.text.contains("] Start") and screen.prompt_label.text.ends_with("(or click)"), true, "Start prompt")
	# Showing another message replaces the rows (queue_free is deferred: count after removal).
	screen.show_message("Well done", "You appear to be uninjured.")
	check_eq(screen.point_count(), 1, "rows replaced, not added")
	check(not screen.label_chip.visible, "no label for a plain message")
	check(not screen.goal_panel.visible, "no goal box for a plain message")
	screen.free()


func test_game_over_style_still_works() -> void:
	var screen: MessageScreen = ScreenScene.instantiate()
	_add(screen)
	var key: StringName = &"elevator_trap"
	screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_body(key),
			ScreenTexts.get_prompt_key(key), ScreenTexts.get_style(key))
	check(screen.heading_label.visible, "heading shown")
	check_eq(screen.heading_label.text, "TRAPPED IN ELEVATOR!", "heading text")
	check_eq(screen.title_label.get_theme_font_size("font_size"), 120, "big title")
	check(not screen.label_chip.visible and not screen.goal_panel.visible, "no label or goal on Game Over")
	screen.free()


func test_missions_have_a_label_and_a_goal() -> void:
	for key: StringName in [&"mission1_intro", &"mission1_2_intro", &"mission2_intro"]:
		check(ScreenTexts.get_label(key).begins_with("MISSION"), "%s label" % key)
		check(ScreenTexts.get_goal(key) != "", "%s goal" % key)
	check_eq(ScreenTexts.get_label(&"quake_avoided"), "", "no label on the safety check")
	check(GameText.has_text("screen.goal_heading"), "goal heading text")
