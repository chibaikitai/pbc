extends "res://tests/unit_test_base.gd"
## Pedestrians (waypoint walking, quake cover, waiting and running to the school once
## start_evacuation() is called, straight on into the gym through its open doors and
## sitting down on their mat; the running gait) and the mirror-only player avatar (coat
## switch, render layer). Autoloads are not loaded in --script mode, so each test
## hands the node its own GameState instance.

const GameStateScript = preload("res://autoloads/game_state.gd")
const PedestrianScene: PackedScene = preload("res://scenes/props/pedestrian.tscn")
const AvatarScene: PackedScene = preload("res://scenes/player/player_avatar.tscn")


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _free(node: Node, state: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()
	state.free()


func _new_pedestrian(state: Node, points: PackedVector3Array, offset: float = 0.0) -> Pedestrian:
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.state = state
	ped.waypoints = points
	ped.walk_speed = 1.0
	ped.start_offset = offset
	_add(ped)
	return ped


func test_pedestrian_walks_the_loop() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	check(ped.position.is_equal_approx(Vector3.ZERO), "starts at the first waypoint")
	check(ped.model != null, "model instanced")
	for i: int in 20:
		ped.step(0.1)
	check(absf(ped.position.x - 2.0) < 0.01, "walks 2 m in 2 s at 1 m/s: %s" % ped.position)
	for i: int in 30:
		ped.step(0.1)
	# 5 m in total: to x = 4 and 1 m back.
	check(absf(ped.position.x - 3.0) < 0.01, "turns back at the end of the loop: %s" % ped.position)
	check(absf(ped.position.z) < 0.001, "stays on the line")
	_free(ped, state)


func test_pedestrian_start_offset_and_facing() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array(
		[Vector3(0, 0, 0), Vector3(0, 0, 6), Vector3(3, 0, 6)])
	var ped: Pedestrian = _new_pedestrian(state, points, 7.0)
	check(ped.position.is_equal_approx(Vector3(1, 0, 6)), "7 m along the loop: %s" % ped.position)
	check(absf(ped.rotation.y - PI / 2.0) < 0.01, "faces +X towards the next point")
	_free(ped, state)


func test_pedestrian_stops_and_covers_in_the_quake() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.step(0.5)
	state.set_phase(GameStateScript.Phase.QUAKE)
	check(ped.is_sheltering(), "shelters in the quake")
	var before: Vector3 = ped.position
	for i: int in 20:
		ped.step(0.1)
	check(ped.position.distance_to(before) < 0.06, "stops walking (only the blend-out step)")
	check(is_equal_approx(ped.cover_amount, 1.0), "crouched with arms over the head")
	state.set_phase(GameStateScript.Phase.MITIGATION)
	check(not ped.is_sheltering(), "no shelter after the quake")
	var stopped: Vector3 = ped.position
	for i: int in 20:
		ped.step(0.1)
	check(is_equal_approx(ped.cover_amount, 0.0), "stands up again")
	check(ped.position.distance_to(stopped) < 0.001, "stays where they are after the quake")
	_free(ped, state)


func test_pedestrian_waits_after_the_quake_until_called() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.evac_route = PackedVector3Array([Vector3(-6, 0, 0), Vector3(-6, 0, 8)])
	check(ped.is_in_group(Pedestrian.EVACUEE_GROUP), "joins the town_evacuees group")
	ped.step(1.0)
	check(not ped.evacuating, "walks normally before the quake")
	state.set_phase(GameStateScript.Phase.QUAKE)
	for i: int in 10:
		ped.step(0.1)
	check(not ped.evacuating, "takes cover during the quake, no running yet")
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var stopped: Vector3 = ped.position
	for i: int in 100:
		ped.step(0.1)
	check(not ped.evacuating, "does not run off on their own after the quake")
	check(ped.position.distance_to(stopped) < 0.001, "stands where they stopped: %s" % ped.position)
	check(is_equal_approx(ped.cover_amount, 0.0), "standing up")
	state.set_phase(GameStateScript.Phase.EVACUATION)
	for i: int in 20:
		ped.step(0.1)
	check(not ped.evacuating, "the EVACUATION phase alone does not start them either")
	_free(ped, state)


func test_pedestrian_runs_to_the_school_when_called() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.evac_route = PackedVector3Array([Vector3(-6, 0, 0), Vector3(-6, 0, 8)])
	ped.run_speed = 3.0
	ped.reaction_delay = 1.0
	state.set_phase(GameStateScript.Phase.QUAKE)
	for i: int in 10:
		ped.step(0.1)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	for i: int in 10:
		ped.step(0.1)
	var stopped: Vector3 = ped.position
	ped.start_evacuation()
	for i: int in 5:
		ped.step(0.1)
	check(not ped.evacuating, "waits out the reaction delay")
	check(ped.position.distance_to(stopped) < 0.001, "still standing during the delay")
	for i: int in 6:
		ped.step(0.1)
	check(ped.evacuating, "starts running after the reaction delay")
	for i: int in 4:
		ped.step(0.1)
	check(ped.position.distance_to(stopped) > 0.5, "moving: %s" % ped.position)
	for i: int in 80:
		ped.step(0.1)
	check(ped.arrived, "reaches the end of the route")
	check(ped.position.is_equal_approx(Vector3(-6, 0, 8)), "stops at the last point (no gym route): %s" % ped.position)
	check_eq(ped.collision_layer, 1, "still solid (no evac_ghost_index)")
	_free(ped, state)


func test_pedestrian_crosses_to_the_road_middle_first() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, -17), Vector3(10, 0, -17)])
	var ped: Pedestrian = _new_pedestrian(state, points, 4.0)
	ped.evac_route = PackedVector3Array([Vector3(-20, 0, -19.6), Vector3(-20, 0, 0)])
	ped.evac_cross = true
	ped.evac_cross_z = -19.6
	ped.run_speed = 2.0
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	ped.step(0.1)
	check(ped.evacuating, "running")
	check(ped.evac_route[0].is_equal_approx(Vector3(4, 0, -19.6)), "first crosses at its own x: %s" % ped.evac_route[0])
	for i: int in 6:
		ped.step(0.1)
	check(absf(ped.position.x - 4.0) < 0.001, "straight across the lanes, no diagonal: %s" % ped.position)
	for i: int in 20:
		ped.step(0.1)
	check(absf(ped.position.z + 19.6) < 0.001 and ped.position.x < 4.0, "then along the middle: %s" % ped.position)
	_free(ped, state)


func test_pedestrian_without_route_stays_put_when_called() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	for i: int in 30:
		ped.step(0.1)
	check(not ped.evacuating, "no evac_route: no running")
	check(ped.position.is_equal_approx(Vector3.ZERO), "stays where they are: %s" % ped.position)
	_free(ped, state)


## A pedestrian that runs from x = 0 along evac_route to (-4, 0, 0) in front of the gym
## doorway (the "gate" is point 1, from where they have no collision), and on along
## gym_route: the doorway (-4, 0, 1), inside (-4, 0, 3), the seat at (-2, 0, 5).
func _new_gym_pedestrian(state: Node) -> Pedestrian:
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.evac_route = PackedVector3Array([Vector3(-2, 0, 0), Vector3(-3, 0, 0), Vector3(-4, 0, 0)])
	ped.evac_ghost_index = 1
	ped.run_speed = 4.5
	ped.gym_route = PackedVector3Array([Vector3(-4, 0, 1), Vector3(-4, 0, 3), Vector3(-2, 0, 3), Vector3(-2, 0, 5)])
	ped.gym_walk_speed = 2.0
	ped.seat_yaw = PI
	return ped


func test_pedestrian_runs_straight_into_the_gym_and_sits() -> void:
	var state: Node = GameStateScript.new()
	var ped: Pedestrian = _new_gym_pedestrian(state)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	ped.step(0.1)
	check(ped.evacuating, "running")
	check_eq(ped.collision_layer, 1, "solid on the street")
	var top_speed: float = 0.0
	var top_run: float = 0.0
	for i: int in 8:
		ped.step(0.05)
		top_speed = maxf(top_speed, ped.speed)
		top_run = maxf(top_run, ped.run_amount)
	check(top_speed > 2.0, "picks up speed: %s" % top_speed)
	check(top_run > 0.3, "running gait: %s" % top_run)
	for i: int in 100:
		if ped.position.x <= -2.0:
			break
		ped.step(0.05)
	ped.step(0.05)
	check_eq(ped.collision_layer, 0, "no collision past the gate point")
	var entered: bool = false
	for i: int in 200:
		ped.step(0.05)
		entered = entered or ped.entering_gym
		if ped.arrived:
			check(ped.entering_gym, "never waits at the end of evac_route")
	check(entered, "went into the gym")
	check(ped.seated, "reached the seat")
	check(ped.position.is_equal_approx(Vector3(-2, 0, 5)), "sits at the end of gym_route: %s" % ped.position)
	check(ped.sit_amount >= 1.0, "fully seated: %s" % ped.sit_amount)
	check(absf(angle_difference(ped.rotation.y, PI)) < 0.05, "faces seat_yaw: %s" % ped.rotation.y)
	check_eq(ped.collision_layer, 0, "seated without collision")
	_free(ped, state)


func test_pedestrian_slows_to_a_walk_at_the_doorway() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.evac_route = PackedVector3Array([Vector3(-30, 0, 0)])
	ped.run_speed = 5.0
	ped.gym_route = PackedVector3Array([Vector3(-31, 0, 0), Vector3(-40, 0, 0)])
	ped.gym_walk_speed = 1.8
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	for i: int in 40:
		ped.step(0.05)
	check(absf(ped.speed - 5.0) < 0.01, "full speed on the way: %s" % ped.speed)
	check(is_equal_approx(ped.run_amount, 1.0), "full running gait")
	while not ped.entering_gym:
		ped.step(0.05)
	check(ped.speed < 2.3, "slowed down for the doorway: %s" % ped.speed)
	ped.step(0.5)
	check(ped.run_amount < 0.1, "walking inside: %s" % ped.run_amount)
	_free(ped, state)


func test_pedestrian_skips_route_points_behind_them() -> void:
	var state: Node = GameStateScript.new()
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points, 12.0)
	# They stand at x = 12; the route runs towards +X from x = 0.
	ped.evac_route = PackedVector3Array([Vector3(2, 0, 0), Vector3(8, 0, 0), Vector3(16, 0, 0), Vector3(30, 0, 0)])
	ped.evac_ghost_index = 3
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	ped.step(0.05)
	check_eq(ped.evac_route.size(), 2, "the two points behind them dropped: %s" % ped.evac_route)
	check_eq(ped.evac_ghost_index, 1, "ghost index moved with the route")
	check(ped.position.x > 12.0, "runs on, not back: %s" % ped.position)
	_free(ped, state)


func test_running_steps_round_a_stopped_car() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = (load("res://scenes/props/moving_car.tscn") as PackedScene).instantiate()
	car.route = PackedVector3Array([Vector3(-20, 0, 0), Vector3(20, 0, 0)])
	car.start_offset = 20.0
	car.state = state
	state.set_phase(GameStateScript.Phase.MITIGATION)
	_add(car)
	var points: PackedVector3Array = PackedVector3Array([Vector3(-5, 0, 0.3), Vector3(-6, 0, 0.3)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	# The middle point lies on the car: it is skipped.
	ped.evac_route = PackedVector3Array([Vector3(0, 0, 0.3), Vector3(5, 0, 0.3)])
	ped.run_speed = 4.0
	ped.cars = [car]
	ped.start_evacuation()
	var min_side: float = 100.0
	for i: int in 80:
		ped.step(0.05)
		var local: Vector3 = car.transform.affine_inverse() * ped.position
		if absf(local.x) < 1.5:
			min_side = minf(min_side, absf(local.z))
	check(ped.arrived, "got past the car: %s" % ped.position)
	check(min_side >= 0.9, "never inside the car: %s" % min_side)
	car.get_parent().remove_child(car)
	car.free()
	_free(ped, state)


func test_run_gait_differs_from_the_walk() -> void:
	var model: Node3D = (load("res://assets/models/people/ped_office_man.glb") as PackedScene).instantiate()
	var rig: HumanRig = HumanRig.new()
	check(rig.setup(model), "rig found")
	var spine: int = rig.skeleton.find_bone(&"Spine")
	var fore: int = rig.skeleton.find_bone(&"ForearmL")
	var thigh: int = rig.skeleton.find_bone(&"ThighL")
	var shin: int = rig.skeleton.find_bone(&"ShinL")
	var walk_lean: float = 0.0
	var walk_elbow: float = 0.0
	var walk_thigh: float = 0.0
	var walk_shin: float = 0.0
	var run_lean: float = 0.0
	var run_elbow: float = 0.0
	var run_thigh: float = 0.0
	var run_shin: float = 0.0
	for k: int in 16:
		var phase: float = TAU * k / 16.0
		rig.apply(phase, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0)
		walk_lean = maxf(walk_lean, rig.skeleton.get_bone_pose_rotation(spine).get_euler().x)
		walk_elbow = maxf(walk_elbow, -rig.skeleton.get_bone_pose_rotation(fore).get_euler().x)
		walk_thigh = maxf(walk_thigh, -rig.skeleton.get_bone_pose_rotation(thigh).get_euler().x)
		walk_shin = maxf(walk_shin, rig.skeleton.get_bone_pose_rotation(shin).get_euler().x)
		rig.apply(phase, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0)
		run_lean = maxf(run_lean, rig.skeleton.get_bone_pose_rotation(spine).get_euler().x)
		run_elbow = maxf(run_elbow, -rig.skeleton.get_bone_pose_rotation(fore).get_euler().x)
		run_thigh = maxf(run_thigh, -rig.skeleton.get_bone_pose_rotation(thigh).get_euler().x)
		run_shin = maxf(run_shin, rig.skeleton.get_bone_pose_rotation(shin).get_euler().x)
	check(run_lean > walk_lean + 0.15, "leans forward running: %s vs %s" % [run_lean, walk_lean])
	check(run_elbow > 1.3 and run_elbow > walk_elbow + 0.8, "elbows bent ~90 degrees: %s vs %s" % [run_elbow, walk_elbow])
	check(run_thigh > walk_thigh + 0.4, "high knee lift: %s vs %s" % [run_thigh, walk_thigh])
	check(run_shin > walk_shin + 0.8, "strong back-kick: %s vs %s" % [run_shin, walk_shin])
	model.free()


func test_run_cadence_follows_the_speed() -> void:
	check(Pedestrian.run_cadence(4.0) >= 2.8 and Pedestrian.run_cadence(4.0) <= 3.2, "about 3 steps/s at 4 m/s")
	check(Pedestrian.run_cadence(5.5) > Pedestrian.run_cadence(3.8), "faster runners step quicker")
	check_eq(Pedestrian.run_blend(1.5), 0.0, "walking pace: walk gait")
	check_eq(Pedestrian.run_blend(4.0), 1.0, "running pace: run gait")
	check(Pedestrian.run_blend(2.4) > 0.0 and Pedestrian.run_blend(2.4) < 0.5, "slow jog: a hurried walk")


func test_pedestrian_without_game_state_just_walks() -> void:
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.waypoints = PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0)])
	ped.walk_speed = 1.0
	_add(ped)
	ped.step(0.5)
	check(not ped.is_sheltering(), "no GameState: never shelters")
	check(ped.position.x > 0.4, "walks")
	ped.get_parent().remove_child(ped)
	ped.free()


func test_avatar_switches_to_the_coat() -> void:
	var state: Node = GameStateScript.new()
	var avatar: PlayerAvatar = AvatarScene.instantiate()
	avatar.state = state
	_add(avatar)
	check(not avatar.wearing_coat, "indoor clothes at the start")
	check(avatar.plain_model.visible and not avatar.coat_model.visible, "plain model shown")
	state.put_on_coat()
	check(avatar.wearing_coat, "coat after put_on_coat")
	check(avatar.coat_model.visible and not avatar.plain_model.visible, "coat model shown")
	state.reset_run()
	check(not avatar.wearing_coat, "a new run takes the coat off")
	_free(avatar, state)


func test_avatar_already_in_coat_at_ready() -> void:
	var state: Node = GameStateScript.new()
	state.put_on_coat()
	var avatar: PlayerAvatar = AvatarScene.instantiate()
	avatar.state = state
	_add(avatar)
	check(avatar.wearing_coat, "coat already on when the scene loads")
	_free(avatar, state)


func test_avatar_meshes_are_mirror_only() -> void:
	var state: Node = GameStateScript.new()
	var avatar: PlayerAvatar = AvatarScene.instantiate()
	avatar.state = state
	_add(avatar)
	var meshes: Array[Node] = avatar.find_children("*", "GeometryInstance3D", true, false)
	check(meshes.size() >= 2, "both models have meshes")
	for node: Node in meshes:
		var geom: GeometryInstance3D = node as GeometryInstance3D
		check_eq(geom.layers, PlayerAvatar.AVATAR_LAYER_BIT, "avatar mesh on layer 11 only")
		check_eq(geom.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "no shadow")
	_free(avatar, state)


func test_cameras_split_the_avatar_layer() -> void:
	var player: Node = (load("res://scenes/player/player.tscn") as PackedScene).instantiate()
	var camera: Camera3D = player.get_node("Head/Camera3D") as Camera3D
	check_eq(camera.cull_mask & PlayerAvatar.AVATAR_LAYER_BIT, 0, "player camera skips the avatar layer")
	check(camera.cull_mask & 1 != 0, "player camera sees the world")
	player.free()
	var mirror: Node = (load("res://scenes/props/mirror.tscn") as PackedScene).instantiate()
	var mirror_camera: Camera3D = mirror.get_node("SubViewport/MirrorCamera") as Camera3D
	check(mirror_camera.cull_mask & PlayerAvatar.AVATAR_LAYER_BIT != 0, "mirror sees the avatar")
	check_eq(mirror_camera.cull_mask & (1 << 11), 0, "mirror skips the first-person hand layer")
	mirror.free()
