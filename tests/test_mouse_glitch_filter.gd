extends "res://tests/unit_test_base.gd"
## MouseGlitchFilter: Chrome pointer-lock jumps are dropped, real movement and flicks are kept.


func test_small_movement_is_kept() -> void:
	var filter: MouseGlitchFilter = MouseGlitchFilter.new()
	check(filter.accept(Vector2(3, -2)), "a small move is kept")
	check(filter.accept(Vector2(40, 10)), "a normal quick move is kept")


func test_sudden_jump_is_dropped() -> void:
	var filter: MouseGlitchFilter = MouseGlitchFilter.new()
	for i: int in 10:
		filter.accept(Vector2(5, 1))
	check(not filter.accept(Vector2(-845, -138)), "a jump out of slow movement is dropped")
	check(not filter.accept(Vector2(821, 100)), "the jump back is dropped too")
	check(filter.accept(Vector2(6, 0)), "normal movement after the jump is kept")


func test_jump_from_rest_is_dropped() -> void:
	var filter: MouseGlitchFilter = MouseGlitchFilter.new()
	check(not filter.accept(Vector2(485, -14)), "a jump with no movement before it is dropped")


func test_building_flick_is_kept() -> void:
	var filter: MouseGlitchFilter = MouseGlitchFilter.new()
	var kept: int = 0
	for length: float in [20.0, 60.0, 120.0, 200.0, 300.0, 380.0, 300.0, 150.0]:
		if filter.accept(Vector2(length, 0)):
			kept += 1
	check_eq(kept, 8, "every event of a flick that builds up is kept")


func test_dropped_event_does_not_change_average() -> void:
	var filter: MouseGlitchFilter = MouseGlitchFilter.new()
	filter.accept(Vector2(10, 0))
	var before: float = filter.average
	filter.accept(Vector2(900, 0))
	check_eq(filter.average, before, "a glitch leaves the average as it was")


func test_rule_thresholds() -> void:
	check(not MouseGlitchFilter.is_glitch(199.0, 0.0), "below the minimum is never a glitch")
	check(MouseGlitchFilter.is_glitch(201.0, 0.0), "above the minimum after rest is a glitch")
	check(not MouseGlitchFilter.is_glitch(300.0, 60.0), "300 px after 60 px average is real")
	check(MouseGlitchFilter.is_glitch(400.0, 60.0), "400 px after 60 px average is a glitch")
