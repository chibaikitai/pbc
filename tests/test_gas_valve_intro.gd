extends "res://tests/unit_test_base.gd"
## The overview screen shown before the gas valve mini-game.

const Puzzle = preload("res://scenes/ui/gas_valve_puzzle.tscn")
const KEYS: Array[String] = [
	"screen.gas.intro.title", "screen.gas.intro.goal", "screen.gas.intro.step_1_title",
	"screen.gas.intro.step_1_body", "screen.gas.intro.step_2_title", "screen.gas.intro.step_2_body",
	"screen.gas.intro.step_3_title", "screen.gas.intro.step_3_body", "screen.gas.intro.demo_label",
	"screen.gas.intro.start", "screen.gas.intro.start_hint",
]


## Adds a node to the tree. The runner works before the root is ready, so _ready() may not have
## run yet: run it by hand (children first).
func _add(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	if not node.is_node_ready():
		for child: Node in node.find_children("*", "", true, false):
			if not child.is_node_ready():
				child.notification(Node.NOTIFICATION_READY)
		node.notification(Node.NOTIFICATION_READY)


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _make() -> Control:
	var puzzle: Control = Puzzle.instantiate() as Control
	puzzle.set_anchors_preset(Control.PRESET_TOP_LEFT)
	puzzle.size = Vector2(1152.0, 648.0)
	_add(puzzle)
	return puzzle


func test_texts_exist_and_are_plain() -> void:
	for key: String in KEYS:
		check(GameText.has_text(key), "%s exists" % key)
		var text: String = GameText.get_text(key)
		for i: int in text.length():
			check(text.unicode_at(i) < 128, "%s is plain ASCII" % key)


func test_overview_comes_first_and_start_activates_the_wheel() -> void:
	var puzzle: Control = _make()
	puzzle.start_puzzle()
	check(puzzle.intro_active and puzzle.intro.visible, "overview is on screen")
	puzzle.grab(puzzle.valve_center() + Vector2(puzzle.valve_radius() * 0.8, 0.0))
	check(not puzzle.dragging, "the wheel is inactive behind the overview")
	puzzle.intro.start()
	check(not puzzle.intro_active and not puzzle.intro.visible, "Start closes the overview")
	puzzle.grab(puzzle.valve_center() + Vector2.RIGHT * puzzle.valve_radius() * 0.8)
	check(puzzle.dragging, "the wheel works after Start")
	_free(puzzle)


func test_escape_on_the_overview_closes_the_valve() -> void:
	var puzzle: Control = _make()
	var results: Array[bool] = []
	puzzle.finished.connect(func(ok: bool) -> void: results.append(ok))
	puzzle.start_puzzle()
	puzzle.intro.cancel()
	check_eq(results, [false] as Array[bool], "finished(false), no success")
	check(not puzzle.visible and not puzzle.intro_active, "closed")
	_free(puzzle)


func test_demo_timeline() -> void:
	check_eq(GasValveIntro.spin_amount(0.0), 0.0, "not spinning at the start")
	check(is_equal_approx(GasValveIntro.spin_amount(GasValveIntro.DEMO_SPIN_END), 1.0), "fully spun at the end")
	check(GasValveIntro.spin_amount(3.5) > 0.0 and GasValveIntro.spin_amount(3.5) < 1.0, "spinning in between")
	check(not GasValveIntro.demo_pressed(0.5), "button up while the cursor arrives")
	check(GasValveIntro.demo_pressed(3.0), "button held while spinning")
	check(not GasValveIntro.demo_locked(4.0), "not locked yet")
	check(GasValveIntro.demo_locked(GasValveIntro.DEMO_LOCK_AT + 0.1), "locked after the spin")
	check(not GasValveIntro.demo_pressed(GasValveIntro.DEMO_LOCK_AT + 0.1), "button released at the lock")
	check_eq(GasValveIntro.demo_percent(GasValveIntro.DEMO_LOCK_AT + 0.1), 100, "100% once locked")
	check(GasValveIntro.demo_percent(0.5) < 50, "starts low")
	check(GasValveIntro.demo_percent(GasValveIntro.DEMO_SPIN_END) == 100, "the spin ends on the target")
	check(not GasValveIntro.demo_locked(GasValveIntro.DEMO_SECONDS + 0.5), "the loop starts over")
