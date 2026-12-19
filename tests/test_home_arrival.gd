extends "res://tests/unit_test_base.gd"
## The game starts outside the apartment building; the "go to your home" objective shows until
## the player walks into their flat (HomeArrival, scenes/world/home_arrival.tscn).
## Autoloads are not loaded in --script mode, so these tests never touch GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
const ArrivalScene: PackedScene = preload("res://scenes/world/home_arrival.tscn")
const TownEvacuationScene: PackedScene = preload("res://scenes/world/town_evacuation.tscn")
const LEVEL_PATH: String = "res://scenes/world/apartment_1k.tscn"
## Geometry/Neighborhood sits this far below the 6F floor (world y).
const NEIGHBORHOOD_Y: float = -14.9

var _arrived: int = 0


func _on_arrived() -> void:
	_arrived += 1


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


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


## The origin of a node's transform in apartment_1k.tscn (read as text: the level's scripts
## need the GameState autoload, which --script mode does not load).
func _level_origin(node_name: String) -> Vector3:
	var text: String = FileAccess.get_file_as_string(LEVEL_PATH)
	var header: int = text.find('[node name="%s" parent="."' % node_name)
	if header < 0:
		return Vector3(INF, INF, INF)
	var line_start: int = text.find("\ntransform = Transform3D(", header)
	var line_end: int = text.find(")", line_start)
	var numbers: PackedStringArray = text.substr(line_start, line_end - line_start).get_slice("(", 1).split(",")
	return Vector3(numbers[9].to_float(), numbers[10].to_float(), numbers[11].to_float())


func _in_box(owner_origin: Vector3, shape_node: CollisionShape3D, point: Vector3) -> bool:
	var box: BoxShape3D = shape_node.shape as BoxShape3D
	var local: Vector3 = point - owner_origin - shape_node.position
	return absf(local.x) <= box.size.x / 2.0 and absf(local.y) <= box.size.y / 2.0 \
			and absf(local.z) <= box.size.z / 2.0


func _covered_by_town(point_in_neighborhood: Vector3) -> bool:
	var controller: Node = TownEvacuationScene.instantiate()
	var covered: bool = false
	for child: Node in controller.get_children():
		if child is CollisionShape3D and _in_box(Vector3.ZERO, child as CollisionShape3D, point_in_neighborhood):
			covered = true
	controller.free()
	return covered


func test_go_home_shows_only_in_prep_before_arriving() -> void:
	var phase: Dictionary = GameStateScript.Phase
	check(HomeArrival.go_home_pending(phase.PREP, false), "PREP, not home: go home")
	check(not HomeArrival.go_home_pending(phase.PREP, true), "PREP, home: go-home line hidden")
	for later: int in [phase.QUAKE, phase.MITIGATION, phase.EVACUATION]:
		check(not HomeArrival.go_home_pending(later, false), "never after PREP (%d)" % later)


func test_player_walking_in_fires_once() -> void:
	var arrival: HomeArrival = ArrivalScene.instantiate()
	_add(arrival)
	_arrived = 0
	arrival.arrived.connect(_on_arrived)
	check(not arrival.reached, "not home at the start")
	check(arrival.is_in_group(HomeArrival.GROUP), "the level controller finds it by group")
	# A body without a first-person camera (a pedestrian) does not count.
	var walker: CharacterBody3D = CharacterBody3D.new()
	arrival.body_entered.emit(walker)
	check_eq(_arrived, 0, "not the player")
	var player: CharacterBody3D = _new_player()
	arrival.body_entered.emit(player)
	check(arrival.reached, "home")
	check_eq(_arrived, 1, "arrived once")
	arrival.body_entered.emit(player)
	check_eq(_arrived, 1, "walking in again does not repeat it")
	walker.free()
	player.free()
	_free(arrival)


func test_trigger_watches_the_player_layer_only() -> void:
	var arrival: HomeArrival = ArrivalScene.instantiate()
	check_eq(arrival.collision_mask, 1, "sees the player (layer 1)")
	check_eq(arrival.collision_layer, 0, "is not hit by anything")
	check(not arrival.monitorable, "not monitorable")
	arrival.free()


func test_game_starts_outside_and_the_trigger_is_in_the_flat() -> void:
	var start: Vector3 = _level_origin("Player")
	check(start.y < NEIGHBORHOOD_Y + 0.5, "the player starts at street level, not on 6F: %s" % start)
	var on_street: Vector3 = start - Vector3(0.0, NEIGHBORHOOD_Y, 0.0) + Vector3(0.0, 1.0, 0.0)
	check(_covered_by_town(on_street), "the start is outside the building, in the town: %s" % start)
	# Across the main road (z -16.1 .. -23.1) from the entrance archway (x 0, z -9.8), on the
	# 1019 store's forecourt (z -23.3 .. -29.7), off the road and clear of the parked cars.
	check(start.z < -23.4 and start.z > -29.5, "on the store forecourt across the road: %s" % start)
	check(absf(start.x) < 8.0 and start.x > 2.4, "opposite the entrance, east of the parked cars: %s" % start)
	var origin: Vector3 = _level_origin("HomeArrival")
	var arrival: HomeArrival = ArrivalScene.instantiate()
	var shape: CollisionShape3D = arrival.get_node("Trigger") as CollisionShape3D
	# 6F: the flat's hallway past the genkan step; not the corridor outside the front door (z -4.22).
	check(_in_box(origin, shape, Vector3(0.0, 1.0, -2.6)), "covers the hallway")
	check(not _in_box(origin, shape, Vector3(0.0, 1.0, -4.9)), "not the corridor outside the door")
	check(not _in_box(origin, shape, start + Vector3(0.0, 1.0, 0.0)), "not the start")
	arrival.free()


func test_go_home_text() -> void:
	check_eq(GameText.get_text("objective.go_home"), "Go to your home: Room 601, 6F", "go home")
	for key: String in ["objective.go_home"]:
		var text: String = GameText.get_text(key)
		for i: int in text.length():
			check(text.unicode_at(i) < 128, "%s is plain ASCII (web font)" % key)
