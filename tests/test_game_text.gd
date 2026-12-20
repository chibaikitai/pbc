extends "res://tests/unit_test_base.gd"
## GameText, the central text table (#33).

## The exact strings the scripts showed before #33. Moving text into GameText must not
## change what the player sees.
const BEFORE_33: Dictionary[String, String] = {
	"objective.quake_in_cover": "Stay under cover until the shaking stops!",
	"prompt.bag.pack": "[E] Pack Emergency Bag",
	"prompt.bag.repack": "[E] Repack Emergency Bag",
	"prompt.door.open": "[E] Open Door",
	"prompt.door.close": "[E] Close Door",
	"prompt.door.evacuate": "[E] Evacuate Apartment",
	"prompt.door.prep_first": "[Door] Complete preparation first",
	"prompt.door.no_exit_quake": "[Door] Take cover! Do not exit during quake",
	"prompt.sliding_door.open": "[E] Open Sliding Door",
	"prompt.sliding_door.close": "[E] Close Sliding Door",
	"prompt.switch.no_power": "[Switch] No Power",
	"prompt.autolock.unlock": "[E] Unlock Autolock (Room 601 Key)",
	"prompt.autolock.open_exit": "[E] Open Autolock Door (Exit)",
	"prompt.autolock.door_open": "[Autolock] Door Open",
	"prompt.elevator.seismic_stop": "[Elevator] Seismic Stop Active",
	"prompt.elevator.open_doors_button": "[E] Open Elevator (< >)",
	"prompt.elevator.close_doors_button": "[E] Close Elevator (> <)",
	"prompt.elevator.floor_lobby": "1F (Autolock Lobby)",
	"prompt.elevator.open": "[E] Open Elevator",
	"prompt.elevator.close": "[E] Close Elevator",
	"prompt.elevator.call": "[E] Call Elevator",
	"sign.autolock.lcd_idle": "AUTOLOCK\nKEY / PIN",
	"sign.autolock.lcd_unlocked": "601 OK\nUNLOCKED",
	"sign.autolock.status_locked": "AUTOLOCK",
	"sign.autolock.status_unlocked": "UNLOCKED",
	"screen.guide.move": "Move (forward / left / back / right)",
	"screen.guide.interact": "Interact / Continue",
	"screen.guide.crouch": "Crouch (hold)",
	"screen.guide.profile": "Profile",
	"screen.guide.bag": "Bag",
	"screen.guide.guide": "How to Play",
}

const GROUPS: Array[String] = ["objective", "mission", "prompt", "sign", "screen", "notice", "phone", "debrief", "edu"]


func test_text_is_unchanged() -> void:
	for key: String in BEFORE_33:
		check_eq(GameText.get_text(key), BEFORE_33[key], key)


func test_quake_instruction() -> void:
	# Changed on purpose after #33: the player is told to get under the desk.
	check_eq(GameText.get_text("objective.quake_take_cover"), "EARTHQUAKE! Protect yourself!", "quake instruction")


func test_quake_has_no_crouch_hint() -> void:
	check(not GameText.has_text("objective.quake_crouch_hint"), "no crouch hint under the quake banner")


func test_quake_leave_bed_hint() -> void:
	check_eq(GameText.format("objective.quake_leave_bed_hint", ["E"]), "[E] Get out of bed", "leave bed hint")


func test_formatted_text_is_unchanged() -> void:
	check_eq(GameText.format("screen.continue_prompt", ["E"]), "[E] Continue", "continue")
	check_eq(GameText.format("screen.close_hint", ["B"]), "Press [B] again to close", "close hint")
	check_eq(GameText.format("screen.shortcut_bar", ["P", "B", "G", "M", "Up"]), "[P] Profile    [B] Bag    [G] Guide    [M] Mission    [Up] Phone", "shortcut bar")
	check_eq(GameText.format("screen.shortcut_bar_no_bag", ["P", "G", "M", "Up"]), "[P] Profile    [G] Guide    [M] Mission    [Up] Phone", "shortcut bar without bag")
	check_eq(GameText.format("prompt.switch.turn_on", ["Ceiling Light"]), "[E] Turn On Ceiling Light", "switch on")
	check_eq(GameText.format("prompt.switch.turn_off", ["Ceiling Light"]), "[E] Turn Off Ceiling Light", "switch off")
	check_eq(GameText.format("prompt.elevator.moving", [3]), "[Elevator] Moving... (3F)", "moving")
	check_eq(GameText.format("prompt.elevator.current_floor", [6]), "[6F] Current Floor", "current floor")
	check_eq(GameText.format("prompt.elevator.floor_apartment", [6]), "6F (Apartment)", "apartment floor")
	check_eq(GameText.format("prompt.elevator.go_to", ["1F (Autolock Lobby)"]), "[E] Go to 1F (Autolock Lobby)", "go to")
	check_eq(GameText.format("prompt.elevator.call_to", [6]), "[E] Call Elevator to 6F", "call to")
	check_eq(GameText.format("prompt.microwave.stop_remaining", ["[E] Stop Microwave", 5]), "[E] Stop Microwave (5 s)", "microwave timer")
	check_eq(GameText.format("screen.bag.cell_count", [12, 40]), "BACKPACK  12 / 40 CELLS", "bag cell count")
	check_eq(GameText.get_text("screen.gas.rotate_guide"), "Rotate!!!", "valve rotation guide label")
	check_eq(GameText.format("notice.bag.added", ["Towel"]), "Towel\nAdded to the bag", "item added to the bag")
	check_eq(GameText.get_text("notice.item.one_book_only"), "Only one book fits in the bag", "one book only")
	check_eq(GameText.get_text("screen.minigame.completed"), "MISSION COMPLETED", "minigame completed")

## Chat App text (the friend's message on the way home): the two format strings and the objective.
func test_chat_app_text() -> void:
	check_eq(GameText.format("phone.chat.typing", ["Yuki"]), "Yuki is typing...", "typing line")
	check_eq(GameText.format("phone.chat.banner_title", ["Yuki"]), "New message from Yuki", "banner title")
	check_eq(GameText.get_text("objective.pack_bag"), "Pack your emergency bag", "pack the bag objective")
	check_eq(GameText.get_text("phone.app.chat"), "Chat App", "app name")

func test_bag_finish_confirm() -> void:
	check_eq(GameText.get_text("screen.bag.confirm_question"), "Are you sure?", "bag finish confirm question")
	check_eq(GameText.get_text("screen.bag.confirm_yes"), "Yes [E]", "bag finish confirm yes")
	check_eq(GameText.get_text("screen.bag.confirm_no"), "No [Esc]", "bag finish confirm no")


func test_put_in_bag_hint() -> void:
	check_eq(GameText.get_text("prompt.item.put_in_bag"), "[T] Put in Bag", "put in bag hint")

func test_shoes_and_glass_text() -> void:
	check_eq(GameText.get_text("prompt.shoes.wear"), "[E] Put On Shoes", "shoes prompt")
	check_eq(GameText.get_text("notice.shoes.off"), "You took off your shoes.", "shoes off notice")
	check_eq(GameText.get_text("notice.shoes.on"), "You put on your shoes.", "shoes on notice")
	check(GameText.has_text("notice.glass.cut"), "glass notice exists")


func test_missing_key_is_visible() -> void:
	check(not GameText.has_text("prompt.no_such_key"), "key is missing")
	check_eq(GameText.get_text("prompt.no_such_key"), "[[prompt.no_such_key]]", "get_text marker")
	check_eq(GameText.format("prompt.no_such_key", [1]), "[[prompt.no_such_key]]", "format marker")


func test_keys_are_grouped() -> void:
	for key: String in GameText.TEXT:
		var parts: PackedStringArray = key.split(".")
		check(parts.size() >= 2, "%s has a group" % key)
		check(GROUPS.has(parts[0]), "%s uses a documented group" % key)
		check(key == key.to_lower() and not key.contains(" "), "%s is lower case with no spaces" % key)
		check(GameText.TEXT[key] != "", "%s has text" % key)


## The Japanese table (GameTextJa) only has keys the English table has, and each text keeps the
## same %s / %d slots (in order) and the same number of [kw] tags, so format() cannot fail.
func test_japanese_table_matches_english() -> void:
	var slots := RegEx.create_from_string("%[sd]")
	for key: String in GameTextJa.TEXT:
		check(GameText.TEXT.has(key), "ja key exists in English: %s" % key)
		if not GameText.TEXT.has(key):
			continue
		var en: String = GameText.TEXT[key]
		var ja: String = GameTextJa.TEXT[key]
		var en_slots: Array[String] = []
		var ja_slots: Array[String] = []
		for m in slots.search_all(en):
			en_slots.append(m.get_string())
		for m in slots.search_all(ja):
			ja_slots.append(m.get_string())
		check_eq(ja_slots, en_slots, "slots of %s" % key)
		check_eq(ja.count("[kw]"), en.count("[kw]"), "[kw] of %s" % key)
		check_eq(ja.count("[/kw]"), en.count("[/kw]"), "[/kw] of %s" % key)


func test_language_switch_and_fallback() -> void:
	GameText.set_language("ja", false)
	check_eq(GameText.get_text("prompt.bed.wake"), "[E] 起きる", "Japanese text")
	check_eq(GameText.format("objective.quake_leave_bed_hint", ["E"]), "[E] ベッドから出る", "Japanese format")
	check_eq(GameText.next_language(), "en", "next language from ja")
	# A key with no Japanese text shows the English one, not [[key]].
	check(not GameTextJa.TEXT.has("phone.clips.ramen.user"), "key kept English")
	check_eq(GameText.get_text("phone.clips.ramen.user"), "noodle.nomad", "English fallback")
	GameText.set_language("en", false)
	check_eq(GameText.get_text("prompt.bed.wake"), "[E] Get Up", "English text")
	check_eq(GameText.next_language(), "ja", "next language from en")
	GameText.set_language("fr", false)
	check_eq(GameText.language(), "en", "an unknown language is ignored")


## Every Japanese character is in the Japanese font (a missing one would draw as an empty box).
func test_japanese_font_has_every_character() -> void:
	var missing: Dictionary = {}
	for key: String in GameTextJa.TEXT:
		for ch in GameTextJa.TEXT[key]:
			if ch.unicode_at(0) > 127 and not GameText.JA_FONT.has_char(ch.unicode_at(0)):
				missing[ch] = key
	check_eq(missing, {}, "characters missing from the Japanese font")


## ScreenTextsJa: only keys and fields ScreenTexts has, and the same number of [kw] tags.
func test_japanese_screen_texts_match_english() -> void:
	for key: StringName in ScreenTextsJa.MESSAGES:
		check(ScreenTexts.has_message(key), "message exists: %s" % key)
		var ja: Dictionary = ScreenTextsJa.MESSAGES[key]
		var en: Dictionary = ScreenTexts.MESSAGES.get(key, {})
		for field: String in ja:
			check(en.has(field) and field in ["label", "title", "heading", "body", "goal"], "field %s of %s" % [field, key])
			if en.has(field):
				check_eq(str(ja[field]).count("[kw]"), str(en[field]).count("[kw]"), "[kw] of %s.%s" % [key, field])
	for key: StringName in ScreenTexts.MESSAGES:
		check(ScreenTextsJa.MESSAGES.has(key), "Japanese text for message %s" % key)
	check_eq(ScreenTextsJa.PROFILE.keys(), ScreenTexts.PROFILE.keys(), "profile fields")
	check_eq(ScreenTextsJa.PROFILE_MISSIONS.keys(), ScreenTexts.PROFILE_MISSIONS.keys(), "profile missions")
	check_eq(ScreenTextsJa.PROFILE_LEAK_MISSIONS.keys(), ScreenTexts.PROFILE_LEAK_MISSIONS.keys(), "leak missions")
	for key: StringName in ScreenTexts.PROFILE_MISSIONS:
		check_eq(str(ScreenTextsJa.PROFILE_MISSIONS[key]).count("[kw]"), str(ScreenTexts.PROFILE_MISSIONS[key]).count("[kw]"), "[kw] of %s" % key)
	for key: StringName in ScreenTexts.PROFILE_LEAK_MISSIONS:
		check_eq(str(ScreenTextsJa.PROFILE_LEAK_MISSIONS[key]).count("[kw]"), str(ScreenTexts.PROFILE_LEAK_MISSIONS[key]).count("[kw]"), "[kw] of %s" % key)


func test_screen_texts_switch_language() -> void:
	GameText.set_language("ja", false)
	check_eq(ScreenTexts.get_title(&"mission1_intro"), "家に帰る", "Japanese title")
	check_eq(ScreenTexts.get_label(&"mission1_intro"), "ミッション1-1", "Japanese label")
	check_eq(ScreenTexts.get_goal(&"mission1_intro"), "自宅へ向かおう(601号室、6階)。", "goal has no tags")
	check_eq(ScreenTexts.get_style(&"elevator_trap")["heading"], "エレベーターに閉じ込められた!", "Japanese heading")
	check_eq(ScreenTexts.get_style(&"elevator_trap")["title_size"], 120, "look stays")
	check_eq(ScreenTexts.profile("title"), "プロフィール", "profile title")
	check(ScreenTexts.profile_mission(&"PREP").begins_with("ミッション1"), "profile mission")
	check(ScreenTexts.leak_mission(&"GAS").begins_with("ミッション2+"), "leak mission")
	check_eq(ScreenTexts.guide_title(), "遊び方", "guide title")
	GameText.set_language("en", false)
	check_eq(ScreenTexts.get_title(&"mission1_intro"), "Go Home", "English title")
	check_eq(ScreenTexts.profile("title"), "Profile", "English profile title")
	check_eq(ScreenTexts.guide_title(), "How to Play", "English guide title")


func test_japanese_screen_texts_font_has_every_character() -> void:
	var missing: Dictionary = {}
	var texts: Array[String] = []
	for key: StringName in ScreenTextsJa.MESSAGES:
		for value: Variant in ScreenTextsJa.MESSAGES[key].values():
			texts.append(str(value))
	for table: Dictionary in [ScreenTextsJa.PROFILE, ScreenTextsJa.PROFILE_MISSIONS, ScreenTextsJa.PROFILE_LEAK_MISSIONS]:
		for value: Variant in table.values():
			texts.append(str(value))
	texts.append(ScreenTextsJa.GUIDE_TITLE + ScreenTextsJa.GUIDE_MOUSE_NOTE)
	for text: String in texts:
		for ch in text:
			if ch.unicode_at(0) > 127 and not GameText.JA_FONT.has_char(ch.unicode_at(0)):
				missing[ch] = text.left(12)
	check_eq(missing, {}, "characters missing from the Japanese font")


## ScoreTextsJa: same keys as ScoreTexts, the key phrases occur, every text has one, and the
## characters are in the font.
func test_japanese_score_texts() -> void:
	var texts: Array[String] = []
	for id: String in ScoreTextsJa.ITEM_FEEDBACK:
		check(ScoreTexts.ITEM_FEEDBACK.has(id), "item exists: %s" % id)
		texts.append(ScoreTextsJa.ITEM_FEEDBACK[id])
	for id: String in ScoreTexts.ITEM_FEEDBACK:
		check(ScoreTextsJa.ITEM_FEEDBACK.has(id), "Japanese feedback for %s" % id)
	for key: String in ScoreTexts.SUMMARY:
		check(ScoreTextsJa.SUMMARY.has(key), "Japanese summary %s" % key)
	for key: String in ScoreTextsJa.REVIEW:
		check(ScoreTexts.REVIEW.has(key), "review exists: %s" % key)
	for key: String in ScoreTexts.REVIEW:
		check(ScoreTextsJa.REVIEW.has(key), "Japanese review %s" % key)
	for key: String in ScoreTexts.DETAIL_LABELS:
		check(ScoreTextsJa.DETAIL_LABELS.has(key), "Japanese label %s" % key)
	for name: String in ScoreTextsJa.STRINGS:
		check((load("res://assets/data/score_texts.gd") as GDScript).get_script_constant_map().has(name), "constant exists: %s" % name)
	check_eq(ScoreTextsJa.LEARN_MORE.size(), ScoreTexts.LEARN_MORE.size(), "learn more sections")
	for i in ScoreTexts.LEARN_MORE.size():
		check_eq(ScoreTextsJa.LEARN_MORE[i][0], ScoreTexts.LEARN_MORE[i][0], "learn more key %d" % i)
	var reviews: Array[String] = []
	for key: String in ScoreTextsJa.REVIEW:
		if not key.begins_with("review_title") and key not in ["review_preparation", "review_response", "review_overall", "review_learn", "review_play_again", "review_return_title"]:
			reviews.append(ScoreTextsJa.REVIEW[key])
	texts.append_array(reviews)
	for phrase: String in ScoreTextsJa.KEY_PHRASES:
		var found: bool = false
		for text: String in texts:
			found = found or text.contains(phrase)
		check(found, "phrase occurs: %s" % phrase)
	for text: String in texts:
		var has: bool = false
		for phrase: String in ScoreTextsJa.KEY_PHRASES:
			has = has or text.contains(phrase)
		check(has, "a key phrase in: %s" % text.left(14))
	var all: Array[String] = texts.duplicate()
	all.append_array(ScoreTextsJa.STRINGS.values())
	all.append_array(ScoreTextsJa.SUMMARY.values())
	all.append_array(ScoreTextsJa.DETAIL_LABELS.values())
	for section: Array in ScoreTextsJa.LEARN_MORE:
		all.append(str(section[1]) + str(section[2]))
	var missing: Dictionary = {}
	for text: String in all:
		for ch in text:
			if ch.unicode_at(0) > 127 and not GameText.JA_FONT.has_char(ch.unicode_at(0)):
				missing[ch] = text.left(10)
	check_eq(missing, {}, "characters missing from the Japanese font")


func test_score_texts_switch_language() -> void:
	GameText.set_language("ja", false)
	check_eq(ScoreTexts.text("DETAILS_BUTTON"), "くわしく", "Japanese string")
	check_eq(ScoreTexts.get_review("review_title_clear"), "ゲームクリア!", "Japanese review")
	check(ScoreTexts.get_item_feedback("guitar").begins_with("ギター"), "Japanese feedback")
	check_eq(ScoreTexts.get_detail_label("gas.done"), "ガスを止めた", "Japanese label")
	check_eq(ScoreTexts.learn_more()[0][1], "震度階級", "Japanese learn more")
	check_eq(ScoreTexts.text("SCORE_FORMAT"), "%d / %d", "an unchanged string falls back to English")
	GameText.set_language("en", false)
	check_eq(ScoreTexts.text("DETAILS_BUTTON"), "Details", "English string")
	check_eq(ScoreTexts.learn_more()[0][1], "The shindo scale", "English learn more")
