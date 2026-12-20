extends "res://tests/unit_test_base.gd"
## TownEvacuation starts the town crowd's evacuation when the player steps out of the
## apartment building after the quake. Autoloads are not loaded in --script mode, so each
## test hands the controller its own GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
const ControllerScene: PackedScene = preload("res://scenes/world/town_evacuation.tscn")
const PedestrianScene: PackedScene = preload("res://scenes/props/pedestrian.tscn")

var _fired: int = 0


func _on_started() -> void:
	_fired += 1


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _new_controller(state: Node) -> TownEvacuation:
	var controller: TownEvacuation = ControllerScene.instantiate()
	controller.state = state
	_fired = 0
	controller.evacuation_started.connect(_on_started)
	_add(controller)
	return controller


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _new_player() -> CharacterBody3D:
	var player: CharacterBody3D = CharacterBody3D.new()
	var head: Node3D = Node3D.new()
	head.name = "Head"
	player.add_child(head)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	head.add_child(camera)
	return player


## True if the point (neighbourhood space) is inside one of the trigger boxes.
func _covered(controller: TownEvacuation, point: Vector3) -> bool:
	for child: Node in controller.get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null:
			continue
		var box: BoxShape3D = shape_node.shape as BoxShape3D
		var local: Vector3 = point - shape_node.position
		if absf(local.x) <= box.size.x / 2.0 and absf(local.y) <= box.size.y / 2.0 \
				and absf(local.z) <= box.size.z / 2.0:
			return true
	return false


func test_does_not_fire_before_or_during_the_quake() -> void:
	var state: Node = GameStateScript.new()
	var controller: TownEvacuation = _new_controller(state)
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	check(not controller.started, "PREP: walking out does nothing")
	state.set_phase(GameStateScript.Phase.QUAKE)
	controller._on_body_entered(player)
	check(not controller.started, "QUAKE: nothing")
	check_eq(_fired, 0, "no signal")
	player.free()
	_free(controller)
	state.free()


func test_fires_once_when_the_player_leaves_after_the_quake() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.QUAKE)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var controller: TownEvacuation = _new_controller(state)
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	check(controller.started, "started after the quake")
	check_eq(_fired, 1, "evacuation_started emitted")
	controller._on_body_entered(player)
	state.set_phase(GameStateScript.Phase.EVACUATION)
	controller.player_left_building()
	check_eq(_fired, 1, "fires only once")
	player.free()
	_free(controller)
	state.free()


func test_fires_in_the_evacuation_phase_too() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.EVACUATION)
	var controller: TownEvacuation = _new_controller(state)
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	check_eq(_fired, 1, "EVACUATION counts as after the quake")
	player.free()
	_free(controller)
	state.free()


func test_ignores_other_bodies() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var controller: TownEvacuation = _new_controller(state)
	var walker: Pedestrian = PedestrianScene.instantiate()
	controller._on_body_entered(walker)
	var plain_body: CharacterBody3D = CharacterBody3D.new()
	controller._on_body_entered(plain_body)
	var wall: StaticBody3D = StaticBody3D.new()
	controller._on_body_entered(wall)
	check(not controller.started, "pedestrians, cameraless bodies and walls do not count")
	check_eq(_fired, 0, "no signal")
	walker.free()
	plain_body.free()
	wall.free()
	_free(controller)
	state.free()


func test_signal_starts_a_pedestrian() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var controller: TownEvacuation = _new_controller(state)
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.state = state
	ped.waypoints = PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0)])
	ped.evac_route = PackedVector3Array([Vector3(0, 0, 5)])
	_add(ped)
	controller.evacuation_started.connect(ped.start_evacuation)
	check(ped.has_method(TownEvacuation.START_METHOD), "pedestrians implement start_evacuation()")
	check_eq(Pedestrian.EVACUEE_GROUP, TownEvacuation.EVACUEE_GROUP, "same group name")
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	check(ped.evacuation_called, "pedestrian told to evacuate")
	ped.step(0.1)
	check(ped.evacuating, "and runs (no reaction delay)")
	player.free()
	_free(ped)
	_free(controller)
	state.free()


func test_trigger_covers_the_town_and_the_ground_floor() -> void:
	var controller: TownEvacuation = ControllerScene.instantiate()
	check_eq(controller.collision_mask & 1, 1, "sees the player (layer 1)")
	check_eq(controller.collision_layer, 0, "is not hit by anything")
	# The building's ground floor (neighbourhood space): the 1F lobby, the vestibule, the
	# stairs exit next to the elevator. Reaching it after the quake starts the crowd.
	for inside: Vector3 in [Vector3(1.1, 1.0, -5.5), Vector3(1.1, 1.0, -8.5), Vector3(4.0, 1.0, -4.7),
			Vector3(1.1, 1.0, -9.9)]:
		check(_covered(controller, inside), "ground floor is inside the trigger: %s" % inside)
	# The upper floors never count: 2F (player body centre about 3.9 m up) and the 6F flat.
	check(not _covered(controller, Vector3(1.1, 3.9, -5.5)), "2F does not count")
	check(not _covered(controller, Vector3(0.0, 16.0, -20.0)), "upper floors do not count")
	# The street just outside the archway, the main road, the side road, the gym area.
	for outside: Vector3 in [Vector3(1.1, 1.0, -11.0), Vector3(0.0, 1.0, -18.0), Vector3(-36.0, 1.0, 0.0),
			Vector3(0.0, 1.0, 42.5), Vector3(8.0, 1.0, 66.0), Vector3(-20.0, 1.0, 10.0)]:
		check(_covered(controller, outside), "town is inside the trigger: %s" % outside)
	controller.free()


## A time slip starts the town over: the crowd is back at the start of their loops, walking
## again (although it is after the quake), and the evacuation can start again.
func test_time_slip_resets_the_crowd() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var controller: TownEvacuation = _new_controller(state)
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.state = state
	ped.waypoints = PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0)])
	ped.evac_route = PackedVector3Array([Vector3(0, 0, 5), Vector3(0, 0, 20)])
	ped.evac_ghost_index = 1
	ped.gym_route = PackedVector3Array([Vector3(0, 0, 22)])
	ped.start_offset = 1.0
	_add(ped)
	var stood_at: Vector3 = ped.position
	check(ped.position.is_equal_approx(Vector3(1, 0, 0)), "starts 1 m along the loop: %s" % ped.position)
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	ped.start_evacuation()
	for i: int in 600:
		ped.step(0.05)
	check(ped.evacuating and ped.entering_gym, "ran to the school and into the gym")
	check(ped.position.distance_to(stood_at) > 5.0, "far from where they stood")
	check_eq(ped.collision_layer, 0, "a ghost past the gate")
	ped.reset_after_time_slip()
	check(ped.position.is_equal_approx(stood_at), "back at the start of the loop")
	check(not ped.evacuation_called and not ped.evacuating and not ped.entering_gym and not ped.seated,
			"waiting for the call again")
	check(ped.walking_again, "walking their loop again")
	ped.step(1.0)
	check(ped.position.distance_to(stood_at) > 0.5, "walks on after the quake: %s" % ped.position)
	check(absf(ped.position.z) < 0.01, "along the loop")
	check(ped.collision_layer != 0, "solid again")
	check_eq(ped.evac_route.size(), 2, "the whole route again")
	controller.reset_after_time_slip()
	check(not controller.started, "the evacuation can start again")
	controller.player_left_building()
	check(controller.started, "and it does")
	ped.start_evacuation()
	check(not ped.walking_again, "stops walking when called")
	ped.step(0.1)
	check(ped.evacuating, "runs again after the slip")
	player.free()
	_free(ped)
	_free(controller)
	state.free()


func test_reset_before_any_evacuation_walks_again() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.state = state
	ped.waypoints = PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0)])
	_add(ped)
	var at: Vector3 = ped.position
	ped.step(1.0)
	check(ped.position.is_equal_approx(at), "after the quake they stand still")
	ped.reset_after_time_slip()
	check(ped.position.is_equal_approx(at), "a pedestrian who never ran starts at the same place")
	ped.step(1.0)
	check(ped.position.distance_to(at) > 0.5, "and walks again after the slip")
	_free(ped)
	state.free()


## After a time slip the trigger's overlap list is stale (the player stood in the town and was
## moved back into the building): a phase change must not start the crowd until the player
## walks into the trigger again.
func test_after_a_slip_only_walking_in_again_starts_the_crowd() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.EVACUATION)
	var controller: TownEvacuation = _new_controller(state)
	var player: CharacterBody3D = _new_player()
	controller._on_body_entered(player)
	check(controller.started, "started when the player came down")
	controller.reset_after_time_slip()
	check(not controller.started and controller._wait_for_entry, "waits for the player after the slip")
	state.set_phase(GameStateScript.Phase.MITIGATION)
	state.set_phase(GameStateScript.Phase.EVACUATION)
	check(not controller.started, "the rewind's phase changes do not start it")
	controller._on_body_entered(player)
	check(controller.started and not controller._wait_for_entry, "walking in again does")
	player.free()
	_free(controller)
	state.free()
## While a mission screen or a phone notification is open the crowd is held still
## (ScreenFlow -> TownEvacuation.hold_crowd -> Pedestrian.set_held); released, they carry on.
func test_held_pedestrian_does_not_move() -> void:
	var state: Node = GameStateScript.new()
	var ped: Pedestrian = PedestrianScene.instantiate()
	ped.state = state
	ped.waypoints = PackedVector3Array([Vector3(0, 0, 0), Vector3(20, 0, 0)])
	_add(ped)
	var at: Vector3 = ped.position
	ped.set_held(true)
	check(ped.held, "held")
	ped._physics_process(1.0)
	check(ped.position.is_equal_approx(at), "does not move while held: %s" % ped.position)
	ped.set_held(false)
	check(not ped.held, "released")
	ped.step(1.0)
	check(ped.position.x > at.x + 0.5, "walks on once released: %s" % ped.position)
	_free(ped)
	state.free()


func test_hold_crowd_outside_the_tree_is_harmless() -> void:
	var controller: TownEvacuation = ControllerScene.instantiate()
	controller.hold_crowd(true)
	controller.hold_crowd(false)
	check(true, "no error")
	controller.free()
