extends "res://tests/unit_test_base.gd"
## Hiding under the desk and the crouched look at the gas valve (no crouch key needed):
## the texts, when hiding is offered, and ViewFocus (the camera spot the player is put in).

const GameStateScript = preload("res://autoloads/game_state.gd")
const PlayerScene: PackedScene = preload("res://scenes/player/player.tscn")


func test_texts_are_the_requested_english() -> void:
	check_eq(GameText.get_text("prompt.desk.hide"), "[E] Hide under the desk", "aiming at the desk")
	check_eq(GameText.get_text("prompt.desk.come_out"), "[E] Come out from under the desk", "under the desk")
	check_eq(GameText.get_text("prompt.gas.inspect"), "[E] Inspect inside", "aiming into the cabinet")
	check_eq(GameText.get_text("prompt.gas.view_wait"), "[E] Close it when an earthquake happens", "before the quake")
	check_eq(GameText.get_text("prompt.gas.view_close"), "[E] Close the gas valve", "after the quake")
	check_eq(GameText.get_text("prompt.gas.step_back"), "[E] Step back", "nothing aimed at in the cabinet view")


func test_hiding_is_offered_before_and_during_the_quake() -> void:
	check(DeskHide.hide_allowed(GameStateScript.Phase.PREP), "PREP")
	check(DeskHide.hide_allowed(GameStateScript.Phase.QUAKE), "QUAKE")
	check(not DeskHide.hide_allowed(GameStateScript.Phase.MITIGATION), "not after the quake")
	check(not DeskHide.hide_allowed(GameStateScript.Phase.EVACUATION), "not while evacuating")


func test_hide_prompt_is_red_only_during_the_quake() -> void:
	check(DeskHide.prompt_is_red(GameStateScript.Phase.QUAKE), "red while shaking")
	check(not DeskHide.prompt_is_red(GameStateScript.Phase.PREP), "normal colour in PREP")
	check(not DeskHide.prompt_is_red(GameStateScript.Phase.MITIGATION), "normal after the quake")


func test_view_focus_moves_the_camera_and_gives_it_back() -> void:
	var player: CharacterBody3D = PlayerScene.instantiate() as CharacterBody3D
	player.position = Vector3(1.0, 0.0, 2.0)
	var head: Node3D = player.get_node("Head") as Node3D
	player.rotation.y = 0.5
	head.position.y = 1.6
	var focus: ViewFocus = ViewFocus.new()
	focus.enter(player, Vector3(3.0, 0.0, 4.0), 1.2, 0.4)
	check(focus.is_active() and not bool(player.get("can_move")), "frozen while active")
	check(player.position.is_equal_approx(Vector3(3.0, 0.0, 4.0)), "moved to the spot")
	check(absf(head.position.y - 0.4) < 0.001, "camera low")
	# Looking is limited to the yaw limit around the starting direction.
	focus.look(Vector2(-100000.0, 0.0))
	check(absf(wrapf(player.rotation.y - 1.2, -PI, PI)) <= deg_to_rad(focus.yaw_limit_deg) + 0.001, "yaw is limited")
	focus.leave(true)
	check(not focus.is_active() and bool(player.get("can_move")), "controls back")
	check(player.position.is_equal_approx(Vector3(1.0, 0.0, 2.0)), "back where the player stood")
	check(absf(player.rotation.y - 0.5) < 0.001 and absf(head.position.y - 1.6) < 0.001, "same view as before")
	# release = false (the screen flow owns the freeze): the pose comes back, the freeze stays.
	focus.enter(player, Vector3(3.0, 0.0, 4.0), 1.2, 0.4)
	focus.leave(false)
	check(not bool(player.get("can_move")), "not released")
	focus.free()
	player.free()
