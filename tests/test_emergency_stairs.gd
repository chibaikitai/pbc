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


func test_reading_time_rule() -> void:
	check_eq(EmergencyStairs.reading_seconds("1F"), EmergencyStairs.READ_MIN_SECONDS, "short line gets the minimum")
	var long_line: String = "x".repeat(100)
	check(absf(EmergencyStairs.reading_seconds(long_line) - 100.0 * EmergencyStairs.READ_SECONDS_PER_CHAR) < 0.001, "long line: per character")


func test_descent_lines_stay_long_enough_to_read() -> void:
	# #158: the line on the way down is on screen at least its reading time.
	var stairs: EmergencyStairs = EmergencyStairs.new()
	var line: String = GameText.get_text("prompt.stairs.descending")
	check(stairs.descending_line_seconds() >= EmergencyStairs.reading_seconds(line), "descending line readable")
	check(EmergencyStairs.reading_seconds(line) >= EmergencyStairs.READ_MIN_SECONDS, "at least the minimum")
	# The floor count itself already covers the reading time, so no extra wait in the dark.
	var planned: float = stairs.fade_out_seconds + float(stairs.floors.size()) * stairs.floor_seconds
	check(planned >= EmergencyStairs.reading_seconds(line), "floor count covers the line")
	for key: String in ["prompt.stairs.descending", "prompt.stairs.arrived"]:
		var text: String = GameText.get_text(key)
		check(text.length() <= 60, "short line: " + key)
		check(text.to_ascii_buffer().get_string_from_ascii() == text, "ASCII: " + key)
	stairs.free()


func test_ground_floor_wait_is_short() -> void:
	# #157: control comes back right after the fade-in; the arrival line stays while walking.
	var stairs: EmergencyStairs = EmergencyStairs.new()
	check(stairs.ground_floor_wait_seconds() <= 1.0, "player moves within a second on 1F")
	var whole: float = stairs.descending_line_seconds() + stairs.ground_floor_wait_seconds()
	check(whole <= 4.5, "whole descent stays short: %.2f s" % whole)
	stairs.free()
