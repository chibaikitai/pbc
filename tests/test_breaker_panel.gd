extends "res://tests/unit_test_base.gd"
## Screen 16 breaker mini-game (#17): the BreakerPanel rules, the BreakerPuzzle screen's
## start / wrong pick / success / cancel interface, and that GameState records the
## breaker once.

const PuzzleScene: PackedScene = preload("res://scenes/ui/breaker_puzzle.tscn")
const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")

var _results: Array[bool] = []
var _state_changes: int = 0


## Adds a node to the tree. The runner works in SceneTree._initialize(), before the root
## enters the tree, so _ready() may not have run yet: run it by hand in that case.
func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _on_finished(success: bool) -> void:
	_results.append(success)


func _on_state_changed() -> void:
	_state_changes += 1


func _new_puzzle() -> BreakerPuzzle:
	_results.clear()
	var puzzle: BreakerPuzzle = PuzzleScene.instantiate() as BreakerPuzzle
	_add(puzzle)
	puzzle.finished.connect(_on_finished)
	return puzzle


func test_starts_with_power_on_and_a_circuit_selected() -> void:
	var panel: BreakerPanel = BreakerPanel.new()
	check_eq(panel.breaker_count(), 5, "MAIN + 4 circuits")
	check_eq(panel.breaker_id(BreakerPanel.MAIN), "main", "MAIN comes first")
	check(panel.selected != BreakerPanel.MAIN, "selection does not start on MAIN")
	check_eq(panel.meter_volts(), 100, "100 V at the start")
	for i: int in range(panel.breaker_count()):
		check(panel.has_power(i), "circuit %d has power" % i)
	check(not panel.solved, "not solved")


func test_circuit_breaker_only_cuts_its_own_circuit() -> void:
	var panel: BreakerPanel = BreakerPanel.new()
	check_eq(panel.flip(3), BreakerPanel.FlipResult.CIRCUIT_OFF, "circuit off")
	check(not panel.solved, "a circuit breaker does not solve it")
	check(not panel.has_power(3), "that circuit is off")
	check(panel.has_power(1), "other circuits still on")
	check_eq(panel.meter_volts(), 100, "meter still 100 V")
	check_eq(panel.wrong_flips, 1, "one wrong flip")
	check_eq(panel.flip(3), BreakerPanel.FlipResult.CIRCUIT_ON, "flip again turns it back on")
	check(panel.has_power(3), "power back")
	check_eq(panel.wrong_flips, 1, "turning it back on is not another mistake")


func test_main_breaker_solves_and_cuts_everything() -> void:
	var panel: BreakerPanel = BreakerPanel.new()
	panel.flip(2)
	check_eq(panel.flip(BreakerPanel.MAIN), BreakerPanel.FlipResult.SOLVED, "MAIN solves")
	check(panel.solved, "solved")
	check_eq(panel.meter_volts(), 0, "0 V")
	for i: int in range(panel.breaker_count()):
		check(not panel.has_power(i), "circuit %d has no power" % i)
	check_eq(panel.flip(1), BreakerPanel.FlipResult.IGNORED, "no flips after solving")
	check_eq(panel.flip(BreakerPanel.MAIN), BreakerPanel.FlipResult.IGNORED, "MAIN cannot solve twice")


func test_selection_and_retry() -> void:
	var panel: BreakerPanel = BreakerPanel.new()
	for _i: int in range(10):
		panel.move_selection(-1)
	check_eq(panel.selected, BreakerPanel.MAIN, "selection stops at the left end")
	for _i: int in range(10):
		panel.move_selection(1)
	check_eq(panel.selected, panel.breaker_count() - 1, "selection stops at the right end")
	check_eq(panel.flip(99), BreakerPanel.FlipResult.IGNORED, "out of range ignored")
	panel.flip(4)
	panel.flip(BreakerPanel.MAIN)
	panel.reset()
	check(not panel.solved and panel.meter_volts() == 100 and panel.has_power(4), "reset restores the panel")
	check_eq(panel.wrong_flips, 0, "reset clears mistakes")


func test_puzzle_wrong_pick_shows_hint_then_success_reports_once() -> void:
	var puzzle: BreakerPuzzle = _new_puzzle()
	puzzle.start_puzzle()
	check(puzzle.is_open(), "open after start")
	check(puzzle.title_label.text == GameText.get_text("screen.breaker.title"), "title")
	puzzle.flip_breaker(2)
	check(puzzle.hint_label.text.contains("Kitchen"), "hint names the wrong circuit")
	check(puzzle.is_open() and _results.is_empty(), "a wrong pick keeps the puzzle open")
	puzzle.flip_breaker(1)
	check(puzzle.hint_label.text.contains("big one on the left"), "second mistake gives a stronger hint")
	puzzle.flip_breaker(BreakerPanel.MAIN)
	check(puzzle.panel.solved, "solved")
	check_eq(puzzle.title_label.text, GameText.get_text("screen.breaker.success_title"), "success title")
	check(_results.is_empty(), "success feedback stays up first")
	puzzle.cancel_puzzle()
	check(_results.is_empty(), "cancel is ignored after success")
	puzzle._process(BreakerPuzzle.SUCCESS_SECONDS)
	check_eq(_results, [true] as Array[bool], "finished(true) once")
	check(not puzzle.is_open(), "closed")
	puzzle._process(1.0)
	check_eq(_results.size(), 1, "no second report")
	puzzle.free()


func test_puzzle_cancel_and_retry() -> void:
	var puzzle: BreakerPuzzle = _new_puzzle()
	puzzle.start_puzzle()
	puzzle.flip_breaker(3)
	puzzle.cancel_puzzle()
	check_eq(_results, [false] as Array[bool], "cancel reports finished(false)")
	check(not puzzle.is_open(), "closed after cancel")
	puzzle.start_puzzle()
	check(puzzle.is_open() and not puzzle.panel.solved, "retry opens a fresh panel")
	check(puzzle.panel.has_power(3), "retry restores every circuit")
	puzzle.free()


func test_game_state_records_breaker_once() -> void:
	var state: Node = GameStateScript.new()
	_state_changes = 0
	state.connect(&"state_changed", _on_state_changed)
	state.set_breaker_shut_off(true)
	state.set_breaker_shut_off(true)
	check(state.breaker_shut_off, "breaker off")
	check_eq(_state_changes, 1, "a repeat success is not recorded again")
	check(state.get_response_record().breaker_shut_off, "response record has the breaker")
	state.free()
