extends "res://tests/unit_test_base.gd"
## The friend's Chat App message on the way home: PhoneChat (the conversation's rules), the lobby
## trigger (FriendMessageTrigger) and the PREP objective that follows it ("Pack your emergency bag").
## Autoloads are not loaded in --script mode, so these tests never touch GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
const TriggerScene: PackedScene = preload("res://scenes/world/friend_message_trigger.tscn")
const LEVEL_PATH: String = "res://scenes/world/apartment_1k.tscn"
## The ground-floor lobby in world space (GroundLobby sits at y -14.9): the autolock glass
## doors are at z -7.2; inside them the lobby runs to z -3.8, outside is the vestibule.
const LOBBY_Y: float = -14.9
const AUTOLOCK_Z: float = -7.2

var _entered: int = 0


func _on_entered() -> void:
	_entered += 1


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


func test_trigger_reports_only_the_player() -> void:
	var trigger: FriendMessageTrigger = TriggerScene.instantiate()
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(trigger)
	if not trigger.is_inside_tree():
		trigger.notification(Node.NOTIFICATION_READY)
	check(trigger.is_in_group(FriendMessageTrigger.GROUP), "ScreenFlow finds it by group")
	check_eq(trigger.collision_mask, 1, "sees the player (layer 1)")
	check_eq(trigger.collision_layer, 0, "is not hit by anything")
	_entered = 0
	trigger.player_entered.connect(_on_entered)
	var walker: CharacterBody3D = CharacterBody3D.new()
	trigger.body_entered.emit(walker)
	check_eq(_entered, 0, "a pedestrian does not count")
	var player: CharacterBody3D = CharacterBody3D.new()
	var head: Node3D = Node3D.new()
	head.name = "Head"
	player.add_child(head)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	head.add_child(camera)
	trigger.body_entered.emit(player)
	check_eq(_entered, 1, "the player")
	walker.free()
	player.free()
	tree_root.remove_child(trigger)
	trigger.free()


func test_trigger_sits_in_the_lobby_inside_the_autolock() -> void:
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	var header: int = text.find('[node name="FriendMessageTrigger" parent="."')
	check(header >= 0, "placed in apartment_1k.tscn")
	var line_start: int = text.find("\ntransform = Transform3D(", header)
	var line_end: int = text.find(")", line_start)
	var numbers: PackedStringArray = text.substr(line_start, line_end - line_start).get_slice("(", 1).split(",")
	var origin: Vector3 = Vector3(numbers[9].to_float(), numbers[10].to_float(), numbers[11].to_float())
	var trigger: FriendMessageTrigger = TriggerScene.instantiate()
	var shape: CollisionShape3D = trigger.get_node("Trigger") as CollisionShape3D
	var box: BoxShape3D = shape.shape as BoxShape3D
	var centre: Vector3 = origin + shape.position
	check(absf(origin.y - LOBBY_Y) < 0.05, "on the ground floor: %s" % origin)
	check(centre.z - box.size.z / 2.0 > AUTOLOCK_Z, "only inside the autolock doors")
	check(centre.z + box.size.z / 2.0 < -3.9, "inside the lobby")
	check(absf(centre.x - 1.1) + 0.94 <= box.size.x / 2.0, "covers the whole doorway")
	trigger.free()
