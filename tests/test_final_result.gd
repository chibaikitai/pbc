extends "res://tests/unit_test_base.gd"
## Screen 20 review text (#21) and run reset (no data leaks into a new run).

const DebriefUIScript: GDScript = preload("res://scripts/ui/debrief_ui.gd")
const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _record(cover: bool, gas: bool, breaker: bool, route: ResponseRecord.Route, urgent: bool = false) -> ResponseRecord:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = cover
	record.gas_shut_off = gas
	record.breaker_shut_off = breaker
	record.route = route
	record.urgent_evacuation = urgent
	return record


func _paragraphs(record: ResponseRecord) -> PackedStringArray:
	return DebriefUIScript.build_review_paragraphs(Scoring.calculate_final(ids([]), record))


func test_every_review_key_used_by_scoring_has_text() -> void:
	for key: String in ["review_cover_done", "review_cover_missed", "review_gas_breaker_done",
			"review_gas_breaker_missed", "review_urgent", "review_stairs_done", "review_elevator_trap",
			"review_no_rush", "review_title_clear", "review_title_game_over", "review_preparation", "review_response",
			"review_overall", "review_learn", "review_play_again", "review_return_title"]:
		check(ScoreTexts.get_review(key) != "", "text for %s" % key)


func test_good_run_review_follows_actions() -> void:
	var p: PackedStringArray = _paragraphs(_record(true, true, true, ResponseRecord.Route.STAIRS))
	check_eq(p, PackedStringArray([
		ScoreTexts.get_review("review_cover_done"),
		ScoreTexts.get_review("review_no_rush"),
		ScoreTexts.get_review("review_gas_breaker_done"),
		ScoreTexts.get_review("review_stairs_done"),
	]), "good run paragraphs")


func test_missed_actions_review() -> void:
	var p: PackedStringArray = _paragraphs(_record(false, true, false, ResponseRecord.Route.ELEVATOR))
	check(p.has(ScoreTexts.get_review("review_cover_missed")), "cover missed")
	check(p.has(ScoreTexts.get_review("review_gas_breaker_missed")), "gas/breaker missed once only")
	check_eq(p.count(ScoreTexts.get_review("review_gas_breaker_missed")), 1, "no duplicate paragraph")
	check(p.has(ScoreTexts.get_review("review_elevator_trap")), "elevator")
	check(not p.has(ScoreTexts.get_review("review_cover_done")), "no praise for cover")


func test_urgent_review_explains_skipping() -> void:
	var p: PackedStringArray = _paragraphs(_record(true, false, false, ResponseRecord.Route.STAIRS, true))
	check(p.has(ScoreTexts.get_review("review_urgent")), "urgent text")
	check(not p.has(ScoreTexts.get_review("review_gas_breaker_missed")), "no gas/breaker blame when urgent")


func test_no_route_adds_no_route_text() -> void:
	var p: PackedStringArray = _paragraphs(_record(true, true, true, ResponseRecord.Route.NONE))
	check_eq(p.size(), 3, "cover, no rush, gas/breaker")


func test_review_includes_bag_feedback() -> void:
	var result: Scoring.FinalResult = Scoring.calculate_final(ids(["guitar"]), _record(true, true, true, ResponseRecord.Route.STAIRS))
	var text: String = DebriefUIScript.build_review_bbcode(result)
	check(text.contains(ScoreTexts.BAG_HEADING), "bag heading")
	check(text.contains(ScoreTexts.PACKED_PREFIX + ScoreTexts.get_item_feedback("guitar")), "trap line")


func test_details_has_every_section() -> void:
	var text: String = DebriefUIScript.build_details_bbcode()
	var keys: Dictionary[String, bool] = {}
	for section: Array in ScoreTexts.LEARN_MORE:
		check_eq(section.size(), 3, "section has key, title, body")
		var key: String = section[0]
		check(key.begins_with("learn_"), "key %s" % key)
		check(not keys.has(key), "unique key %s" % key)
		keys[key] = true
		check(text.contains(section[1]) and text.contains(section[2]), "details show %s" % key)
	check(ScoreTexts.LEARN_MORE.size() >= 8, "8 sections")


func test_new_run_starts_clean() -> void:
	var state: Node = GameStateScript.new()
	state.complete_bag_packing(ids(["water_500ml", "flashlight", "guitar"]))
	state.set_took_cover_in_quake(true)
	state.set_gas_shut_off(true)
	state.set_breaker_shut_off(true)
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	state.set_urgent_evacuation(true)
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	var before: Scoring.FinalResult = Scoring.calculate_final(state.packed_items, state.get_response_record())
	check(before.total > 0, "the first run scored")

	state.reset_run()
	var after: Scoring.FinalResult = Scoring.calculate_final(state.packed_items, state.get_response_record())
	check_eq(state.packed_items.size(), 0, "packed items cleared")
	check_eq(after.preparation.score, 0, "preparation reset")
	check_eq(after.response.score, 0, "response reset")
	check_eq(after.total, 0, "total reset")
	var record: ResponseRecord = state.get_response_record()
	check_eq(record.route, ResponseRecord.Route.NONE, "route reset")
	check_eq(record.outcome, ResponseRecord.Outcome.IN_PROGRESS, "outcome reset")
	check(not record.urgent_evacuation, "urgent reset")
	state.free()


func test_title_follows_outcome() -> void:
	check_eq(DebriefUIScript.title_key(ResponseRecord.Outcome.GAME_CLEAR), "review_title_clear", "clear title")
	check_eq(DebriefUIScript.title_key(ResponseRecord.Outcome.GAME_OVER_ELEVATOR), "review_title_game_over", "elevator title")
	check_eq(DebriefUIScript.title_key(ResponseRecord.Outcome.GAME_OVER_HAZARD), "review_title_game_over", "hazard title")


func test_reaching_the_exit_ends_the_run_as_game_clear() -> void:
	var state: Node = GameStateScript.new()
	state.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	check_eq(state.get_response_record().outcome, ResponseRecord.Outcome.GAME_CLEAR, "outcome recorded")
	state.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	check_eq(state.run_outcome, ResponseRecord.Outcome.GAME_CLEAR, "a finished run cannot change its outcome")
	state.free()


func test_review_shows_every_bag_line() -> void:
	# Screen 20 scrolls, so it lists every item line, unlike the capped Screen 07.
	var result: Scoring.FinalResult = Scoring.calculate_final(ids(["guitar", "water_2l", "glass_mug"]), _record(true, true, true, ResponseRecord.Route.STAIRS))
	var all_lines: PackedStringArray = PrepResultScreen.build_feedback_lines(result.preparation, false)
	var capped: PackedStringArray = PrepResultScreen.build_feedback_lines(result.preparation)
	check(all_lines.size() > capped.size(), "uncapped list is longer than Screen 07's")
	# 16 useful items with feedback (toilet_paper has none) + 3 traps + 1 summary line.
	check_eq(all_lines.size(), 16 + 3 + 1, "every line")
	var text: String = DebriefUIScript.build_review_bbcode(result)
	for line: String in all_lines:
		check(text.contains(line), "review shows: %s" % line.left(40))
