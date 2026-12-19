extends "res://tests/unit_test_base.gd"
## ScoreTexts and the Screen 07 feedback lines (#8).

const PrepResultScreenScript: GDScript = preload("res://scripts/ui/prep_result_screen.gd")


func test_every_item_but_toilet_paper_has_feedback() -> void:
	for id: String in ItemCatalog.all_ids():
		if id == "toilet_paper":
			check(not ScoreTexts.has_item_feedback(id), "toilet_paper has no feedback line (team decision)")
		elif ItemCatalog.SHELF_ITEM_IDS.has(id):
			check(not ScoreTexts.has_item_feedback(id), "%s has no feedback line yet (needs education review)" % id)
		else:
			check(ScoreTexts.get_item_feedback(id) != "", "feedback for %s" % id)


func test_no_feedback_for_unknown_ids() -> void:
	for id: String in ScoreTexts.ITEM_FEEDBACK.keys():
		check(ItemCatalog.has_item(id), "feedback key %s is an item ID" % id)
	check_eq(ScoreTexts.get_item_feedback("not_an_item"), "", "unknown ID")


func test_summary_keys_exist() -> void:
	for key: String in ["item_feedback.all_useful", "item_feedback.no_traps", "item_feedback.space_tip"]:
		check(ScoreTexts.get_summary(key) != "", "summary %s" % key)


func test_empty_bag_lists_left_out_items_first() -> void:
	var lines: PackedStringArray = PrepResultScreenScript.build_feedback_lines(Scoring.calculate_preparation(ids([])))
	check_eq(lines[0], ScoreTexts.get_summary("item_feedback.no_traps"), "no traps summary")
	check_eq(lines.size(), 1 + PrepResultScreenScript.MAX_ITEM_LINES, "summary + capped item lines")
	check_eq(lines[1], ScoreTexts.LEFT_OUT_PREFIX + ScoreTexts.get_item_feedback("water_500ml"), "most important item first")


func test_traps_are_shown_even_with_many_left_out() -> void:
	var result: Scoring.PreparationResult = Scoring.calculate_preparation(ids(["guitar", "water_2l"]))
	var lines: PackedStringArray = PrepResultScreenScript.build_feedback_lines(result)
	check_eq(lines[0], ScoreTexts.get_summary("item_feedback.space_tip"), "space tip when a trap is packed")
	check(lines.has(ScoreTexts.PACKED_PREFIX + ScoreTexts.get_item_feedback("guitar")), "guitar line")
	check(lines.has(ScoreTexts.PACKED_PREFIX + ScoreTexts.get_item_feedback("water_2l")), "water_2l line")
	check_eq(lines.size(), 1 + PrepResultScreenScript.MAX_ITEM_LINES, "capped")


func test_best_bag_praises_and_hides_priority_names() -> void:
	var best: Array[String] = ids(["water_500ml", "no_cook_food", "power_bank",
		"portable_toilet", "valuables", "first_aid", "regular_medication", "clothing",
		"aluminum_blanket", "raincoat", "heat_pack", "portable_radio", "work_gloves", "toiletries", "toilet_paper", "towel", "whistle", "pen_notebook"])
	var result: Scoring.PreparationResult = Scoring.calculate_preparation(best)
	check_eq(result.score, 100, "best bag scores 100")
	var lines: PackedStringArray = PrepResultScreenScript.build_feedback_lines(result)
	check_eq(lines[0], ScoreTexts.get_summary("item_feedback.all_useful"), "praise first")
	check_eq(lines[1], ScoreTexts.get_summary("item_feedback.no_traps"), "no traps")
	check_eq(lines.size(), 2, "two summaries and no missed items")
	var all_text: String = "\n".join(lines).to_upper()
	for word: String in ["TOP_PRIORITY", "SEMI_ESSENTIAL", "TRAP", "PRIORITY"]:
		check(not all_text.contains(word), "no priority name %s" % word)
