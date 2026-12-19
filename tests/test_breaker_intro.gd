extends "res://tests/unit_test_base.gd"
## The overview screen shown before the breaker mini-game.

const PuzzleScene = preload("res://scenes/ui/breaker_puzzle.tscn")
const KEYS: Array[String] = [
	"screen.breaker.intro.title", "screen.breaker.intro.goal", "screen.breaker.intro.step_1_title",
	"screen.breaker.intro.step_1_body", "screen.breaker.intro.step_2_title", "screen.breaker.intro.step_2_body",
	"screen.breaker.intro.step_3_title", "screen.breaker.intro.step_3_body", "screen.breaker.intro.demo_label",
	"screen.breaker.intro.demo_live", "screen.breaker.intro.demo_still", "screen.breaker.intro.start",
	"screen.breaker.intro.start_hint",
]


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


func _make() -> BreakerPuzzle:
	var puzzle: BreakerPuzzle = PuzzleScene.instantiate() as BreakerPuzzle
	_add(puzzle)
	return puzzle


func test_texts_exist_and_are_plain() -> void:
	for key: String in KEYS:
		check(GameText.has_text(key), "%s exists" % key)
		var text: String = GameText.get_text(key)
		for i: int in text.length():
			check(text.unicode_at(i) < 128, "%s is plain ASCII" % key)


func test_overview_comes_first_and_start_opens_the_board() -> void:
	var puzzle: BreakerPuzzle = _make()
	puzzle.forced_layout = 0
	puzzle.start_puzzle()
	check(puzzle.is_open() and puzzle.overview_active and puzzle.overview.visible, "overview is on screen")
	check(not puzzle.is_processing(), "the board animation has not started")
	puzzle.overview.start()
	check(not puzzle.overview_active and not puzzle.overview.visible, "Start closes the overview")
	check(puzzle.is_processing() and puzzle.is_open(), "the board is live")
	_free(puzzle)


func test_escape_on_the_overview_closes_without_success() -> void:
	var puzzle: BreakerPuzzle = _make()
	var results: Array[bool] = []
	puzzle.finished.connect(func(ok: bool) -> void: results.append(ok))
	puzzle.start_puzzle()
	puzzle.overview.cancel()
	check_eq(results, [false] as Array[bool], "finished(false)")
	check(not puzzle.is_open() and not puzzle.overview_active, "closed")
	_free(puzzle)


func test_demo_two_routes_both_must_be_cut() -> void:
	check(BreakerIntro.house_powered(0.0), "powered at the start")
	check(BreakerIntro.route_live(0.0, true) and BreakerIntro.route_live(0.0, false), "both routes live")
	var after_first: float = BreakerIntro.DEMO_FLIPS[0].x + 0.1
	check(not BreakerIntro.route_live(after_first, true), "top route cut after the first flip")
	check(BreakerIntro.route_live(after_first, false), "bottom route still live")
	check(BreakerIntro.house_powered(after_first), "still powered after one flip")
	var after_second: float = BreakerIntro.DEMO_FLIPS[1].x + 0.1
	check(not BreakerIntro.house_powered(after_second), "dark after both routes are cut")
	check(not BreakerIntro.house_powered(BreakerIntro.LEAVE_AT), "stays dark until the loop restarts")
	check(BreakerIntro.house_powered(BreakerIntro.DEMO_SECONDS + 0.2), "the loop starts over")


func test_demo_power_bar_and_cursor() -> void:
	check_eq(BreakerIntro.flips_made(0.0), 0, "no flips yet")
	check_eq(BreakerIntro.flips_made(BreakerIntro.DEMO_FLIPS[0].x + 0.1), 1, "one flip")
	check_eq(BreakerIntro.flips_made(BreakerIntro.DEMO_FLIPS[1].x + 0.1), 2, "two flips")
	check(BreakerIntro.clicking(BreakerIntro.DEMO_FLIPS[0].x + 0.1), "click ripple at the flip")
	check(not BreakerIntro.clicking(BreakerIntro.DEMO_FLIPS[0].x + 1.0), "ripple is short")
	check_eq(BreakerIntro.cursor_target(BreakerIntro.DEMO_FLIPS[0].x - 0.2), 0, "cursor reaches switch 0 first")
	check_eq(BreakerIntro.cursor_target(BreakerIntro.DEMO_FLIPS[1].x - 0.2), 3, "then switch 3")
	check_eq(BreakerIntro.cursor_target(0.2), -1, "resting at the start")
