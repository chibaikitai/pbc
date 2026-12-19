extends "res://tests/unit_test_base.gd"
## The time slip (the player's own apartment burns when they leave with the gas or the breaker
## still on): the cause rules, the text, the rewind animation and what GameState keeps.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")
const RewindScene: PackedScene = preload("res://scenes/ui/time_rewind_screen.tscn")
const FireScene: PackedScene = preload("res://scenes/props/fire_flames.tscn")

var _black: int = 0
var _finished: int = 0


func _on_black() -> void:
	_black += 1


func _on_finished() -> void:
	_finished += 1


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func test_cause_follows_what_is_still_on() -> void:
	check_eq(HomeFire.cause_for(true, true), HomeFire.Cause.NONE, "all off: no fire")
	check_eq(HomeFire.cause_for(true, false), HomeFire.Cause.BREAKER, "breaker on")
	check_eq(HomeFire.cause_for(false, true), HomeFire.Cause.GAS, "gas open")
	check_eq(HomeFire.cause_for(false, false), HomeFire.Cause.BOTH, "both")


func test_texts_exist_hint_and_never_instruct() -> void:
	check(HomeFire.notice_keys(HomeFire.Cause.NONE).is_empty(), "no fire, no text")
	check_eq(HomeFire.notice_keys(HomeFire.Cause.BREAKER).size(), 2, "seen + breaker")
	check_eq(HomeFire.notice_keys(HomeFire.Cause.BOTH).size(), 2, "seen + one line naming both causes")
	var both_line: String = GameText.get_text(HomeFire.notice_keys(HomeFire.Cause.BOTH)[1])
	check(both_line.contains("electrical leak") and both_line.contains("gas leak"), "one sentence names both")
	for cause: HomeFire.Cause in [HomeFire.Cause.BREAKER, HomeFire.Cause.GAS, HomeFire.Cause.BOTH]:
		for key: String in HomeFire.notice_keys(cause):
			check(GameText.has_text(key), "missing %s" % key)
			var text: String = GameText.get_text(key).to_lower()
			check(not text.contains("turn off") and not text.contains("shut off") and not text.contains("close the"), "%s must not tell the player what to do" % key)
		var mission: StringName = HomeFire.mission_key(cause)
		check(ScreenTexts.has_message(mission), "mission %s exists" % mission)
		check(ScreenTexts.get_title(mission).begins_with("Prevent"), "the mission says Prevent")
	check_eq(HomeFire.mission_key(HomeFire.Cause.NONE), &"", "no fire, no mission")


func test_the_breaker_hint_names_the_electrical_leak() -> void:
	check(GameText.get_text("screen.home_fire.breaker").contains("electrical leak"), "electrical leak")
	check(GameText.get_text("screen.home_fire.gas").contains("gas"), "gas")


func test_rewind_screen_runs_the_clock_backwards_and_reports() -> void:
	var screen: TimeRewindScreen = RewindScene.instantiate()
	_add(screen)
	_black = 0
	_finished = 0
	screen.black_reached.connect(_on_black)
	screen.finished.connect(_on_finished)
	var h0: float = TimeRewindScreen.hours_at(0.0)
	var h1: float = TimeRewindScreen.hours_at(TimeRewindScreen.FADE_IN_SECONDS + TimeRewindScreen.REWIND_SECONDS * 0.5)
	var h2: float = TimeRewindScreen.hours_at(TimeRewindScreen.total_seconds())
	check(h1 < h0 and h2 < h1, "the hands only go back")
	check_eq(h0, 1.0, "the clock starts at 1:00")
	check_eq(h2, 0.0, "and goes back to 0:00 (12 o'clock)")
	check_eq(TimeRewindScreen.black_alpha_at(TimeRewindScreen.FADE_IN_SECONDS + 1.0), 1.0, "black in the middle")
	check_eq(TimeRewindScreen.black_alpha_at(TimeRewindScreen.total_seconds()), 0.0, "clear at the end")
	screen.start()
	check(screen.is_playing(), "playing")
	screen.advance(TimeRewindScreen.FADE_IN_SECONDS + TimeRewindScreen.REWIND_SECONDS + 0.01)
	check_eq(_black, 1, "black_reached once, while the screen is black")
	check_eq(_finished, 0, "not finished yet")
	screen.advance(TimeRewindScreen.FADE_OUT_SECONDS)
	check_eq(_finished, 1, "finished once")
	screen.advance(10.0)
	check_eq(_black, 1, "no second black_reached")
	check_eq(_finished, 1, "no second finished")
	screen.free()


func test_rewind_keeps_what_the_player_did() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.EVACUATION)
	state.set_gas_shut_off(true)
	state.complete_bag_packing(["water_2l"] as Array[String])
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	state.rewind_to_mitigation()
	check_eq(state.current_phase, GameStateScript.Phase.MITIGATION, "back after the quake")
	check_eq(state.time_slips, 1, "one time slip")
	check(state.gas_shut_off and state.bag_packed, "the records stay")
	check_eq(state.evacuation_route, ResponseRecord.Route.NONE, "the way out can be chosen again")
	state.choose_evacuation_route(ResponseRecord.Route.STAIRS)
	check_eq(state.evacuation_route, ResponseRecord.Route.STAIRS, "chosen again")
	state.rewind_to_mitigation()
	check_eq(state.time_slips, 2, "counted again")
	state.reset_run()
	check_eq(state.time_slips, 0, "a new run starts at zero")
	state.free()


func test_home_fire_is_its_own_group() -> void:
	var flames: FireFlames = FireScene.instantiate()
	flames.group_name = FireFlames.HOME_GROUP
	_add(flames)
	check(flames.is_in_group(FireFlames.HOME_GROUP), "in the home fire group")
	check(not flames.is_in_group(FireFlames.GROUP), "not started with the neighbour's red glow")
	flames.free()


func test_profile_mission_changes_after_a_time_slip() -> void:
	check_eq(HomeFire.profile_mission_key(0, false, false), &"", "no time slip: the normal mission")
	check_eq(HomeFire.profile_mission_key(1, true, false), &"BREAKER", "breaker still on")
	check_eq(HomeFire.profile_mission_key(1, false, true), &"GAS", "gas still open")
	check_eq(HomeFire.profile_mission_key(2, false, false), &"BOTH", "both")
	check_eq(HomeFire.profile_mission_key(1, true, true), &"", "prevented: back to the normal mission")
	for key: StringName in [&"BREAKER", &"GAS", &"BOTH"]:
		var text: String = ScreenTexts.PROFILE_LEAK_MISSIONS[key]
		check(text.begins_with("Mission 2+: Prevent"), "%s says Prevent" % key)
		check(not text.to_lower().contains("turn off") and not text.to_lower().contains("shut off"), "%s gives no instruction" % key)


func test_elevator_and_sleepy_lines_exist() -> void:
	for key: String in ScreenFlow.ELEVATOR_LINE_KEYS + ScreenFlow.SLEEPY_LINE_KEYS:
		check(GameText.has_text(key), "missing %s" % key)
	check(ScreenTexts.has_message(&"mission_no_elevator"), "elevator mission exists")
	check(GameText.get_text("screen.elevator_slip.lesson").to_lower().contains("elevator"), "names the elevator")
	for key: String in ScreenFlow.SLEEPY_LINE_KEYS:
		var text: String = GameText.get_text(key).to_lower()
		check(not text.contains("go to bed") and not text.contains("[e]"), "%s is a feeling, not an order" % key)


func test_subtitle_stop_hides_without_finishing() -> void:
	var screen: FireAnnouncementScreen = preload("res://scenes/ui/fire_announcement_screen.tscn").instantiate()
	_add(screen)
	_finished = 0
	screen.finished.connect(_on_finished)
	screen.start(ScreenFlow.SLEEPY_LINE_KEYS)
	check(screen.visible and screen.is_playing(), "playing")
	screen.stop()
	check(not screen.visible and not screen.is_playing(), "hidden")
	check_eq(_finished, 0, "stop does not report finished")
	screen.free()


func test_elevator_and_sleepy_text_are_one_line_each() -> void:
	check_eq(ScreenFlow.ELEVATOR_LINE_KEYS.size(), 1, "one elevator line")
	check_eq(ScreenFlow.SLEEPY_LINE_KEYS.size(), 1, "one sleepy line")
	check(GameText.get_text("screen.sleepy").begins_with("(Yawn)"), "(Yawn)")


func test_rank_colours_differ_and_none_is_the_gold_total() -> void:
	var gold: Color = Color(1.0, 0.78, 0.3)
	var seen: Array[Color] = []
	for rank: String in ["S", "A", "B", "C"]:
		var color: Color = DebriefUI.rank_color(rank)
		check(not seen.has(color), "rank %s has its own colour" % rank)
		check(color != gold, "rank %s is not gold" % rank)
		seen.append(color)


func test_entrance_door_puts_the_player_inside_back_to_the_door() -> void:
	# The real door: turned half a circle at (0, 0.1, -4.22); the apartment is on +Z.
	var door: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.1, -4.22))
	var spot: Transform3D = ExitDoor.inside_spot(door)
	check(spot.origin.z > door.origin.z, "inside the apartment (+Z)")
	check(absf(spot.origin.z - (door.origin.z + ExitDoor.SLIP_DISTANCE)) < 0.01, "in front of the door")
	check(absf(spot.origin.y - door.origin.y) < 0.001, "on the floor")
	check((-spot.basis.z).z > 0.99, "looking into the room, back to the door")


func test_elevator_slip_puts_the_player_in_the_corridor_looking_out() -> void:
	var door: Transform3D = Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.1, -4.22))
	var spot: Transform3D = ExitDoor.outside_spot(door)
	check(spot.origin.z < door.origin.z, "outside the apartment (-Z, the corridor)")
	check(absf(spot.origin.z - (door.origin.z - ExitDoor.SLIP_DISTANCE)) < 0.01, "in front of the door")
	check((-spot.basis.z).z < -0.99, "looking away from the door, out of the building")


func test_elevator_slip_never_asks_to_prevent_a_leak() -> void:
	check_eq(HomeFire.leak_cause_after_slip(1, true, false, false), HomeFire.Cause.NONE, "elevator: no leak")
	check_eq(HomeFire.leak_cause_after_slip(1, false, false, false), HomeFire.Cause.BOTH, "fire: both on")
	check_eq(HomeFire.leak_cause_after_slip(0, false, false, false), HomeFire.Cause.NONE, "no slip")
	check_eq(HomeFire.profile_mission_key(1, false, false, true), &"ELEVATOR", "profile after the elevator")
	check_eq(HomeFire.profile_mission_key(1, false, false, false), &"BOTH", "profile after the fire")
	check_eq(HomeFire.profile_mission_key(0, false, false, true), &"", "no slip, no change")
	check(ScreenTexts.PROFILE_LEAK_MISSIONS[&"ELEVATOR"].begins_with("Mission 2: Get Out Without the Elevator"), "text")
