extends "res://tests/unit_test_base.gd"
## The old lady's opening scene: her lines, the dialogue box stepping, her walk and the step.


func test_lines_exist_and_are_plain_text() -> void:
	var keys: Array[String] = [ScreenFlow.GRANDMA_NAME_KEY]
	keys.append_array(ScreenFlow.GRANDMA_LINE_KEYS)
	for key: String in keys:
		check(GameText.has_text(key), "%s exists" % key)
		for i: int in GameText.get_text(key).length():
			check(GameText.get_text(key).unicode_at(i) < 128, "%s is plain ASCII" % key)
	check_eq(GameText.get_text("screen.grandma.name"), "Old Lady", "name tag")
	check_eq(ScreenFlow.GRANDMA_LINE_KEYS.size(), 3, "three lines")


func test_step_comes_after_the_others() -> void:
	check(ScreenFlow.Step.GRANDMA_INTRO > ScreenFlow.Step.FRIEND_MESSAGE, "added last")
	check_eq(ScreenFlow.first_step(ScreenFlow.Step.TITLE), ScreenFlow.Step.TITLE, "title first on a fresh start")


## Adds a node to the tree. The runner works before the root is ready, so _ready() may not
## have run yet: run it by hand in that case (children first).
func _add(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	if not node.is_inside_tree() or not node.is_node_ready():
		for child: Node in node.find_children("*", "", true, false):
			if not child.is_node_ready():
				child.notification(Node.NOTIFICATION_READY)
		node.notification(Node.NOTIFICATION_READY)


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _make_box() -> DialogueBox:
	var box: DialogueBox = preload("res://scenes/ui/dialogue_box.tscn").instantiate() as DialogueBox
	_add(box)
	return box


func test_dialogue_box_steps_through_lines() -> void:
	var box: DialogueBox = _make_box()
	var done: Array[bool] = [false]
	box.finished.connect(func() -> void: done[0] = true)
	check(not box.is_open(), "closed at first")
	box.show_lines(ScreenFlow.GRANDMA_NAME_KEY, ScreenFlow.GRANDMA_LINE_KEYS)
	check(box.is_open(), "open")
	check_eq(box.current_index(), 0, "first line")
	check_eq(box.name_label.text, "Old Lady", "name tag text")
	check_eq(box.line_label.get_plain_text(), GameText.get_text("screen.grandma.line_1"), "first text")
	box.advance()
	check_eq(box.current_index(), 1, "second line")
	box.advance()
	check_eq(box.current_index(), 2, "third line")
	check(not done[0], "not finished before the end")
	box.advance()
	check(not box.is_open(), "closed after the last line")
	check(done[0], "finished reported")
	_free(box)


func test_dialogue_box_ignores_empty_lines() -> void:
	var box: DialogueBox = _make_box()
	var none: Array[String] = []
	box.show_lines(ScreenFlow.GRANDMA_NAME_KEY, none)
	check(not box.is_open(), "stays closed")
	_free(box)


func test_old_lady_walks_up_then_away() -> void:
	var lady: OldLady = preload("res://scenes/props/old_lady.tscn").instantiate() as OldLady
	_add(lady)
	var log: Array[String] = []
	lady.arrived.connect(func() -> void: log.append("arrived"))
	lady.left.connect(func() -> void: log.append("left"))
	lady.position = Vector3(7.0, 0.0, 0.0)
	lady.approach(Vector3(0.0, 0.0, 2.0), Vector3.ZERO)
	for i: int in 600:
		lady.step(0.05)
	check_eq(log, ["arrived"] as Array[String], "arrived once")
	check_eq(lady.state, OldLady.State.WAITING, "waiting")
	check(lady.position.distance_to(Vector3(0.0, 0.0, 2.0)) < 0.02, "at the spot")
	# She faces the player (at the origin, so along -Z from z = 2).
	check(absf(wrapf(lady.rotation.y - PI, -PI, PI)) < 0.05, "faces the player")
	lady.leave(Vector3(7.0, 0.0, 2.0))
	for i: int in 600:
		lady.step(0.05)
	check_eq(log, ["arrived", "left"] as Array[String], "left after arriving")
	check(not lady.visible, "hidden once gone")
	_free(lady)


func test_step_toward_and_yaw() -> void:
	check_eq(OldLady.step_toward(Vector3(0, 1, 0), Vector3(3, 5, 0), 1.0), Vector3(1, 1, 0), "moves on the ground")
	check_eq(OldLady.step_toward(Vector3(0, 1, 0), Vector3(0.5, 5, 0), 1.0), Vector3(0.5, 1, 0), "never overshoots")
	check(absf(OldLady.yaw_to(Vector3.ZERO, Vector3(0, 0, 1))) < 0.001, "+Z is yaw 0")
	check(absf(OldLady.yaw_to(Vector3.ZERO, Vector3(1, 0, 0)) - PI / 2.0) < 0.001, "+X is a quarter turn")


func test_old_lady_leaves_faster_than_she_arrives() -> void:
	check(OldLady.LEAVE_SPEED > OldLady.WALK_SPEED, "walks away briskly")
	var lady: OldLady = preload("res://scenes/props/old_lady.tscn").instantiate() as OldLady
	_add(lady)
	lady.position = Vector3.ZERO
	lady.leave(Vector3(5.0, 0.0, 0.0))
	var seconds: float = 0.0
	while lady.state == OldLady.State.WALKING_OUT and seconds < 20.0:
		lady.step(0.05)
		seconds += 0.05
	check(seconds < 2.5, "5 m away in under 2.5 s (took %.2f)" % seconds)
	_free(lady)
