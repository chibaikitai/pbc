extends "res://tests/unit_test_base.gd"
## Walking into the gym hall after the doors are open is the Game Clear (GymShelterGoal).
## Autoloads are not loaded in --script mode, so each test hands in its own GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
const GymDoorScene: PackedScene = preload("res://scenes/props/gym_door.tscn")
const GoalScene: PackedScene = preload("res://scenes/world/gym_shelter_goal.tscn")

var _completed: int = 0


func _on_completed() -> void:
	_completed += 1


func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func _new_goal(phase: int) -> GymShelterGoal:
	var state: Node = GameStateScript.new()
	state.set_phase(phase)
	_completed = 0
	state.evacuation_completed.connect(_on_completed)
	var door: GymDoor = GymDoorScene.instantiate()
	door.animate = false
	door.state = state
	_add(door)
	var goal: GymShelterGoal = GoalScene.instantiate()
	goal.state = state
	goal.door = door
	_add(goal)
	return goal


func _free_goal(goal: GymShelterGoal) -> void:
	var state: Node = goal.state
	var door: GymDoor = goal.door
	for node: Node in [goal, door]:
		node.get_parent().remove_child(node)
		node.free()
	state.free()


func _new_player() -> CharacterBody3D:
	var player: CharacterBody3D = CharacterBody3D.new()
	var head: Node3D = Node3D.new()
	head.name = "Head"
	player.add_child(head)
	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	head.add_child(camera)
	return player


func test_trigger_box_is_inside_the_hall() -> void:
	var goal: GymShelterGoal = GoalScene.instantiate()
	var trigger: CollisionShape3D = goal.get_node(^"Trigger")
	var box: BoxShape3D = trigger.shape as BoxShape3D
	var lo: Vector3 = trigger.position - box.size / 2.0
	var hi: Vector3 = trigger.position + box.size / 2.0
	# Hall (gym model space): x -16.7 .. 16.7, z -10.7 .. 10.75, doorway at z = 11,
	# stage front at x = -12.2.
	check(lo.x >= -12.25 and hi.x <= 16.75, "inside the hall between stage and end wall")
	check(lo.z >= -10.75 and hi.z <= 4.0, "starts several metres inside the doorway")
	check(goal.collision_mask & 1 == 1, "sees the player (layer 1)")
	goal.free()


func test_nothing_before_the_doors_open() -> void:
	var goal: GymShelterGoal = _new_goal(GameStateScript.Phase.EVACUATION)
	check(not goal.is_ready_to_clear(), "doors shut")
	goal.reach()
	check_eq(_completed, 0, "no Game Clear while the doors are shut")
	_free_goal(goal)


func test_walking_in_after_opening_clears_once() -> void:
	var goal: GymShelterGoal = _new_goal(GameStateScript.Phase.MITIGATION)
	goal.door.interact(null)
	check(goal.is_ready_to_clear(), "doors open, phase EVACUATION")
	check_eq(_completed, 0, "opening alone is no Game Clear")
	goal.reach()
	goal.reach()
	check_eq(_completed, 1, "evacuation_completed emitted once")
	check(not goal.is_ready_to_clear(), "done")
	_free_goal(goal)


func test_only_the_player_triggers_it() -> void:
	var player: CharacterBody3D = _new_player()
	var walker: CharacterBody3D = CharacterBody3D.new()
	check(GymShelterGoal.is_player(player), "the first-person player")
	check(not GymShelterGoal.is_player(walker), "a body without the player camera")
	player.free()
	walker.free()
