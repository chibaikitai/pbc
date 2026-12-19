extends "res://tests/unit_test_base.gd"
## The apartment's entrance door stays shut after the quake until the player has taken the bag.
## The gas valve and the breaker are not required: leaving them on burns the apartment (HomeFire).


func test_door_needs_only_the_bag() -> void:
	check(ExitDoor.evacuation_ready(true), "bag taken: ready (gas and breaker are not required)")
	check(not ExitDoor.evacuation_ready(false), "no bag: not ready")


func test_not_ready_message_is_english() -> void:
	check(GameText.has_text("prompt.door.not_ready"), "text exists")
	var text: String = GameText.get_text("prompt.door.not_ready")
	check(text.contains("not ready to evacuate"), "says the player is not ready")
	for i: int in text.length():
		check(text.unicode_at(i) < 128, "plain Latin characters only (web font)")


func test_entrance_door_locked_only_during_quake() -> void:
	check(ExitDoor.locked_during_quake(true, true), "entrance door: locked in the quake")
	check(not ExitDoor.locked_during_quake(true, false), "entrance door: free outside the quake (PREP, MITIGATION rules apply separately)")
	check(not ExitDoor.locked_during_quake(false, true), "other doors: never locked by this rule")
	check(not ExitDoor.locked_during_quake(false, false), "other doors, no quake: free")


func test_quake_exit_message_is_english() -> void:
	check(GameText.has_text("prompt.door.no_exit_quake"), "text exists")
	var text: String = GameText.get_text("prompt.door.no_exit_quake")
	for i: int in text.length():
		check(text.unicode_at(i) < 128, "plain Latin characters only (web font)")
