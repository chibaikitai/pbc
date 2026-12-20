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
	var keys: Dictionary[String, bool] = {}
	for section: Array in ScoreTexts.LEARN_MORE:
		check_eq(section.size(), 3, "section has key, title, body")
		var key: String = section[0]
		check(key.begins_with("learn_"), "key %s" % key)
		check(not keys.has(key), "unique key %s" % key)
		keys[key] = true
		check(section[1] != "" and section[2] != "", "section %s has title and text" % key)
	check(ScoreTexts.LEARN_MORE.size() >= 8, "8 sections")


func test_new_run_starts_clean() -> void:
	var state: Node = GameStateScript.new()
	state.complete_bag_packing(ids(["water_500ml", "power_bank", "guitar"]))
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
	# 17 useful items with feedback (toilet_paper has none) + 3 traps + 1 summary line.
	check_eq(all_lines.size(), 17 + 3 + 1, "every line")
	var text: String = DebriefUIScript.build_review_bbcode(result)
	for line: String in all_lines:
		check(text.contains(line), "review shows: %s" % line.left(40))


func test_time_format() -> void:
	check_eq(DebriefUIScript.format_time(272.9), "Time: 4:32", "minutes and seconds, rounded down")
	check_eq(DebriefUIScript.format_time(5.0), "Time: 0:05", "seconds padded")
	check_eq(DebriefUIScript.format_time(4503.0), "Time: 75:03", "past an hour")
	check_eq(DebriefUIScript.format_time(-3.0), "Time: 0:00", "never negative")


func test_points_format() -> void:
	check_eq(DebriefUIScript.format_points(30), "+30", "gain")
	check_eq(DebriefUIScript.format_points(-5), "-5", "loss")
	check_eq(DebriefUIScript.format_points(0), "0", "none")


func test_score_details_list_items_and_actions() -> void:
	var result: Scoring.FinalResult = Scoring.calculate_final(ids(["guitar", "water_500ml"]),
			_record(true, true, false, ResponseRecord.Route.STAIRS))
	var lines: PackedStringArray = DebriefUIScript.build_detail_lines(result)
	var water: String = ItemCatalog.get_item("water_500ml").display_name
	var guitar: String = ItemCatalog.get_item("guitar").display_name
	check_eq(lines, PackedStringArray([
		"+30: Took cover",
		"+15: Shut off the gas",
		"0: Left the breaker on",
		"+15: Used the stairs",
		"+10: %s" % water,
		"-5: %s" % guitar,
	]), "actions, then items (gains, then losses)")
	for line: String in lines:
		for i: int in line.length():
			check(line.unicode_at(i) < 128, "ASCII only: %s" % line)


func test_score_details_skip_unscored_items() -> void:
	var record: ResponseRecord = _record(false, false, false, ResponseRecord.Route.ELEVATOR)
	record.wore_coat = true
	var result: Scoring.FinalResult = Scoring.calculate_final(ids([]), record)
	var lines: PackedStringArray = DebriefUIScript.build_detail_lines(result)
	check_eq(lines, PackedStringArray([
		"0: Did not take cover",
		"0: Left the gas on",
		"0: Left the breaker on",
		"0: Did not use the stairs",
		"0: Put on a coat",
	]), "left-out items (0 points) are not listed; the coat is, with 0 points")


func test_score_details_urgent_lines() -> void:
	var result: Scoring.FinalResult = Scoring.calculate_final(ids([]),
			_record(true, false, false, ResponseRecord.Route.STAIRS, true))
	var lines: PackedStringArray = DebriefUIScript.build_detail_lines(result)
	check(lines.has("+15: %s" % ScoreTexts.get_detail_label("gas.urgent")), "urgent gas")
	check(lines.has("+15: %s" % ScoreTexts.get_detail_label("breaker.urgent")), "urgent breaker")


func test_score_details_add_up_to_response_score() -> void:
	var result: Scoring.FinalResult = Scoring.calculate_final(ids([]),
			_record(true, true, true, ResponseRecord.Route.STAIRS))
	var total: int = 0
	for line: Scoring.ScoreLine in result.response.lines:
		if DebriefUIScript.response_detail_text(line) != "":
			total += line.points
	check_eq(total, result.response.score, "listed lines explain the whole Response Score")


func _cards(packed: Array, record: ResponseRecord) -> Array[DebriefUIScript.DetailCard]:
	return DebriefUIScript.build_cards(Scoring.calculate_final(ids(packed), record))


func test_cards_list_preparation_before_response() -> void:
	var cards: Array[DebriefUIScript.DetailCard] = _cards(["water_500ml", "guitar"], _record(true, true, true, ResponseRecord.Route.STAIRS))
	var seen_response: bool = false
	for card: DebriefUIScript.DetailCard in cards:
		if card.section == DebriefUIScript.Section.RESPONSE:
			seen_response = true
		else:
			check(not seen_response, "Preparation card after a Response card: %s" % card.title)
	check_eq(cards[0].section, DebriefUIScript.Section.PREPARATION, "starts with Preparation")
	check_eq(cards[cards.size() - 1].section, DebriefUIScript.Section.RESPONSE, "ends with Response")


func test_cards_explain_each_choice() -> void:
	var cards: Array[DebriefUIScript.DetailCard] = _cards(["guitar", "water_500ml"], _record(true, false, false, ResponseRecord.Route.STAIRS))
	var by_title: Dictionary[String, DebriefUIScript.DetailCard] = {}
	for card: DebriefUIScript.DetailCard in cards:
		by_title[card.title] = card
	var guitar: DebriefUIScript.DetailCard = by_title[ItemCatalog.get_item("guitar").display_name]
	check_eq(guitar.points, -5, "trap costs points")
	check_eq(guitar.explanation, ScoreTexts.get_item_feedback("guitar"), "trap note")
	var cover: DebriefUIScript.DetailCard = by_title["Took cover"]
	check(cover.explanation.contains(ScoreTexts.get_review("review_cover_done")), "cover note")
	check(cover.explanation.contains(ScoreTexts.get_review("review_no_rush")), "no rush belongs to taking cover")
	check_eq(by_title["Left the gas on"].explanation, ScoreTexts.get_review("review_gas_breaker_missed"), "gas note")
	var left_out: DebriefUIScript.DetailCard = by_title[ItemCatalog.get_item("power_bank").display_name]
	check(left_out.left_out and not left_out.has_points, "a useful item left out has a dimmed card without points")
	check_eq(left_out.heading, ScoreTexts.DETAIL_LEFT_OUT_FORMAT % left_out.title, "the heading says it was left out")
	check_eq(left_out.points, 0, "left out gives no points")


func test_bag_card_comes_first_without_points() -> void:
	var empty: Array[DebriefUIScript.DetailCard] = _cards([], _record(true, true, true, ResponseRecord.Route.STAIRS))
	check_eq(empty[0].title, ScoreTexts.BAG_HEADING, "bag card")
	check(not empty[0].has_points, "no points on the bag card")
	check(empty[0].explanation.contains(ScoreTexts.DETAIL_NO_ITEMS), "empty bag note")
	var trap: Array[DebriefUIScript.DetailCard] = _cards(["guitar"], _record(true, true, true, ResponseRecord.Route.STAIRS))
	check(trap[0].explanation.contains(ScoreTexts.get_summary("item_feedback.space_tip")), "space tip with a trap")


func test_cards_are_plain_ascii() -> void:
	var cards: Array[DebriefUIScript.DetailCard] = _cards(["guitar", "water_500ml", "power_bank"], _record(false, false, false, ResponseRecord.Route.ELEVATOR))
	for card: DebriefUIScript.DetailCard in cards:
		for text: String in [card.title, card.explanation]:
			for i: int in text.length():
				check(text.unicode_at(i) < 128, "ASCII only: %s" % text.left(30))


func test_cards_show_late_actions_with_0_points_and_the_clear_time() -> void:
	var record: ResponseRecord = _record(true, true, true, ResponseRecord.Route.STAIRS)
	record.gas_first_try = false
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	record.clear_seconds = 300.0
	var by_title: Dictionary[String, DebriefUIScript.DetailCard] = {}
	for card: DebriefUIScript.DetailCard in DebriefUIScript.build_cards(Scoring.calculate_final(ids([]), record)):
		by_title[card.title] = card
	check_eq(by_title["Shut off the gas"].points, 0, "late gas: the card is there, 0 points")
	check_eq(by_title["Shut off the gas"].explanation, ScoreTexts.get_review("review_late_gas_breaker"), "late text")
	check_eq(by_title["Turned off the breaker"].points, 15, "breaker at the first try")
	check_eq(by_title["Clear time"].points, 25, "fast clear")
	check(not by_title.has("Time slips"), "no card for the time slips themselves")


func _explanation_texts() -> Array[String]:
	var texts: Array[String] = []
	for key: String in ["review_cover_done", "review_cover_missed", "review_no_rush", "review_gas_breaker_done",
			"review_gas_breaker_missed", "review_urgent", "review_stairs_done", "review_elevator_trap",
			"review_coat_on", "review_late_gas_breaker", "review_late_stairs", "review_time",
			"review_shoes_on", "review_glass_cut"]:
		texts.append(ScoreTexts.get_review(key))
	texts.append_array(ScoreTexts.ITEM_FEEDBACK.values())
	return texts


func test_every_explanation_has_a_keyword() -> void:
	for text: String in _explanation_texts():
		check(DebriefUIScript.mark_keywords(text).contains(KeywordText.OPEN), "keyword in: %s" % text.left(40))


func test_every_key_phrase_is_used() -> void:
	var texts: Array[String] = _explanation_texts()
	for phrase: String in ScoreTexts.KEY_PHRASES:
		var used: bool = false
		for text: String in texts:
			if text.to_lower().contains(phrase.to_lower()):
				used = true
				break
		check(used, "key phrase is in no text: %s" % phrase)


func test_mark_keywords_keeps_the_text_and_marks_phrases() -> void:
	var text: String = "You can Get Under a strong table. Do not run outside."
	var marked: String = DebriefUIScript.mark_keywords(text)
	check(marked.contains("[kw]Get Under a strong table[/kw]"), "case-insensitive, original case kept")
	check(marked.contains("[kw]Do not run outside[/kw]"), "second phrase")
	check(KeywordText.is_well_formed(marked), "well formed")
	check_eq(KeywordText.strip(marked), text, "only the markup is added")
	check_eq(DebriefUIScript.mark_keywords("No key words here."), "No key words here.", "nothing to mark")
	var ranges: Array[Vector2i] = DebriefUIScript.keyword_ranges(text)
	check_eq(ranges.size(), 2, "two keywords")
	check_eq(text.substr(ranges[0].x, ranges[0].y - ranges[0].x), "Get Under a strong table", "the range is the phrase")


func test_score_details_show_the_glass_penalty_and_the_shoes_bonus() -> void:
	var record: ResponseRecord = _record(true, true, true, ResponseRecord.Route.STAIRS)
	record.stepped_on_glass = true
	record.wore_shoes = true
	var lines: PackedStringArray = DebriefUIScript.build_detail_lines(Scoring.calculate_final(ids([]), record))
	check(lines.has("+5: Put your shoes back on"), "shoes bonus line")
	check(lines.has("-5: Stepped on broken glass"), "glass penalty line")
	var result: Scoring.FinalResult = Scoring.calculate_final(ids([]), record)
	var total: int = 0
	for line: Scoring.ScoreLine in result.response.lines:
		if DebriefUIScript.response_detail_text(line) != "":
			total += line.points
	check_eq(clampi(total, 0, 100), result.response.score, "listed lines explain the score")
