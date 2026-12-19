extends "res://tests/unit_test_base.gd"
## Screen 19, Emergency Stairs (#20): the texts and the recorded route.


func test_stairs_texts_are_english_and_name_the_crouch_key() -> void:
	for key: String in ["prompt.stairs.open", "prompt.stairs.close", "prompt.stairs.keep_low", "prompt.stairs.descending", "prompt.stairs.arrived"]:
		check(GameText.get_text(key) != "", "text exists: " + key)
	check(GameText.format("prompt.stairs.hint_crouch", ["C"]).contains("[C]"), "hint shows the crouch key")
	check_eq(GameText.format("prompt.stairs.floor", [3]), "3F", "floor label")


func test_stairs_choice_is_recorded_and_scores_the_safe_route() -> void:
	var state: Node = load("res://autoloads/game_state.gd").new()
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	# A second clear or a route change cannot overwrite the finished run.
	state.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	state.choose_evacuation_route(ResponseRecord.Route.ELEVATOR)
	var record: ResponseRecord = state.get_response_record()
	check_eq(record.route, ResponseRecord.Route.STAIRS, "route is stairs")
	check_eq(record.outcome, ResponseRecord.Outcome.GAME_CLEAR, "game clear")
	state.free()


func test_stairs_open_again_after_a_time_slip() -> void:
	# A finished descent keeps the stairs shut; the time slip must open them again.
	var stairs: EmergencyStairs = EmergencyStairs.new()
	stairs.is_finished = true
	stairs.is_descending = true
	stairs.reset_after_time_slip()
	check(not stairs.is_finished, "not finished any more")
	check(not stairs.is_descending, "not descending")
	stairs.free()
