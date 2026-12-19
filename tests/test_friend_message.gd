extends "res://tests/unit_test_base.gd"
## The friend's Chat App message on the way home: PhoneChat (the conversation's rules and its
## pace, #155), the 1F elevator call that brings it (ElevatorController.hall_called, #156) and
## the PREP objective that follows it ("Pack your emergency bag").
## Autoloads are not loaded in --script mode, so these tests never touch GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
const LEVEL_PATH: String = "res://scenes/world/apartment_1k.tscn"
const ELEVATOR_PATH: String = "res://scenes/props/elevator.tscn"

var _called: Array[int] = []


func _on_hall_called(floor_num: int) -> void:
	_called.append(floor_num)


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


func test_calling_the_elevator_from_a_hall_reports_the_floor() -> void:
	var elevator: ElevatorController = ElevatorController.new()
	# No GameState in --script mode: keep the trap check (which reads it) out of the way.
	elevator.entrapment_enabled = false
	_called.clear()
	elevator.hall_called.connect(_on_hall_called)
	elevator.call_to_floor(1)
	check_eq(_called, [1] as Array[int], "the 1F hall button reports floor 1")
	check(elevator.is_moving, "and the elevator still comes down")
	elevator.call_to_floor(6)
	check_eq(_called.size(), 1, "not while it is moving")
	elevator.is_moving = false
	elevator.go_to_floor(6)
	check_eq(_called.size(), 1, "a floor button inside the cab is not a hall call")
	elevator.free()


func test_the_message_comes_from_the_1f_call_not_a_lobby_trigger() -> void:
	check_eq(ScreenFlow.FRIEND_MESSAGE_FLOOR, 1, "the ground-floor lobby")
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	check(not text.contains("FriendMessageTrigger"), "no lobby trigger in apartment_1k.tscn")
	check(not text.contains("friend_message_trigger"), "no reference to the old trigger scene")
	var elevator_text: String = FileAccess.get_file_as_string(ELEVATOR_PATH)
	check(elevator_text.contains('[node name="CallPanel1F"'), "the elevator has a 1F call panel")


func test_long_message_gets_time_to_read_before_the_next() -> void:
	var chat: PhoneChat = PhoneChat.new()
	check_eq(chat.reading_time_before_next(), 0.0, "nothing to read before the first")
	chat.deliver_next()
	check_eq(chat.reading_time_before_next(), 0.0, "message 1 -> 2 keeps its pace (short greeting)")
	chat.deliver_next()
	var pause: float = chat.reading_time_before_next()
	check(pause >= 1.5, "a real pause after the long 2nd message: %.2f s" % pause)
	check(pause + Smartphone.TYPING_TIME <= 5.0, "but not a long wait: %.2f s" % pause)
	chat.deliver_next()
	check_eq(chat.reading_time_before_next(), 0.0, "nothing after the last")
