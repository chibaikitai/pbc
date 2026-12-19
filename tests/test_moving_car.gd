extends "res://tests/unit_test_base.gd"
## Moving cars in the town (MovingCar): driving along the lane and wrapping round, the
## quake stop with hazard lights, start_evacuation(), and stopping for someone in the way.
## Autoloads are not loaded in --script mode, so each test hands the car its own
## GameState instance.

const GameStateScript = preload("res://autoloads/game_state.gd")
const CarScene: PackedScene = preload("res://scenes/props/moving_car.tscn")


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _free(nodes: Array[Node], state: Node) -> void:
	for node: Node in nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
	state.free()


## A car on a 100 m lane along +X at 36 km/h (10 m/s), no player to look out for.
func _new_car(state: Node, offset: float = 0.0) -> MovingCar:
	var car: MovingCar = CarScene.instantiate()
	car.state = state
	car.route = PackedVector3Array([Vector3(0, 0, 0), Vector3(100, 0, 0)])
	car.speed_kmh = 36.0
	car.start_offset = offset
	car.hide_beyond = 0.0
	car.player = Node3D.new()
	car.player.position = Vector3(0, 0, 500)
	_add(car.player)
	_add(car)
	var people: Array[Node3D] = [car.player]
	var cars: Array[MovingCar] = []
	car.watch(people, cars)
	return car


func _drive(car: MovingCar, seconds: float) -> void:
	for i: int in int(round(seconds / 0.1)):
		car.step(0.1)


func test_drives_along_the_lane_and_wraps() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state, 10.0)
	check(car.position.is_equal_approx(Vector3(10, 0, 0)), "starts 10 m along: %s" % car.position)
	check(absf(car.rotation.y) < 0.01, "faces +X (the model's front) along the lane")
	check(car.model != null and car.indicators != null, "model and indicators made")
	check(not car.indicators.visible, "no hazards while driving")
	_drive(car, 2.0)
	check(absf(car.position.x - 30.0) < 0.2, "10 m/s for 2 s: %s" % car.position)
	_drive(car, 8.0)
	check(absf(car.position.x - 10.0) < 0.5, "passed the end and came back round: %s" % car.position)
	check(absf(car.position.z) < 0.01, "stays in the lane")
	_free([car, car.player], state)


func test_route_facing_minus_z() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = CarScene.instantiate()
	car.state = state
	car.route = PackedVector3Array([Vector3(0, 0, 50), Vector3(0, 0, -50)])
	car.hide_beyond = 0.0
	_add(car)
	var front: Vector3 = car.transform.basis.x
	check(front.is_equal_approx(Vector3(0, 0, -1)), "the model's front points along the route: %s" % front)
	_free([car], state)


func test_stops_with_hazards_in_the_quake_and_stays_stopped() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	_drive(car, 1.0)
	state.set_phase(GameStateScript.Phase.QUAKE)
	car.step(0.1)
	check(car.abandoned and car.hazards_on(), "the quake stops the car for good")
	check(car.speed > 5.0, "brakes gently, no instant stop: %s" % car.speed)
	_drive(car, 6.0)
	check(car.speed == 0.0, "stopped after a few seconds")
	check(car.lateral < -0.1, "pulled over to the left: %s" % car.lateral)
	var where: Vector3 = car.position
	var blinks: Dictionary = {}
	for i: int in 20:
		car.step(0.05)
		blinks[car.indicators.visible] = true
	check(blinks.has(true) and blinks.has(false), "hazards blink")
	state.set_phase(GameStateScript.Phase.MITIGATION)
	_drive(car, 5.0)
	state.set_phase(GameStateScript.Phase.EVACUATION)
	_drive(car, 5.0)
	check(car.position.is_equal_approx(where), "stays where it stopped after the quake")
	_free([car, car.player], state)


func test_start_evacuation_is_idempotent() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	check(car.is_in_group(&"town_evacuees"), "in the town_evacuees group")
	car.start_evacuation()
	car.start_evacuation()
	_drive(car, 6.0)
	check(car.speed == 0.0 and car.hazards_on(), "stopped with hazards")
	var where: Vector3 = car.position
	car.start_evacuation()
	_drive(car, 3.0)
	check(car.position.is_equal_approx(where), "calling it again changes nothing")
	_free([car, car.player], state)


func test_already_after_the_quake_starts_stopped() -> void:
	var state: Node = GameStateScript.new()
	state.set_phase(GameStateScript.Phase.QUAKE)
	state.set_phase(GameStateScript.Phase.MITIGATION)
	var car: MovingCar = _new_car(state, 20.0)
	_drive(car, 2.0)
	check(car.speed == 0.0 and car.position.is_equal_approx(Vector3(20, 0, 0)), "never moves: %s" % car.position)
	_free([car, car.player], state)


func test_stops_for_the_player_in_the_lane() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	# Standing in the middle of the road: no room to pass.
	car.player.position = Vector3(30, 0, 1.0)
	_drive(car, 8.0)
	check(car.speed < 0.05, "stopped: %s" % car.speed)
	var front: float = car.position.x + 2.38
	check(front < 30.0 and front > 26.0, "stopped a little before the player: front at %s" % front)
	# The player walks away: the car drives on.
	car.player.position = Vector3(30, 0, 50)
	_drive(car, 3.0)
	check(car.speed > 3.0, "drives on: %s" % car.speed)
	_free([car, car.player], state)


func test_passes_someone_at_the_road_edge() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	# On the left edge (-Z is left when heading +X), a little inside the car's width.
	car.player.position = Vector3(40, 0, -1.0)
	var min_gap: float = INF
	for i: int in 80:
		car.step(0.1)
		if absf(car.position.x - 40.0) < 2.5:
			min_gap = minf(min_gap, absf(car.position.z - car.player.position.z))
	check(car.position.x > 40.0, "got past: %s" % car.position)
	check(min_gap > 1.2, "moved over to keep clear: %s" % min_gap)
	_free([car, car.player], state)


func test_keeps_its_distance_to_a_stopped_car() -> void:
	var state: Node = GameStateScript.new()
	var front_car: MovingCar = _new_car(state, 40.0)
	front_car.start_evacuation()
	var back_car: MovingCar = _new_car(state, 0.0)
	var people: Array[Node3D] = [back_car.player]
	var cars: Array[MovingCar] = [front_car]
	back_car.watch(people, cars)
	for i: int in 120:
		front_car.step(0.1)
		back_car.step(0.1)
	var gap: float = front_car.position.x - back_car.position.x - 4.76
	check(back_car.speed < 0.05, "the car behind stopped: %s" % back_car.speed)
	check(gap > 1.0 and gap < 6.0, "with a gap: %s m" % gap)
	_free([front_car, front_car.player, back_car, back_car.player], state)


## A pedestrian crossing the road waits for a car coming along it and walks on once it
## has passed: they never walk into it.
func test_pedestrian_waits_for_a_passing_car() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	var ped: Pedestrian = (load("res://scenes/props/pedestrian.tscn") as PackedScene).instantiate()
	ped.state = state
	ped.waypoints = PackedVector3Array([Vector3(14, 0, 2.2), Vector3(14, 0, -30)])
	ped.walk_speed = 1.3
	ped.cars = [car]
	_add(ped)
	# The car does not look out for them here: only the pedestrian gives way.
	var waited: bool = false
	var overlap: bool = false
	for i: int in 150:
		car.step(0.1)
		ped.step(0.1)
		waited = waited or ped.waiting_for_car
		var local: Vector3 = car.transform.affine_inverse() * ped.position
		if absf(local.x) < MovingCar.SIZES[car.variant].x + 0.2 and absf(local.z) < MovingCar.SIZES[car.variant].y + 0.2:
			overlap = true
	check(waited, "waited at the edge of the road")
	check(not overlap, "never walked into the car")
	check(ped.position.z < -5.0, "crossed once it had passed: %s" % ped.position)
	_free([car, car.player, ped], state)


func test_pedestrian_does_not_wait_for_a_car_in_another_lane() -> void:
	var state: Node = GameStateScript.new()
	var car: MovingCar = _new_car(state)
	var ped: Pedestrian = (load("res://scenes/props/pedestrian.tscn") as PackedScene).instantiate()
	ped.state = state
	# Walking along the road edge, 2.5 m beside the car's lane.
	ped.waypoints = PackedVector3Array([Vector3(30, 0, -2.5), Vector3(0, 0, -2.5)])
	ped.cars = [car]
	_add(ped)
	var waited: bool = false
	for i: int in 60:
		car.step(0.1)
		ped.step(0.1)
		waited = waited or ped.waiting_for_car
	check(not waited, "walks on beside the traffic")
	_free([car, car.player, ped], state)
