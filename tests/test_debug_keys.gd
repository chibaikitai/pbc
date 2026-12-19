extends "res://tests/unit_test_base.gd"
## Debug jump keys (debug builds only): each key opens one screen, and none uses a key that
## the editor or the browsers take (F8 stops the editor game). See README.md "Debug keys".


func test_each_debug_key_jumps_to_its_screen() -> void:
	var steps: Dictionary = ScreenFlow.DEBUG_KEY_STEPS
	check_eq(steps[KEY_F6], ScreenFlow.Step.MISSION1_INTRO, "F6 = Mission 1")
	check_eq(steps[KEY_F7], ScreenFlow.Step.MISSION2_INTRO, "F7 = Mission 2")
	check_eq(steps[KEY_F9], ScreenFlow.Step.PHONE_ALERT, "F9 = phone alert")
	check_eq(steps[KEY_F10], ScreenFlow.Step.FIRE_ANNOUNCEMENT, "F10 = fire")
	check_eq(steps[KEY_F4], ScreenFlow.Step.FRIEND_MESSAGE, "F4 = friend's Chat App message")


func test_debug_keys_avoid_f8_and_the_quake_key() -> void:
	check(not ScreenFlow.DEBUG_KEY_STEPS.has(KEY_F8), "F8 stops the editor game")
	check(not ScreenFlow.DEBUG_KEY_STEPS.has(KEY_F5), "F5 is the quake key (QuakeController)")
