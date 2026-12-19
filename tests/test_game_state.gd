extends "res://tests/unit_test_base.gd"
## GameState run data (#21, #31). Autoloads are not loaded in --script mode, so
## each test makes its own GameState instance from the autoload script.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _new_state() -> Node:
	return GameStateScript.new()


func test_packed_items_are_copied() -> void:
	var state: Node = _new_state()
	var source: Array[String] = ids(["power_bank"])
	state.complete_bag_packing(source)
	source.append("guitar")
	check_eq(state.packed_items, ids(["power_bank"]), "packed_items after the caller changes its array")
	state.free()


func test_first_route_choice_wins() -> void:
	var state: Node = _new_state()
	state.choose_evacuation_route(ResponseRecord.Route.ELEVATOR)
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	check_eq(state.evacuation_route, ResponseRecord.Route.ELEVATOR, "route")
	state.free()


func test_run_ends_once() -> void:
	var state: Node = _new_state()
	state.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	check_eq(state.run_outcome, ResponseRecord.Outcome.GAME_OVER_ELEVATOR, "outcome")
	state.free()


func test_response_record_snapshot() -> void:
	var state: Node = _new_state()
	state.set_took_cover_in_quake(true)
	state.set_gas_shut_off(true)
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	var record: ResponseRecord = state.get_response_record()
	check(record.took_cover and record.gas_shut_off and not record.breaker_shut_off, "flags")
	check_eq(record.route, ResponseRecord.Route.STAIRS, "route")
	check_eq(record.outcome, ResponseRecord.Outcome.GAME_CLEAR, "outcome")
	check(not record.urgent_evacuation, "nearby fire is not urgent")
	state.free()


func test_record_quake_cover() -> void:
	var state: Node = _new_state()
	state.record_quake_cover(3.5)
	state.record_quake_cover(9.0)
	check(state.took_cover_in_quake, "took cover")
	check_eq(state.quake_cover_time, 3.5, "only the first cover counts")
	check_eq(state.get_response_record().cover_time, 3.5, "record cover time")
	state.reset_run()
	check_eq(state.quake_cover_time, 0.0, "reset")
	state.free()


func test_reset_run_leaves_nothing_from_the_previous_run() -> void:
	var state: Node = _new_state()
	state.complete_bag_packing(ids(["power_bank", "guitar"]))
	state.set_took_cover_in_quake(true)
	state.set_gas_shut_off(true)
	state.set_breaker_shut_off(true)
	state.set_urgent_evacuation(true)
	state.choose_evacuation_route(ResponseRecord.Route.ELEVATOR)
	state.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	state.set_phase(GameStateScript.Phase.EVACUATION)
	var held: Array[String] = state.packed_items
	state.reset_run()
	check(state.packed_items.is_empty(), "packed items cleared")
	check_eq(held, ids(["power_bank", "guitar"]), "an old reference is not changed by the reset")
	check(not state.bag_packed, "bag_packed")
	check(not state.took_cover_in_quake, "took_cover_in_quake")
	check(not state.gas_shut_off, "gas_shut_off")
	check(not state.breaker_shut_off, "breaker_shut_off")
	check(not state.urgent_evacuation, "urgent_evacuation")
	check_eq(state.evacuation_route, ResponseRecord.Route.NONE, "evacuation_route")
	check_eq(state.run_outcome, ResponseRecord.Outcome.IN_PROGRESS, "run_outcome")
	check_eq(state.current_phase, GameStateScript.Phase.PREP, "phase back to PREP")
	var final_result: Scoring.FinalResult = Scoring.calculate_final(state.packed_items, state.get_response_record())
	check_eq(final_result.total, 0, "a fresh run scores 0")
	state.free()


func test_first_try_is_lost_by_a_time_slip_before_it() -> void:
	var state: Node = GameStateScript.new()
	check(state.gas_first_try and state.breaker_first_try and state.stairs_first_try, "a new run: all at the first try")
	# Gas shut off, breaker still on when the player leaves: the fire slip.
	state.set_gas_shut_off(true)
	state.rewind_to_mitigation()
	check(state.gas_first_try, "gas was done before the slip")
	check(not state.breaker_first_try, "breaker was not")
	check(state.stairs_first_try, "the stairs were not tried")
	state.set_breaker_shut_off(true)
	state.rewind_to_mitigation()
	check(not state.breaker_first_try, "doing it later does not bring the first try back")
	state.rewind_to_mitigation(true)
	check(not state.stairs_first_try, "the elevator slip")
	var record: ResponseRecord = state.get_response_record()
	check(record.gas_first_try and not record.breaker_first_try and not record.stairs_first_try, "the record carries it")
	state.reset_run()
	check(state.gas_first_try and state.breaker_first_try and state.stairs_first_try, "a new run starts clean")
	state.free()
