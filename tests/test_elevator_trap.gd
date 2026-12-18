extends "res://tests/unit_test_base.gd"
## Screen 18, Elevator Trap / Game Over (#19): the text and the recorded outcome.


func test_game_over_text_is_exact_and_english() -> void:
	check(ScreenTexts.has_message(&"elevator_trap"), "message exists")
	check_eq(ScreenTexts.get_title(&"elevator_trap"), "GAME OVER", "title")
	check_eq(ScreenTexts.get_style(&"elevator_trap")["heading"], "TRAPPED IN ELEVATOR!", "heading")
	check(ScreenTexts.get_body(&"elevator_trap") != "", "body is not empty")
	check_eq(ScreenTexts.get_prompt_key(&"elevator_trap"), "screen.results_prompt", "prompt key")
	check(GameText.format("screen.results_prompt", ["E"]).contains("E"), "prompt shows the key")


func test_elevator_choice_ends_the_run_and_cannot_be_overwritten() -> void:
	var state: Node = load("res://autoloads/game_state.gd").new()
	state.choose_evacuation_route(ResponseRecord.Route.ELEVATOR)
	state.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	# Game Over is terminal: a later clear or route change is ignored.
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	var record: ResponseRecord = state.get_response_record()
	check_eq(record.outcome, ResponseRecord.Outcome.GAME_OVER_ELEVATOR, "outcome kept")
	check_eq(record.route, ResponseRecord.Route.ELEVATOR, "route kept")
	state.free()
