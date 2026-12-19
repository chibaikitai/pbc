extends "res://tests/unit_test_base.gd"
## The school gym doors (GymDoor) stand open: the evacuees run straight in and the player
## walks in after the quake. They are not interactable and never end the run.

const GymDoorScene: PackedScene = preload("res://scenes/props/gym_door.tscn")


func _new_door(start_open: bool) -> GymDoor:
	var door: GymDoor = GymDoorScene.instantiate()
	door.animate = false
	door.start_open = start_open
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(door)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not door.is_inside_tree():
		door.notification(Node.NOTIFICATION_READY)
	return door


func _free_door(door: GymDoor) -> void:
	door.get_parent().remove_child(door)
	door.free()


func test_the_scene_starts_open() -> void:
	var door: GymDoor = GymDoorScene.instantiate()
	check(door.start_open, "start_open set in gym_door.tscn")
	check(not door.has_method(&"get_prompt"), "no interact prompt")
	check_eq(door.collision_layer & 2, 0, "not on the raycast layer")
	door.free()


func test_open_from_the_start() -> void:
	var door: GymDoor = _new_door(true)
	check(door.is_open, "open")
	check(door.collision.disabled, "nothing blocks the doorway")
	check(door.left_leaf.position.x < -2.5 and door.right_leaf.position.x > 2.5, "leaves slid apart")
	_free_door(door)


func test_a_shut_door_opens_once() -> void:
	var door: GymDoor = _new_door(false)
	var opened: Array[int] = [0]
	door.opened.connect(func() -> void: opened[0] += 1)
	check(not door.is_open and not door.collision.disabled, "shut and solid")
	door.open()
	door.open()
	check(door.is_open, "open")
	check_eq(opened[0], 1, "opened emitted once")
	check(door.left_leaf.position.x < -2.5 and door.right_leaf.position.x > 2.5, "leaves slid apart")
	_free_door(door)
