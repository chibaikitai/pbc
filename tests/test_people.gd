extends "res://tests/unit_test_base.gd"
## Pedestrians (waypoint walking, quake cover, waiting and running to the school once
## start_evacuation() is called, going into the gym and sitting down once its doors
## open) and the mirror-only player avatar (coat switch, render
## layer). Autoloads are not loaded in --script mode, so each test
## hands the node its own GameState instance.

const GameStateScript = preload("res://autoloads/game_state.gd")
const PedestrianScene: PackedScene = preload("res://scenes/props/pedestrian.tscn")
const AvatarScene: PackedScene = preload("res://scenes/player/player_avatar.tscn")
const GymDoorScene: PackedScene = preload("res://scenes/props/gym_door.tscn")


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
	ped.wait_yaw = PI / 2.0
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
	check(ped.position.distance_to(stopped) > 0.1, "moving: %s" % ped.position)
	for i: int in 80:
		ped.step(0.1)
	check(ped.arrived, "reaches the end of the route")
	check(ped.position.is_equal_approx(Vector3(-6, 0, 8)), "waits at the last point: %s" % ped.position)
	for i: int in 20:
		ped.step(0.1)
	check(absf(angle_difference(ped.rotation.y, PI / 2.0)) < 0.05, "turns to wait_yaw: %s" % ped.rotation.y)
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


## A pedestrian that runs from x = 0 to a waiting spot at (-4, 0, 0), with a gym route
## from there: the doorway at (-4, 0, 3) (index 1), the seat at (-2, 0, 5).
func _new_gym_pedestrian(state: Node, door: GymDoor) -> Pedestrian:
	var points: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(10, 0, 0)])
	var ped: Pedestrian = _new_pedestrian(state, points)
	ped.evac_route = PackedVector3Array([Vector3(-4, 0, 0)])
	ped.run_speed = 2.0
	ped.gym_route = PackedVector3Array([Vector3(-4, 0, 1), Vector3(-4, 0, 3), Vector3(-2, 0, 3), Vector3(-2, 0, 5)])
	ped.gym_door_index = 1
	ped.gym_entry_delay = 0.5
	ped.gym_walk_speed = 2.0
	ped.seat_yaw = PI
	ped.gym_door = door
	return ped


func _new_gym_door(state: Node) -> GymDoor:
	var door: GymDoor = GymDoorScene.instantiate()
	door.animate = false
	door.state = state
	_add(door)
	return door


func test_pedestrian_waits_outside_while_the_gym_is_shut() -> void:
	var state: Node = GameStateScript.new()
	var door: GymDoor = _new_gym_door(state)
	var ped: Pedestrian = _new_gym_pedestrian(state, door)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	for i: int in 60:
		ped.step(0.1)
	check(ped.arrived, "reached the waiting spot")
	check(not ped.gym_called and not ped.entering_gym, "doors shut: stays outside")
	check(ped.position.is_equal_approx(Vector3(-4, 0, 0)), "waits at the spot: %s" % ped.position)
	check_eq(ped.collision_layer, 1, "still solid while waiting")
	door.get_parent().remove_child(door)
	door.free()
	_free(ped, state)


func test_pedestrian_walks_in_and_sits_when_the_doors_open() -> void:
	var state: Node = GameStateScript.new()
	var door: GymDoor = _new_gym_door(state)
	var ped: Pedestrian = _new_gym_pedestrian(state, door)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	ped.start_evacuation()
	for i: int in 40:
		ped.step(0.1)
	check(ped.arrived and not ped.entering_gym, "waiting outside")
	door.interact(null)
	check(ped.gym_called, "the doors' opened signal reached the pedestrian")
	for i: int in 3:
		ped.step(0.1)
	check(not ped.entering_gym, "waits out gym_entry_delay first")
	for i: int in 3:
		ped.step(0.1)
	check(ped.entering_gym, "walks in after the delay")
	check_eq(ped.collision_layer, 0, "no collision on the way in")
	for i: int in 60:
		ped.step(0.1)
	check(ped.seated, "reached the seat")
	check(ped.position.is_equal_approx(Vector3(-2, 0, 5)), "sits at the end of gym_route: %s" % ped.position)
	check(ped.sit_amount >= 1.0, "fully seated: %s" % ped.sit_amount)
	check(absf(angle_difference(ped.rotation.y, PI)) < 0.05, "faces seat_yaw: %s" % ped.rotation.y)
	check_eq(ped.collision_layer, 0, "seated without collision")
	door.get_parent().remove_child(door)
	door.free()
	_free(ped, state)


func test_late_runner_goes_straight_in_when_the_doors_are_open() -> void:
	var state: Node = GameStateScript.new()
	var door: GymDoor = _new_gym_door(state)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	door.interact(null)
	var ped: Pedestrian = _new_gym_pedestrian(state, door)
	ped.gym_entry_delay = 5.0
	ped.start_evacuation()
	check(ped.gym_called, "doors already open when called")
	for i: int in 25:
		ped.step(0.1)
	check(ped.arrived, "reached the waiting spot")
	check(ped.entering_gym, "went straight on into the gym, no waiting")
	check(ped.position.z > 0.0, "past the waiting spot: %s" % ped.position)
	for i: int in 40:
		ped.step(0.1)
	check(ped.seated and ped.position.is_equal_approx(Vector3(-2, 0, 5)), "seated: %s" % ped.position)
	door.get_parent().remove_child(door)
	door.free()
	_free(ped, state)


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
