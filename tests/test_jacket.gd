extends "res://tests/unit_test_base.gd"
## Clothes rack jacket: GameState flag, response record and the review line.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _state() -> Node:
	return GameStateScript.new()


func test_put_on_jacket_sets_flag_once() -> void:
	var state: Node = _state()
	var changes: Array[int] = [0]
	state.state_changed.connect(func() -> void: changes[0] += 1)
	check_eq(state.wore_jacket, false, "starts without the jacket")
	state.put_on_jacket()
	state.put_on_jacket()
	check_eq(state.wore_jacket, true, "jacket on")
	check_eq(changes[0], 1, "state_changed only once")
	state.free()


func test_new_run_takes_the_jacket_off() -> void:
	var state: Node = _state()
	state.put_on_jacket()
	state.reset_run()
	check_eq(state.wore_jacket, false, "reset clears the jacket")
	check_eq(state.get_response_record().wore_jacket, false, "record follows the reset")
	state.free()


func test_record_carries_the_jacket() -> void:
	var state: Node = _state()
	state.put_on_jacket()
	check_eq(state.get_response_record().wore_jacket, true, "record has the jacket")
	state.free()


func test_jacket_adds_a_review_line_and_no_points() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.route = ResponseRecord.Route.STAIRS
	var without: Scoring.ResponseResult = Scoring.calculate_response(record)
	record.wore_jacket = true
	var with_jacket: Scoring.ResponseResult = Scoring.calculate_response(record)
	check_eq(with_jacket.score, without.score, "the jacket gives no points")
	var keys: Array[String] = []
	for line: Scoring.ScoreLine in with_jacket.lines:
		keys.append(line.reason_key)
	check("review_jacket_on" in keys, "review line added")
	for line: Scoring.ScoreLine in without.lines:
		check(line.reason_key != "review_jacket_on", "no jacket line without the jacket")


func test_jacket_texts_exist() -> void:
	check(ScoreTexts.get_review("review_jacket_on") != "", "review text")
	for key: String in ["prompt.jacket.wear", "notice.jacket.worn"]:
		check(GameText.has_text(key), "GameText " + key)
