extends "res://tests/unit_test_base.gd"
## The friend's Chat App message on the way home: PhoneChat (the conversation's rules), the 1F
## elevator call (ElevatorController.called_to_floor) and the PREP objective that follows it ("Pack your emergency bag").
## Autoloads are not loaded in --script mode, so these tests never touch GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")

var _called_floors: Array[int] = []


func _on_called(floor_num: int) -> void:
	_called_floors.append(floor_num)


func test_chat_messages_arrive_in_order() -> void:
	var chat: PhoneChat = PhoneChat.new()
	check(not chat.has_messages() and not chat.is_complete(), "empty at the start")
	check(chat.deliver_next(), "first message")
	check_eq(chat.arrived_keys(), ["phone.chat.msg_1"] as Array[String], "the greeting comes first")
	chat.deliver_all()
	check(chat.is_complete(), "all arrived")
	check(not chat.deliver_next(), "nothing more to deliver")
	check_eq(chat.arrived_keys().size(), PhoneChat.MESSAGE_KEYS.size(), "every message")
	chat.reset()
	check(not chat.has_messages(), "reset empties the conversation")


func test_chat_text_is_plain_ascii_and_asks_to_pack() -> void:
	var keys: Array[String] = ["phone.app.chat", "phone.chat.contact", "phone.chat.empty",
			"phone.chat.typing", "phone.chat.banner_label", "phone.chat.banner_title", "objective.pack_bag"]
	keys.append_array(PhoneChat.MESSAGE_KEYS)
	for key: String in keys:
		check(GameText.has_text(key), key)
		var text: String = GameText.get_text(key)
		for i: int in text.length():
			check(text.unicode_at(i) < 128, "%s is plain ASCII (web font)" % key)
	check_eq(GameText.get_text("phone.app.chat"), "Chat App", "app name")
	check(GameText.get_text("phone.chat.msg_2").contains("earthquake"), "warns about earthquakes")
	check(GameText.get_text("phone.chat.msg_3").contains("pack a bag"), "asks to pack a bag")


func test_prep_objective_goes_home_then_packs_the_bag() -> void:
	var phase: Dictionary = GameStateScript.Phase
	check_eq(HomeArrival.prep_objective_key(phase.PREP, false, false), "objective.go_home", "go home first")
	check_eq(HomeArrival.prep_objective_key(phase.PREP, false, true), "objective.go_home", "still go home")
	check_eq(HomeArrival.prep_objective_key(phase.PREP, true, false), "objective.pack_bag", "then pack the bag")
	check_eq(HomeArrival.prep_objective_key(phase.PREP, true, true), "", "nothing once packed")
	for later: int in [phase.QUAKE, phase.MITIGATION, phase.EVACUATION]:
		check_eq(HomeArrival.prep_objective_key(later, true, false), "", "never after PREP (%d)" % later)


func test_third_message_waits_longer() -> void:
	var chat: PhoneChat = PhoneChat.new()
	check_eq(chat.typing_time(), PhoneChat.TYPING_TIME, "the first message is quick")
	chat.deliver_next()
	check_eq(chat.typing_time(), PhoneChat.TYPING_TIME, "the second message is quick")
	chat.deliver_next()
	check(chat.typing_time() > PhoneChat.TYPING_TIME * 2.0, "a long pause before the third message")
	chat.deliver_next()
	check_eq(chat.typing_time(), 0.0, "nothing is typed once all have arrived")


func test_elevator_call_reports_the_floor() -> void:
	var elevator: ElevatorController = ElevatorController.new()
	elevator.called_to_floor.connect(_on_called)
	elevator.call_to_floor(1)
	check_eq(_called_floors, [1] as Array[int], "a call on 1F is reported")
	elevator.call_to_floor(99)
	check_eq(_called_floors.size(), 1, "an unknown floor is not")
	elevator.free()
