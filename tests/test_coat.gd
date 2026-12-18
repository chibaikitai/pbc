extends "res://tests/unit_test_base.gd"
## Clothes rack coat: GameState flag, response record and the review line.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _state() -> Node:
	return GameStateScript.new()


func test_put_on_coat_sets_flag_once() -> void:
	var state: Node = _state()
	var changes: Array[int] = [0]
	state.state_changed.connect(func() -> void: changes[0] += 1)
	check_eq(state.wore_coat, false, "starts without the coat")
	state.put_on_coat()
	state.put_on_coat()
	check_eq(state.wore_coat, true, "coat on")
	check_eq(changes[0], 1, "state_changed only once")
	state.free()


func test_new_run_takes_the_coat_off() -> void:
	var state: Node = _state()
	state.put_on_coat()
	state.reset_run()
	check_eq(state.wore_coat, false, "reset clears the coat")
	check_eq(state.get_response_record().wore_coat, false, "record follows the reset")
	state.free()


func test_record_carries_the_coat() -> void:
	var state: Node = _state()
	state.put_on_coat()
	check_eq(state.get_response_record().wore_coat, true, "record has the coat")
	state.free()


func test_coat_adds_a_review_line_and_no_points() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.route = ResponseRecord.Route.STAIRS
	var without: Scoring.ResponseResult = Scoring.calculate_response(record)
	record.wore_coat = true
	var with_coat: Scoring.ResponseResult = Scoring.calculate_response(record)
	check_eq(with_coat.score, without.score, "the coat gives no points")
	var keys: Array[String] = []
	for line: Scoring.ScoreLine in with_coat.lines:
		keys.append(line.reason_key)
	check("review_coat_on" in keys, "review line added")
	for line: Scoring.ScoreLine in without.lines:
		check(line.reason_key != "review_coat_on", "no coat line without the coat")


func test_coat_texts_exist() -> void:
	check(ScoreTexts.get_review("review_coat_on") != "", "review text")
	for key: String in ["prompt.coat.wear", "notice.coat.worn"]:
		check(GameText.has_text(key), "GameText " + key)
