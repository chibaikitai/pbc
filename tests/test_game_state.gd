extends "res://tests/unit_test_base.gd"
## GameState run data (#21, #31). Autoloads are not loaded in --script mode, so
## each test makes its own GameState instance from the autoload script.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _new_state() -> Node:
	return GameStateScript.new()


func test_packed_items_are_copied() -> void:
	var state: Node = _new_state()
	var source: Array[String] = ids(["flashlight"])
	state.complete_bag_packing(source)
	source.append("guitar")
	check_eq(state.packed_items, ids(["flashlight"]), "packed_items after the caller changes its array")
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
	state.complete_bag_packing(ids(["flashlight", "guitar"]))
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
	check_eq(held, ids(["flashlight", "guitar"]), "an old reference is not changed by the reset")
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


func test_discover_item_records_once() -> void:
	var state: Node = _new_state()
	var changes: Array[int] = [0]
	state.state_changed.connect(func() -> void: changes[0] += 1)
	check(state.discover_item("flashlight"), "first find is recorded")
	check(not state.discover_item("flashlight"), "second find of the same item is ignored")
	check(state.discover_item("guitar"), "another item is recorded")
	check_eq(state.discovered_items, ids(["flashlight", "guitar"]), "found items, in order, once each")
	check(state.is_item_discovered("guitar"), "guitar found")
	check(not state.is_item_discovered("whistle"), "whistle not found")
	check_eq(changes[0], 2, "state_changed only for new finds")
	state.free()


func test_discover_item_rejects_unknown_id() -> void:
	var state: Node = _new_state()
	check(not state.discover_item("not_an_item"), "unknown ID")
	check(not state.discover_item(""), "empty ID")
	check(state.discovered_items.is_empty(), "nothing recorded")
	state.free()


func test_discovered_items_reset_on_new_run() -> void:
	var state: Node = _new_state()
	state.discover_item("water_500ml")
	state.reset_run()
	check(state.discovered_items.is_empty(), "reset clears found items")
	check(state.discover_item("water_500ml"), "can be found again in the new run")
	state.free()
