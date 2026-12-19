extends "res://tests/unit_test_base.gd"
## The apartment's entrance door stays shut after the quake until the player has taken the bag,
## closed the gas valve and turned off the breaker (Mission 2).


func test_door_needs_bag_gas_and_breaker() -> void:
	check(ExitDoor.evacuation_ready(true, true, true), "all done: ready")
	check(not ExitDoor.evacuation_ready(false, true, true), "no bag")
	check(not ExitDoor.evacuation_ready(true, false, true), "gas still open")
	check(not ExitDoor.evacuation_ready(true, true, false), "breaker still on")
	check(not ExitDoor.evacuation_ready(false, false, false), "nothing done")


func test_not_ready_message_is_english() -> void:
	check(GameText.has_text("prompt.door.not_ready"), "text exists")
	var text: String = GameText.get_text("prompt.door.not_ready")
	check(text.contains("not ready to evacuate"), "says the player is not ready")
	for i: int in text.length():
		check(text.unicode_at(i) < 128, "plain Latin characters only (web font)")
