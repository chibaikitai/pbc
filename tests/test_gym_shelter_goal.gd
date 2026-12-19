extends "res://tests/unit_test_base.gd"
## Walking into the gym hall (its doors stand open) after the quake is the Game Clear
## (GymShelterGoal). Autoloads are not loaded in --script mode, so each test hands in its
## own GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")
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
	var goal: GymShelterGoal = GoalScene.instantiate()
	goal.state = state
	_add(goal)
	return goal


func _free_goal(goal: GymShelterGoal) -> void:
	var state: Node = goal.state
	goal.get_parent().remove_child(goal)
	goal.free()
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


func test_nothing_before_the_quake() -> void:
	for phase: int in [GameStateScript.Phase.PREP, GameStateScript.Phase.QUAKE]:
		var goal: GymShelterGoal = _new_goal(phase)
		check(not goal.is_ready_to_clear(), "not ready in phase %d" % phase)
		goal.reach()
		check_eq(_completed, 0, "no Game Clear in phase %d" % phase)
		check_eq(goal.state.get(&"current_phase"), phase, "phase unchanged")
		_free_goal(goal)


func test_walking_in_during_mitigation_clears_once() -> void:
	var goal: GymShelterGoal = _new_goal(GameStateScript.Phase.MITIGATION)
	check(goal.is_ready_to_clear(), "ready right after the quake (the doors stand open)")
	goal.reach()
	goal.reach()
	check_eq(_completed, 1, "evacuation_completed emitted once")
	check_eq(goal.state.get(&"current_phase"), GameStateScript.Phase.EVACUATION, "phase becomes EVACUATION")
	check(not goal.is_ready_to_clear(), "done")
	_free_goal(goal)


func test_walking_in_during_evacuation_clears_once() -> void:
	var goal: GymShelterGoal = _new_goal(GameStateScript.Phase.EVACUATION)
	goal.reach()
	goal.reach()
	check_eq(_completed, 1, "evacuation_completed emitted once")
	_free_goal(goal)


func test_only_the_player_triggers_it() -> void:
	var player: CharacterBody3D = _new_player()
	var walker: CharacterBody3D = CharacterBody3D.new()
	check(GymShelterGoal.is_player(player), "the first-person player")
	check(not GymShelterGoal.is_player(walker), "a body without the player camera")
	player.free()
	walker.free()
