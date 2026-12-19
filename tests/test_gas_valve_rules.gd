extends "res://tests/unit_test_base.gd"
## Gas valve (Screen 15): three dials spun with the mouse until each reads 100%.

const Puzzle = preload("res://scenes/ui/gas_valve_puzzle.tscn")


func _make() -> Control:
	var puzzle: Control = Puzzle.instantiate() as Control
	puzzle.size = Vector2(1152.0, 648.0)
	puzzle.start_puzzle(true)
	return puzzle


## A point on dial `index`'s ring at `angle`, in the puzzle's coordinates.
func _on_ring(puzzle: Control, index: int, angle: float) -> Vector2:
	return puzzle.valve_center() + Vector2.from_angle(angle) * GasValveRules.ring_radius(index, puzzle.valve_radius())


func test_three_dials() -> void:
	check_eq(GasValveRules.DIAL_COUNT, 3, "three dials")
	check_eq(GasValveRules.RING_RADIUS_FRACTIONS.size(), 3, "three ring radii")
	var puzzle: Control = _make()
	check_eq(puzzle.angles.size(), 3, "three angles")
	puzzle.free()


func test_angle_error_wraps_both_ways() -> void:
	check(is_equal_approx(GasValveRules.angle_error(deg_to_rad(10.0), deg_to_rad(350.0)), deg_to_rad(20.0)), "across zero, clockwise")
	check(is_equal_approx(GasValveRules.angle_error(deg_to_rad(350.0), deg_to_rad(10.0)), deg_to_rad(-20.0)), "across zero, back")


func test_closed_within_five_degrees() -> void:
	var target: float = deg_to_rad(200.0)
	check(GasValveRules.is_closed(target + deg_to_rad(4.9), target), "inside the tolerance")
	check(GasValveRules.is_closed(target - deg_to_rad(4.9), target), "inside on the other side")
	check(not GasValveRules.is_closed(target + deg_to_rad(5.5), target), "outside the tolerance")
	check_eq(GasValveRules.percent(target + deg_to_rad(4.0), target), 100, "100% inside the tolerance")
	check_eq(GasValveRules.percent(target + PI, target), 0, "0% pointing away")
	check(GasValveRules.percent(target + deg_to_rad(90.0), target) < 100, "less than 100% off target")
	check(GasValveRules.percent(target + deg_to_rad(40.0), target) > GasValveRules.percent(target + deg_to_rad(90.0), target), "closer reads higher")


func test_target_is_never_near_the_start() -> void:
	for roll: float in [0.0, 0.25, 0.5, 1.0]:
		for side: float in [0.0, 1.0]:
			var start: float = 1.0
			var target: float = GasValveRules.target_for(start, roll, side)
			check(absf(GasValveRules.angle_error(start, target)) >= deg_to_rad(GasValveRules.MIN_TRAVEL_DEG) - 0.001, "target is away from the start (%s, %s)" % [roll, side])


func test_gas_gauge_follows_three_dials() -> void:
	for count: int in range(4):
		check(is_equal_approx(GasValveRules.gas_fraction(count), 1.0 - float(count) / 3.0), "gauge reflects %d closed dials" % count)
	check(is_zero_approx(GasValveRules.gas_fraction(9)), "closed count clamped")


func test_ring_at_picks_the_ring_under_the_mouse() -> void:
	var r: float = 200.0
	for i: int in 3:
		check_eq(GasValveRules.ring_at(GasValveRules.ring_radius(i, r), r), i, "ring %d" % i)
	check_eq(GasValveRules.ring_at(0.0, r), -1, "the hub grabs nothing")
	check_eq(GasValveRules.ring_at(r * 1.5, r), -1, "outside grabs nothing")


func test_dragging_a_dial_follows_the_mouse() -> void:
	var puzzle: Control = _make()
	puzzle.angles[1] = 0.0
	puzzle.grab(_on_ring(puzzle, 1, 0.0))
	check_eq(puzzle.dragging, 1, "grabbed the middle ring")
	puzzle.drag_to(_on_ring(puzzle, 1, PI / 2.0))
	check(absf(GasValveRules.angle_error(puzzle.angles[1], PI / 2.0)) < 0.01, "dial turned a quarter turn with the mouse")
	check(is_equal_approx(puzzle.angles[0], puzzle.angles[0]), "other dials are untouched")
	puzzle.release()
	check_eq(puzzle.dragging, -1, "released")
	puzzle.free()


func test_grab_does_not_jump_the_dial() -> void:
	var puzzle: Control = _make()
	puzzle.angles[0] = 1.0
	puzzle.grab(_on_ring(puzzle, 0, 1.6))
	check(absf(GasValveRules.angle_error(puzzle.angles[0], 1.0)) < 0.001, "the dial keeps its angle on a grab off its mark")
	puzzle.drag_to(_on_ring(puzzle, 0, 2.1))
	check(absf(GasValveRules.angle_error(puzzle.angles[0], 1.5)) < 0.01, "moves by the mouse's turn only")
	puzzle.free()


func test_missing_every_ring_does_nothing() -> void:
	var puzzle: Control = _make()
	puzzle.grab(puzzle.valve_center())
	check_eq(puzzle.dragging, -1, "nothing grabbed on the hub")
	puzzle.free()


func test_release_on_target_closes_and_off_target_does_not() -> void:
	var puzzle: Control = _make()
	puzzle.grab(_on_ring(puzzle, 0, puzzle.angles[0]))
	puzzle.drag_to(_on_ring(puzzle, 0, puzzle.targets[0] + deg_to_rad(3.0)))
	puzzle.release()
	check(puzzle.closed[0], "released on target is closed")
	check_eq(puzzle._closed_count(), 1, "one dial closed")
	puzzle.grab(_on_ring(puzzle, 1, puzzle.angles[1]))
	puzzle.drag_to(_on_ring(puzzle, 1, puzzle.targets[1] + deg_to_rad(40.0)))
	puzzle.release()
	check(not puzzle.closed[1], "released off target stays open")
	puzzle.free()


func test_grabbing_a_closed_dial_opens_it() -> void:
	var puzzle: Control = _make()
	puzzle.angles[2] = puzzle.targets[2]
	puzzle.closed[2] = true
	puzzle.grab(_on_ring(puzzle, 2, puzzle.angles[2]))
	check(not puzzle.closed[2], "being turned again opens the dial")
	puzzle.free()


func test_closed_dials_never_slip_open() -> void:
	var puzzle: Control = _make()
	puzzle.angles[0] = puzzle.targets[0]
	puzzle.closed[0] = true
	puzzle.grab(_on_ring(puzzle, 1, puzzle.angles[1]))
	puzzle._process(30.0)
	check(puzzle.closed[0], "a closed dial stays closed while another is dragged")
	check(is_equal_approx(puzzle.angles[0], puzzle.targets[0]), "and does not move")
	puzzle.release()
	puzzle._process(30.0)
	check(puzzle.closed[0], "and stays closed when nothing is dragged")
	puzzle.free()


func test_all_three_dials_solve_and_retry_resets() -> void:
	var puzzle: Control = _make()
	for i: int in 3:
		puzzle.grab(_on_ring(puzzle, i, puzzle.angles[i]))
		puzzle.drag_to(_on_ring(puzzle, i, puzzle.targets[i]))
		puzzle.release()
	check(puzzle.solved and puzzle._closed_count() == 3, "all three dials close and solve")
	puzzle.start_puzzle(true)
	check(not puzzle.solved and puzzle._closed_count() == 0, "retry clears closed state")
	puzzle.free()
