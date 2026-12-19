extends "res://tests/unit_test_base.gd"
## Screen 13 (#14): the Mission 2 briefing text and its "[E] Start" prompt.


func test_mission2_text_is_in_english() -> void:
	var key: StringName = &"mission2_intro"
	check(ScreenTexts.has_message(key), "mission2_intro exists")
	check_eq(ScreenTexts.get_label(key), "MISSION 2", "label above the title")
	check_eq(ScreenTexts.get_title(key), "Evacuate from the Building", "title")
	check_eq(ScreenTexts.get_goal(key), "Get out of the building.", "goal box text")
	var body: String = ScreenTexts.get_body(key)
	check(body.contains("A fire has started near your building."), "says there is a fire")
	check(not body.contains("bag"), "does not mention the bag")
	check(body.contains("second disaster"), "hints at preventing a second disaster")
	check(not body.to_lower().contains("gas") and not body.to_lower().contains("breaker"),
			"hints only, never names the gas or the breaker")
	check(not body.to_lower().contains("elevator") and not body.to_lower().contains("stairs"),
			"no hint about the elevator or the stairs (team decision)")


func test_mission2_prompt_says_start() -> void:
	check_eq(ScreenTexts.get_prompt_key(&"mission2_intro"), "screen.start_prompt", "own prompt key")
	check_eq(GameText.format("screen.start_prompt", ["E"]), "[E] Start", "prompt text")


func test_other_messages_keep_the_continue_prompt() -> void:
	check_eq(ScreenTexts.get_prompt_key(&"quake_avoided"), "screen.continue_prompt", "default prompt")
	check_eq(ScreenTexts.get_prompt_key(&"missing_key"), "screen.continue_prompt", "unknown key falls back")
