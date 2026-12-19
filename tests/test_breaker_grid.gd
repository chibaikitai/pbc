extends "res://tests/unit_test_base.gd"
## Screen 16 breaker mini-game (#17): the BreakerGrid rules (live pathing, faulty switches,
## the flip budget and trips), brute-force checks of the hand-made layouts, the
## BreakerPuzzle screen's start / success / cancel interface, and that GameState records
## the breaker once.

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


func _cell(row: int, col: int) -> int:
	return row * BreakerGrid.SIZE + col


func _first_faulty(grid: BreakerGrid) -> int:
	return grid.faulty.find(true)


## The fewest good (non-faulty) switches that cut the apartment off, by brute force.
## Returns 0 if none up to `limit` work.
func _min_cut(grid: BreakerGrid, limit: int) -> int:
	var good: Array[int] = []
	for cell: int in range(BreakerGrid.CELL_COUNT):
		if not grid.faulty[cell]:
			good.append(cell)
	for size: int in range(1, limit + 1):
		if _any_subset_cuts(grid, good, size, 0, []):
			return size
	return 0


func _any_subset_cuts(grid: BreakerGrid, good: Array[int], size: int, start: int, chosen: Array[int]) -> bool:
	if chosen.size() == size:
		return not grid.powers_apartment_with_cuts(chosen)
	for i: int in range(start, good.size()):
		var next: Array[int] = chosen.duplicate()
		next.append(good[i])
		if _any_subset_cuts(grid, good, size, i + 1, next):
			return true
	return false


## The good switches wired straight to a terminal.
func _good_cells(grid: BreakerGrid, cells: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for cell: int in cells:
		if not grid.faulty[cell]:
			result.append(cell)
	return result


func test_every_layout_starts_live_with_all_switches_on() -> void:
	for index: int in range(BreakerGrid.layout_count()):
		var grid: BreakerGrid = BreakerGrid.new(index)
		check(grid.apartment_has_power(), "layout %d: the apartment has power" % index)
		check_eq(grid.meter_volts(), 100, "layout %d: 100 V" % index)
		check_eq(grid.flips_left, grid.budget, "layout %d: full budget" % index)
		check(not grid.is_solved(), "layout %d: not solved" % index)
		for cell: int in range(BreakerGrid.CELL_COUNT):
			check_eq(grid.state(cell), BreakerGrid.SwitchState.CLOSED, "layout %d cell %d starts ON" % [index, cell])
			check(grid.is_live(cell), "layout %d cell %d has power at the start" % [index, cell])
		check_eq(grid.live_wires().size(), grid.wires.size(), "layout %d: every wire glows" % index)


func test_layouts_are_solvable_within_budget_but_not_by_terminal_cuts() -> void:
	check_eq(BreakerGrid.layout_count(), 3, "three layouts")
	for index: int in range(BreakerGrid.layout_count()):
		var grid: BreakerGrid = BreakerGrid.new(index)
		var fewest: int = _min_cut(grid, grid.budget)
		check(fewest >= 2 and fewest <= 4, "layout %d: fewest good cuts is 2-4 (got %d)" % [index, fewest])
		check(grid.budget - fewest >= 2 and grid.budget - fewest <= 3,
				"layout %d: budget is the fewest cuts + 2 or 3" % index)
		check(grid.powers_apartment_with_cuts(_good_cells(grid, grid.feed_cells())),
				"layout %d: cutting the switches next to the FEED is not enough" % index)
		check(grid.powers_apartment_with_cuts(_good_cells(grid, grid.apartment_cells())),
				"layout %d: cutting the switches next to the APARTMENT is not enough" % index)
		check(grid.faulty.count(true) >= 2, "layout %d: has faulty switches" % index)


func test_cut_darkens_only_the_lines_behind_it() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	# Layout 0: the FEED reaches (0,0); (0,1) and (1,0) lead away from it.
	check_eq(grid.flip(_cell(0, 1)), BreakerGrid.FlipResult.CUT, "cut")
	check_eq(grid.state(_cell(0, 1)), BreakerGrid.SwitchState.OPEN, "switch is OFF")
	check(not grid.is_live(_cell(0, 1)), "the cut switch has no power")
	check(grid.is_live(_cell(0, 2)), "the switch behind it is still fed another way")
	check(grid.live_wires().size() < grid.wires.size(), "some wires went dark")
	check_eq(grid.flips_left, grid.budget - 1, "one tick used")
	check(grid.apartment_has_power(), "power still reaches the apartment")


func test_flip_back_on_restores_power_and_costs_a_tick() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	grid.flip(_cell(0, 1))
	check_eq(grid.flip(_cell(0, 1)), BreakerGrid.FlipResult.RESTORED, "back on")
	check(grid.is_live(_cell(0, 1)), "power back")
	check_eq(grid.live_wires().size(), grid.wires.size(), "every wire glows again")
	check_eq(grid.flips_left, grid.budget - 2, "both flips used a tick")


func test_faulty_switch_arcs_and_cannot_be_cut() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	var bad: int = _cell(0, 0)
	check(grid.faulty[bad], "layout 0 has a faulty switch next to the FEED")
	check(not grid.is_burnt(bad), "hidden until flipped")
	check_eq(grid.flip(bad), BreakerGrid.FlipResult.ARCED, "it arcs")
	check(grid.is_burnt(bad), "marked burnt")
	check(grid.is_live(bad), "still conducts")
	check(grid.apartment_has_power(), "power still flows")
	check_eq(grid.flips_left, grid.budget - 1, "an arc uses a tick")
	check_eq(grid.flip(bad), BreakerGrid.FlipResult.IGNORED, "a burnt switch cannot be flipped again")
	check_eq(grid.flips_left, grid.budget - 1, "and that costs nothing")


func test_running_out_trips_resets_switches_and_keeps_burnt_marks() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	var bad: int = _cell(0, 0)
	check_eq(grid.flip(bad), BreakerGrid.FlipResult.ARCED, "arc")
	check_eq(grid.flip(_cell(0, 1)), BreakerGrid.FlipResult.CUT, "cut 1")
	check_eq(grid.flip(_cell(0, 2)), BreakerGrid.FlipResult.CUT, "cut 2")
	check_eq(grid.flips_left, 1, "one tick left")
	check_eq(grid.flip(_cell(0, 3)), BreakerGrid.FlipResult.TRIPPED, "the last tick trips the circuit")
	check_eq(grid.last_action, BreakerGrid.FlipResult.CUT, "the last flip was a cut")
	check_eq(grid.trips, 1, "one trip")
	check_eq(grid.flips_left, grid.budget, "the bar refills")
	for cell: int in [_cell(0, 1), _cell(0, 2), _cell(0, 3)]:
		check_eq(grid.state(cell), BreakerGrid.SwitchState.CLOSED, "cell %d snapped back ON" % cell)
	check(grid.is_burnt(bad), "the burnt switch stays marked")
	check(grid.apartment_has_power(), "power is back")
	check(not grid.is_solved(), "not solved")


func test_solving_cuts_the_apartment_off() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	check_eq(grid.flip(_cell(0, 1)), BreakerGrid.FlipResult.CUT, "first cut")
	check_eq(grid.flip(_cell(1, 0)), BreakerGrid.FlipResult.SOLVED, "second cut solves layout 0")
	check(grid.is_solved(), "solved")
	check(not grid.apartment_has_power(), "no power at the apartment")
	check_eq(grid.meter_volts(), 0, "0 V")
	for cell: int in range(BreakerGrid.CELL_COUNT):
		if cell != _cell(0, 0):
			check(not grid.is_live(cell), "cell %d is dark" % cell)
	check_eq(grid.flip(_cell(2, 1)), BreakerGrid.FlipResult.IGNORED, "no flips after solving")


func test_solving_on_the_last_tick_wins_instead_of_tripping() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	grid.flip(_cell(0, 0))	# arc
	grid.flip(_cell(2, 2))	# arc
	grid.flip(_cell(0, 1))
	check_eq(grid.flips_left, 1, "one tick left")
	check_eq(grid.flip(_cell(1, 0)), BreakerGrid.FlipResult.SOLVED, "the last tick solves it")
	check_eq(grid.trips, 0, "no trip")


func test_flip_out_of_range_and_reset() -> void:
	var grid: BreakerGrid = BreakerGrid.new(1)
	check_eq(grid.flip(-1), BreakerGrid.FlipResult.IGNORED, "negative ignored")
	check_eq(grid.flip(BreakerGrid.CELL_COUNT), BreakerGrid.FlipResult.IGNORED, "too large ignored")
	check_eq(grid.flips_left, grid.budget, "ignored flips are free")
	var bad: int = _first_faulty(grid)
	grid.flip(bad)
	grid.reset()
	check(not grid.is_burnt(bad), "a fresh start forgets the burnt marks")
	check_eq(grid.flips_left, grid.budget, "full budget")


func test_pick_layout_uses_the_rng() -> void:
	var grid: BreakerGrid = BreakerGrid.new()
	var seen: Dictionary = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for _i: int in range(40):
		seen[grid.pick_layout(rng)] = true
	check_eq(seen.size(), BreakerGrid.layout_count(), "every layout comes up")
	var a: RandomNumberGenerator = RandomNumberGenerator.new()
	var b: RandomNumberGenerator = RandomNumberGenerator.new()
	a.seed = 123
	b.seed = 123
	check_eq(BreakerGrid.new().pick_layout(a), BreakerGrid.new().pick_layout(b), "same seed, same layout")


## Wires a real cut would darken, for a fresh copy of the layout (cell must be good).
func _wires_killed_by_real_cut(index: int, cell: int) -> Array[int]:
	var copy: BreakerGrid = BreakerGrid.new(index)
	var before: Array[int] = copy.live_wires()
	copy.flip(cell)
	var killed: Array[int] = []
	for wire: int in before:
		if not copy.is_wire_live(wire):
			killed.append(wire)
	return killed


func test_preview_matches_a_real_cut_on_every_good_switch() -> void:
	for index: int in range(BreakerGrid.layout_count()):
		var grid: BreakerGrid = BreakerGrid.new(index)
		for cell: int in range(BreakerGrid.CELL_COUNT):
			if grid.faulty[cell]:
				continue
			var preview: Array[int] = grid.edges_cut_by(cell)
			check_eq(preview, _wires_killed_by_real_cut(index, cell), "layout %d cell %d preview" % [index, cell])
			check(not preview.is_empty(), "layout %d cell %d: a cut always darkens its own wires" % [index, cell])
		check_eq(grid.flips_left, grid.budget, "layout %d: previews cost nothing" % index)
		for cell: int in range(BreakerGrid.CELL_COUNT):
			check_eq(grid.state(cell), BreakerGrid.SwitchState.CLOSED, "layout %d cell %d unchanged by previews" % [index, cell])


func test_preview_never_reveals_a_hidden_fault() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	var bad: int = _cell(0, 0)
	check(grid.faulty[bad], "(0,0) is faulty in layout 0")
	# It is the only switch on the FEED, so a normal switch there would darken everything.
	check_eq(grid.edges_cut_by(bad).size(), grid.wires.size(), "previewed like a normal switch")
	check(not grid.is_burnt(bad), "the preview does not mark it")
	grid.flip(bad)
	check(grid.edges_cut_by(bad).is_empty(), "once known to be burnt there is nothing to preview")


func test_preview_is_empty_for_off_switches_and_after_solving() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	grid.flip(_cell(0, 1))
	check(grid.edges_cut_by(_cell(0, 1)).is_empty(), "an OFF switch has no cut preview")
	check(grid.edges_cut_by(-1).is_empty() and grid.edges_cut_by(BreakerGrid.CELL_COUNT).is_empty(), "out of range")
	grid.flip(_cell(1, 0))
	check(grid.is_solved(), "solved")
	check(grid.edges_cut_by(_cell(2, 1)).is_empty(), "nothing to preview once solved")


func test_power_distances_follow_the_current() -> void:
	var grid: BreakerGrid = BreakerGrid.new(0)
	var distance: Array[int] = grid.power_distances()
	check_eq(distance[_cell(0, 0)], 0, "the FEED switch is step 0")
	check_eq(distance[_cell(0, 1)], 1, "its neighbours are step 1")
	check_eq(distance[_cell(1, 0)], 1, "both of them")
	check_eq(distance[_cell(3, 3)], 6, "the far corner is 6 steps away")
	grid.flip(_cell(0, 1))
	distance = grid.power_distances()
	check_eq(distance[_cell(0, 1)], -1, "an OFF switch gets no power")
	check(distance[_cell(0, 2)] > 1, "power now reaches (0,2) the long way round")


func test_puzzle_full_solve_reports_finished_once() -> void:
	var puzzle: BreakerPuzzle = _new_puzzle()
	puzzle.forced_layout = 0
	puzzle.start_puzzle(true)
	check(puzzle.is_open(), "open after start")
	check_eq(puzzle.title_label.text, GameText.get_text("screen.breaker.title"), "title")
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.hint_start"), "start hint")
	check_eq(puzzle.flip_switch(_cell(0, 0)), BreakerGrid.FlipResult.ARCED, "faulty switch arcs")
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.hint_arced"), "arc hint")
	puzzle.flip_switch(_cell(0, 0))
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.hint_burnt"), "burnt hint")
	puzzle.flip_switch(_cell(0, 1))
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.hint_cut"), "cut hint")
	puzzle.flip_switch(_cell(0, 2))
	check_eq(puzzle.flip_switch(_cell(0, 3)), BreakerGrid.FlipResult.TRIPPED, "trip")
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.hint_tripped"), "trip hint")
	check(puzzle.is_open() and _results.is_empty(), "a trip keeps the puzzle open")
	puzzle.flip_switch(_cell(0, 1))
	check_eq(puzzle.flip_switch(_cell(1, 0)), BreakerGrid.FlipResult.SOLVED, "solved")
	check_eq(puzzle.title_label.text, GameText.get_text("screen.breaker.success_title"), "success title")
	check_eq(puzzle.hint_label.text, GameText.get_text("screen.breaker.success_body"), "safety lesson")
	check(_results.is_empty(), "success feedback stays up first")
	puzzle.cancel_puzzle()
	check(_results.is_empty(), "cancel is ignored after success")
	puzzle._process(BreakerPuzzle.SUCCESS_SECONDS)
	check_eq(_results, [true] as Array[bool], "finished(true) once")
	check(not puzzle.is_open(), "closed")
	puzzle._process(1.0)
	check_eq(_results.size(), 1, "no second report")
	puzzle.free()


func test_puzzle_cursor_stays_on_the_grid() -> void:
	var puzzle: BreakerPuzzle = _new_puzzle()
	puzzle.start_puzzle(true)
	for _i: int in range(6):
		puzzle.move_cursor(Vector2i.LEFT)
		puzzle.move_cursor(Vector2i.UP)
	check_eq(puzzle.cursor_cell(), 0, "top-left corner")
	for _i: int in range(6):
		puzzle.move_cursor(Vector2i.RIGHT)
		puzzle.move_cursor(Vector2i.DOWN)
	check_eq(puzzle.cursor_cell(), BreakerGrid.CELL_COUNT - 1, "bottom-right corner")
	puzzle.free()


func test_puzzle_cancel_and_retry() -> void:
	var puzzle: BreakerPuzzle = _new_puzzle()
	puzzle.forced_layout = 0
	puzzle.start_puzzle(true)
	puzzle.flip_switch(_cell(0, 0))
	puzzle.flip_switch(_cell(0, 1))
	puzzle.cancel_puzzle()
	check_eq(_results, [false] as Array[bool], "cancel reports finished(false)")
	check(not puzzle.is_open(), "closed after cancel")
	puzzle.forced_layout = -1
	puzzle.rng.seed = 5
	puzzle.start_puzzle(true)
	check(puzzle.is_open() and not puzzle.grid.is_solved(), "retry opens a fresh board")
	check_eq(puzzle.grid.flips_left, puzzle.grid.budget, "full budget again")
	for cell: int in range(BreakerGrid.CELL_COUNT):
		check_eq(puzzle.grid.state(cell), BreakerGrid.SwitchState.CLOSED, "cell %d ON again" % cell)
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
