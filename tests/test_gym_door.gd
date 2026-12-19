extends "res://tests/unit_test_base.gd"
## The school gym doors (GymDoor) open the shelter; they no longer end the run. Autoloads are not loaded in --script
## mode, so each test hands the door its own GameState instance.

const GameStateScript = preload("res://autoloads/game_state.gd")
const GymDoorScene: PackedScene = preload("res://scenes/props/gym_door.tscn")

var _completed: int = 0


func _on_completed() -> void:
	_completed += 1


func _new_door(phase: int) -> GymDoor:
	var state: Node = GameStateScript.new()
	state.set_phase(phase)
	_completed = 0
	state.evacuation_completed.connect(_on_completed)
	var door: GymDoor = GymDoorScene.instantiate()
	door.animate = false
	door.state = state
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(door)
	# The runner works before the root enters the tree: run _ready() by hand.
	if not door.is_inside_tree():
		door.notification(Node.NOTIFICATION_READY)
	return door


func _free_door(door: GymDoor) -> void:
	var state: Node = door.state
	door.get_parent().remove_child(door)
	door.free()
	state.free()


func test_locked_before_the_quake() -> void:
	var door: GymDoor = _new_door(GameStateScript.Phase.PREP)
	check_eq(door.get_prompt(), GameText.get_text("prompt.gym_door.locked"), "prompt in PREP")
	door.interact(null)
	check(not door.is_open, "stays shut in PREP")
	check_eq(_completed, 0, "no Game Clear in PREP")
	_free_door(door)


func test_opening_after_the_quake_does_not_end_the_run() -> void:
	var door: GymDoor = _new_door(GameStateScript.Phase.MITIGATION)
	check_eq(door.get_prompt(), GameText.get_text("prompt.gym_door.open"), "prompt after the quake")
	door.interact(null)
	door.interact(null)
	check(door.is_open, "open")
	check_eq(_completed, 0, "no Game Clear from the doors alone")
	check_eq(door.state.get(&"current_phase"), GameStateScript.Phase.EVACUATION, "phase")
	check_eq(door.get_prompt(), "", "no prompt once open")
	check(door.left_leaf.position.x < -2.5 and door.right_leaf.position.x > 2.5, "leaves slid apart")
	_free_door(door)
