extends "res://tests/unit_test_base.gd"
## Key-word markup in subtitles and mission text (#185): KeywordText, GameText / ScreenTexts
## and KeywordLabel.


func test_strip_removes_only_the_tags() -> void:
	check_eq(KeywordText.strip("It seems an [kw]electrical leak[/kw] started the fire."),
			"It seems an electrical leak started the fire.", "tags removed")
	check_eq(KeywordText.strip("[E] Continue"), "[E] Continue", "key hints stay")
	check_eq(KeywordText.strip("no tags"), "no tags", "plain text unchanged")


func test_keywords_are_found_in_order() -> void:
	check_eq(KeywordText.keywords("an [kw]electrical leak[/kw] and a [kw]gas leak[/kw]"),
			["electrical leak", "gas leak"] as Array[String], "two key words")
	check_eq(KeywordText.keywords("nothing here"), [] as Array[String], "none")
	check(KeywordText.has_markup("a [kw]b[/kw]"), "has markup")
	check(not KeywordText.has_markup("[E] Start"), "a key hint is not markup")


func test_well_formed() -> void:
	check(KeywordText.is_well_formed("a [kw]b[/kw] c [kw]d[/kw]"), "two pairs")
	check(KeywordText.is_well_formed("plain"), "no tags")
	check(not KeywordText.is_well_formed("a [kw]b"), "not closed")
	check(not KeywordText.is_well_formed("a b[/kw]"), "not opened")
	check(not KeywordText.is_well_formed("[kw]a [kw]b[/kw][/kw]"), "nested")
	check(not KeywordText.is_well_formed("a [kw][/kw] b"), "empty")


func test_bbcode_escapes_other_brackets() -> void:
	check_eq(KeywordText.to_bbcode("[E] Take [kw]cover[/kw]"), "[lb]E] Take [kw]cover[/kw]", "only kw is markup")


func test_game_text_get_text_is_plain() -> void:
	for key: String in GameText.TEXT:
		var marked: String = GameText.get_marked(key)
		check(KeywordText.is_well_formed(marked), "%s tags are well formed" % key)
		check(not GameText.get_text(key).contains(KeywordText.OPEN), "%s get_text has no tags" % key)
		check(not KeywordText.strip(marked).contains("[/"), "%s has no other closing tag" % key)
	check_eq(GameText.get_marked("screen.home_fire.breaker"),
			"It seems an [kw]electrical leak[/kw] started the fire.", "marked text keeps the tags")
	check_eq(GameText.get_text("screen.home_fire.breaker"), "It seems an electrical leak started the fire.", "plain")


func test_causes_and_next_actions_are_marked() -> void:
	check_eq(KeywordText.keywords(GameText.get_marked("screen.home_fire.gas")), ["leaking gas"] as Array[String], "gas cause")
	check_eq(KeywordText.keywords(GameText.get_marked("screen.home_fire.both")),
			["electrical leak", "gas leak"] as Array[String], "both causes")
	check_eq(KeywordText.keywords(GameText.get_marked("screen.elevator_slip")), ["elevator"] as Array[String], "elevator")
	check_eq(KeywordText.keywords(GameText.get_marked("mission.objective.2_no_elevator")), ["stairs"] as Array[String], "stairs")
	check(KeywordText.keywords(str(ScreenTexts.PROFILE_MISSIONS[&"QUAKE"])).has("Take cover"), "take cover")


func test_few_key_words_per_line() -> void:
	var texts: Array[String] = []
	for key: String in GameText.TEXT:
		texts.append(GameText.get_marked(key))
	for key: StringName in ScreenTexts.MESSAGES:
		texts.append(ScreenTexts.get_marked_body(key))
		texts.append(str(ScreenTexts.get_style(key).get("goal", "")))
	for value: Variant in ScreenTexts.PROFILE_MISSIONS.values() + ScreenTexts.PROFILE_LEAK_MISSIONS.values():
		texts.append(str(value))
	for text: String in texts:
		check(KeywordText.is_well_formed(text), "well formed: %s" % text)
		for line: String in text.split("\n"):
			check(KeywordText.keywords(line).size() <= 2, "at most two key words: %s" % line)
		for i: int in text.length():
			check(text.unicode_at(i) < 128, "ASCII only: %s" % text)


func test_screen_texts_plain_and_marked() -> void:
	check_eq(ScreenTexts.get_goal(&"mission2_intro"), "Get out of the building.", "plain goal")
	check_eq(str(ScreenTexts.get_style(&"mission2_intro")["goal"]), "[kw]Get out[/kw] of the building.", "marked goal")
	check(not ScreenTexts.get_body(&"mission2_intro").contains(KeywordText.OPEN), "plain body")
	check(ScreenTexts.get_marked_body(&"mission2_intro").contains("[kw]second disaster[/kw]"), "marked body")


func test_keyword_label_shows_plain_text_and_keeps_key_hints() -> void:
	var label: KeywordLabel = KeywordLabel.new()
	label.set_marked_text("[E] Take [kw]cover[/kw] now")
	check_eq(label.get_parsed_text(), "[E] Take cover now", "what the player reads")
	check_eq(label.get_plain_text(), "[E] Take cover now", "plain text")
	check_eq(label.get_keywords(), ["cover"] as Array[String], "key words")
	check_eq(label.get_total_character_count(), 18, "visible_characters counts letters, not tags")
	check(label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "ignores the mouse (Pointer Lock)")
	check(label.fit_content and not label.scroll_active, "sizes to its text like a Label")
	label.free()
