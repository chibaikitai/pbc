extends "res://tests/unit_test_base.gd"
## The mission banner's rules (MissionRules): which mission shows in which phase, and that every
## mission has text. No GameState (autoloads are not loaded in --script mode).

const GameStateScript = preload("res://autoloads/game_state.gd")
const Phase = GameStateScript.Phase


func test_prep_missions_follow_home_then_bag() -> void:
	check_eq(MissionRules.mission_id(Phase.PREP, false, false, false, false), MissionRules.ID_1_1, "outside: 1-1")
	check_eq(MissionRules.mission_id(Phase.PREP, true, false, false, false), MissionRules.ID_1_2, "home, no bag: 1-2")
	check_eq(MissionRules.mission_id(Phase.PREP, true, true, false, false), MissionRules.NONE, "bag packed: none")


func test_later_phases() -> void:
	check_eq(MissionRules.mission_id(Phase.QUAKE, true, true, true, true), MissionRules.NONE, "no mission in the quake")
	check_eq(MissionRules.mission_id(Phase.MITIGATION, true, false, true, false), MissionRules.ID_2, "mission 2")
	check_eq(MissionRules.mission_id(Phase.EVACUATION, true, true, true, true), MissionRules.ID_3, "mission 3")


func test_mission_3_starts_when_the_player_is_out() -> void:
	# Breaker, gas and bag done (EVACUATION) but still inside: Mission 2 goes on.
	check_eq(MissionRules.mission_id(Phase.EVACUATION, true, true, true, false), MissionRules.ID_2,
			"still inside: mission 2")
	check_eq(MissionRules.mission_id(Phase.EVACUATION, true, true, true, true), MissionRules.ID_3,
			"stepped out: mission 3")


func test_mission_2_waits_for_its_screen() -> void:
	check_eq(MissionRules.mission_id(Phase.MITIGATION, true, false, false, false), MissionRules.NONE,
			"nothing at the top left before the Mission 2 screen")


func test_sub_missions_only_in_mission_1() -> void:
	check(MissionRules.is_sub_mission(MissionRules.ID_1_1), "1-1 is a sub-mission")
	check(MissionRules.is_sub_mission(MissionRules.ID_1_2), "1-2 is a sub-mission")
	check(not MissionRules.is_sub_mission(MissionRules.ID_2), "2 is not")
	check(not MissionRules.is_sub_mission(MissionRules.ID_3), "3 is not")


func test_every_mission_has_text() -> void:
	for id: String in [MissionRules.ID_1_1, MissionRules.ID_1_2, MissionRules.ID_2, MissionRules.ID_3]:
		check(GameText.TEXT.has(MissionRules.title_key(id)), "title for %s" % id)
		check(GameText.TEXT.has(MissionRules.objective_key(id)), "objective for %s" % id)
	check_eq(MissionRules.title_key(MissionRules.NONE), "", "no title for none")
	check(GameText.get_text("mission.title.1_1").begins_with("Mission 1-1"), "sub-mission is numbered 1-1")
	check(GameText.get_text("mission.title.3").begins_with("Mission 3"), "shelter is Mission 3")


func test_review_screens_exist() -> void:
	for id: String in [MissionRules.ID_1_1, MissionRules.ID_1_2, MissionRules.ID_2, MissionRules.ID_3]:
		check(ScreenTexts.has_message(MissionRules.screen_key(id)), "screen for %s" % id)
	check(MissionRules.screen_key(MissionRules.ID_1_1) != MissionRules.screen_key(MissionRules.ID_1_2),
			"1-1 and 1-2 each have their own screen")
	check_eq(ScreenTexts.get_label(MissionRules.screen_key(MissionRules.ID_1_1)), "MISSION 1-1", "1-1 label")
	check_eq(ScreenTexts.get_label(MissionRules.screen_key(MissionRules.ID_1_2)), "MISSION 1-2", "1-2 label")
	check_eq(MissionRules.screen_key(MissionRules.NONE), &"", "none has no screen")
	check(InputMap.has_action(&"mission_review"), "the [M] action is set in project.godot")


func test_mission_2_plus_after_a_time_slip() -> void:
	var cases: Dictionary = {
		HomeFire.Cause.BREAKER: MissionRules.ID_2P_BREAKER,
		HomeFire.Cause.GAS: MissionRules.ID_2P_GAS,
		HomeFire.Cause.BOTH: MissionRules.ID_2P_BOTH,
	}
	for cause: int in cases:
		var id: String = MissionRules.mission_id(Phase.MITIGATION, true, true, true, false, cause)
		check_eq(id, cases[cause], "mission 2+ for cause %d" % cause)
		check(GameText.TEXT.has(MissionRules.title_key(id)), "title for %s" % id)
		check(GameText.TEXT.has(MissionRules.objective_key(id)), "objective for %s" % id)
		check(GameText.get_text(MissionRules.title_key(id)).begins_with("Mission 2+:"), "numbered 2+")
		check(ScreenTexts.has_message(MissionRules.screen_key(id)), "screen for %s" % id)
		check_eq(ScreenTexts.get_label(MissionRules.screen_key(id)), "MISSION 2+", "screen label")
	check_eq(MissionRules.mission_id(Phase.MITIGATION, true, true, true, false, HomeFire.Cause.NONE),
			MissionRules.ID_2, "nothing left on: plain Mission 2")
	check_eq(MissionRules.mission_id(Phase.MITIGATION, true, true, false, false, HomeFire.Cause.GAS),
			MissionRules.NONE, "still waits for the Mission 2 screen")


func test_elevator_slip_shows_the_no_elevator_mission_not_a_leak() -> void:
	var id: String = MissionRules.mission_id(Phase.MITIGATION, true, true, true, false,
			HomeFire.Cause.NONE, true)
	check_eq(id, MissionRules.ID_2_NO_ELEVATOR, "elevator slip: get out without the elevator")
	check_eq(MissionRules.screen_key(id), &"mission_no_elevator", "[M] reopens the elevator mission")
	check(GameText.TEXT.has(MissionRules.title_key(id)), "title exists")
	check(GameText.TEXT.has(MissionRules.objective_key(id)), "objective exists")
	check(ScreenTexts.has_message(MissionRules.screen_key(id)), "screen exists")
	check_eq(MissionRules.mission_id(Phase.MITIGATION, true, true, false, false,
			HomeFire.Cause.NONE, true), MissionRules.NONE, "still waits for the Mission 2 screen")


func test_entrance_exit_trigger_is_outside_the_archway_and_reports_only_the_player() -> void:
	var trigger: EntranceExitTrigger = load("res://scenes/world/entrance_exit_trigger.tscn").instantiate()
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(trigger)
	if not trigger.is_inside_tree():
		trigger.notification(Node.NOTIFICATION_READY)
	check(trigger.is_in_group(EntranceExitTrigger.GROUP), "found by group")
	check_eq(trigger.collision_mask, 1, "sees the player (layer 1)")
	var count: Array[int] = [0]
	trigger.player_exited.connect(func() -> void: count[0] += 1)
	var walker: CharacterBody3D = CharacterBody3D.new()
	trigger.body_entered.emit(walker)
	check_eq(count[0], 0, "a pedestrian does not count")
	var player: CharacterBody3D = CharacterBody3D.new()
	var head: Node3D = Node3D.new()
	head.name = "Head"
	player.add_child(head)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	head.add_child(camera)
	trigger.body_entered.emit(player)
	check_eq(count[0], 1, "the player walking out")
	# In the level: on the street side of the archway (the ground floor ends at z -10.6).
	var text: String = FileAccess.get_file_as_string("res://scenes/world/apartment_1k.tscn")
	var header: int = text.find('[node name="EntranceExitTrigger" parent="."')
	check(header >= 0, "placed in apartment_1k.tscn")
	var line_start: int = text.find("\ntransform = Transform3D(", header)
	var numbers: PackedStringArray = text.substr(line_start, text.find(")", line_start) - line_start) \
			.get_slice("(", 1).split(",")
	var z: float = numbers[11].to_float()
	var box: BoxShape3D = (trigger.get_node("Trigger") as CollisionShape3D).shape as BoxShape3D
	check(z + box.size.z / 2.0 < -10.6, "starts outside the archway: z %s" % z)
	check(z - box.size.z / 2.0 > -14.6, "the start position on the sidewalk is not inside")
	walker.free()
	player.free()
	tree_root.remove_child(trigger)
	trigger.free()


func test_evacuation_starts_only_when_mission_2_is_done() -> void:
	check(MissionRules.should_start_evacuation(Phase.MITIGATION, true, true, true), "all done")
	check(not MissionRules.should_start_evacuation(Phase.MITIGATION, true, false, true), "gas on")
	check(not MissionRules.should_start_evacuation(Phase.MITIGATION, true, true, false), "breaker on")
	check(not MissionRules.should_start_evacuation(Phase.MITIGATION, false, true, true), "no bag")
	check(not MissionRules.should_start_evacuation(Phase.PREP, true, true, true), "never in PREP")
	check(not MissionRules.should_start_evacuation(Phase.QUAKE, true, true, true), "never in QUAKE")


func test_belongings_glow_only_in_mission_2() -> void:
	for id: String in [MissionRules.ID_2, MissionRules.ID_2_NO_ELEVATOR, MissionRules.ID_2P_BREAKER,
			MissionRules.ID_2P_GAS, MissionRules.ID_2P_BOTH]:
		check(MissionRules.belongings_glow(id), "glow in mission " + id)
	for id: String in [MissionRules.NONE, MissionRules.ID_1_1, MissionRules.ID_1_2, MissionRules.ID_3]:
		check(not MissionRules.belongings_glow(id), "no glow in mission '" + id + "'")
	# Mission 2 shown in MITIGATION glows; stepping out (Mission 3) stops it.
	check(MissionRules.belongings_glow(MissionRules.mission_id(Phase.MITIGATION, true, false, true, false)),
			"mission 2 in MITIGATION")
	check(not MissionRules.belongings_glow(MissionRules.mission_id(Phase.MITIGATION, true, false, false, false)),
			"not before the Mission 2 screen")
	check(not MissionRules.belongings_glow(MissionRules.mission_id(Phase.EVACUATION, true, true, true, true)),
			"stops once out of the building")
