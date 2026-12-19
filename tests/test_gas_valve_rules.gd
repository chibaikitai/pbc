extends "res://tests/unit_test_base.gd"


func test_ten_degree_steps_rotate_both_directions_and_wrap() -> void:
	var start: float = deg_to_rad(355.0)
	check(is_equal_approx(GasValveRules.angle_for_progress(start, 1), deg_to_rad(5.0)), "clockwise step wraps")
	check_eq(GasValveRules.advance(0, -1), 35, "reverse wraps from zero")
	check_eq(GasValveRules.advance(35, 1), 0, "forward wraps from 35")
	check(is_equal_approx(GasValveRules.angle_for_progress(start, 35), deg_to_rad(345.0)), "reverse is ten degrees")


func test_can_turn_past_target_and_reverse_to_close() -> void:
	var puzzle: Control = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate() as Control
	puzzle.start_puzzle()
	puzzle.progress[0] = puzzle.targets[0] - 1
	puzzle._turn(0)
	check(puzzle.closed[0], "reaches closed position")
	puzzle._turn(0)
	check_eq(puzzle.progress[0], puzzle.targets[0] + 1, "keeps turning past target")
	check(not puzzle.closed[0], "moving past target opens dial")
	check_eq(puzzle._closed_count(), 0, "gas gauge reflects the open dial")
	puzzle._turn(0, -1)
	check(puzzle.closed[0], "reverse returns to the closed position")
	puzzle.free()


func test_reopening_moves_away_from_target_on_either_side() -> void:
	check_eq(GasValveRules.reopen(7, 7), 6, "closed dial slips open")
	check_eq(GasValveRules.reopen(6, 7), 5, "dial before target moves away")
	check_eq(GasValveRules.reopen(8, 7), 9, "dial past target moves away")
	check_eq(GasValveRules.reopen(0, 1), 35, "reopening wraps")
	check(is_equal_approx(GasValveRules.alignment_fraction(7, 7), 1.0), "aligned progress is full")
	check(GasValveRules.alignment_fraction(8, 7) < 1.0, "overshooting reduces alignment")


func test_gas_gauge_follows_five_dials_in_both_directions() -> void:
	for count: int in range(6):
		check(is_equal_approx(GasValveRules.gas_fraction(count), 1.0 - float(count) * 0.2), "gauge reflects %d closed dials" % count)
	check(is_zero_approx(GasValveRules.gas_fraction(6)), "closed count clamped")


func test_other_closed_dial_can_reopen_but_active_dial_cannot() -> void:
	var puzzle: Control = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate() as Control
	puzzle.start_puzzle()
	puzzle.progress[0] = puzzle.targets[0]
	puzzle.closed[0] = true
	puzzle._turn(1)
	puzzle.reopen_remaining = 0.1
	puzzle._process(0.2)
	check_eq(puzzle.progress[0], puzzle.targets[0] - 1, "closed dial reopens by one step")
	check(not puzzle.closed[0], "green closed status removed")
	check_eq(puzzle.progress[1], 1, "dial being turned does not slip")
	puzzle._turn(0)
	check(puzzle.closed[0], "one tap closes the reopened dial again")
	puzzle.free()


func test_reopening_never_targets_an_untouched_dial() -> void:
	var puzzle: Control = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate() as Control
	puzzle.start_puzzle()
	puzzle._turn(0)
	puzzle._reopen_one()
	check_eq(puzzle.progress, [1, 0, 0, 0, 0] as Array[int], "no eligible dial changes")
	puzzle.free()


func test_puzzle_completes_and_retry_resets() -> void:
	var puzzle: Control = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate() as Control
	puzzle.start_puzzle()
	check_eq(puzzle.keys.size(), 5, "five controls")
	for i: int in range(5):
		for j: int in range(i + 1, 5):
			check(puzzle.keys[i] != puzzle.keys[j], "keys are distinct")
		for _step: int in range(puzzle.targets[i]):
			puzzle._turn(i)
	check(puzzle.solved and puzzle._closed_count() == 5, "all dials close and solve")
	puzzle.start_puzzle()
	check(not puzzle.solved and puzzle._closed_count() == 0, "retry clears closed state")
	check_eq(puzzle.progress, [0, 0, 0, 0, 0] as Array[int], "retry clears progress")
	puzzle.free()
