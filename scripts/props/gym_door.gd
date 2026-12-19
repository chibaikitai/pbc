class_name GymDoor
extends Interactable
## The sliding doors of the school gym, the evacuation shelter, and the end of the game.
## They stay shut (locked) until the earthquake. After it, [E] slides the two leaves
## apart; once they are open the run ends as a Game Clear: the phase becomes EVACUATION
## and GameState.complete_evacuation() fires, so the level controller shows Screen 20.
## Placed by docs/models/make_town_scene.py in the doorway of the gym in
## scenes/world/neighborhood.tscn.

const GameStateScript = preload("res://autoloads/game_state.gd")

## How far each leaf slides to the side (a leaf is 2 m wide).
@export var open_distance: float = 1.95
@export var open_duration: float = 1.4
## Off in unit tests: the doors open at once and the run ends straight away.
@export var animate: bool = true

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var is_open: bool = false
var _tween: Tween = null

@onready var left_leaf: Node3D = $LeftLeaf
@onready var right_leaf: Node3D = $RightLeaf
@onready var collision: CollisionShape3D = $Collision


func _ready() -> void:
	if state == null:
		state = get_node_or_null(^"/root/GameState")


## True once the quake is over (MITIGATION or EVACUATION): the shelter is open.
func can_open() -> bool:
	if state == null:
		return false
	var phase: int = state.get(&"current_phase")
	return phase == GameStateScript.Phase.MITIGATION or phase == GameStateScript.Phase.EVACUATION


func get_prompt() -> String:
	if is_open:
		return ""
	if not can_open():
		return GameText.get_text("prompt.gym_door.locked")
	return GameText.get_text("prompt.gym_door.open")


func interact(interactor: Node) -> void:
	if is_open or not can_open():
		return
	is_open = true
	collision.set_deferred(&"disabled", true)
	super.interact(interactor)
	if not animate:
		_set_leaves(1.0)
		_on_opened()
		return
	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_leaves, 0.0, 1.0, open_duration)
	_tween.tween_callback(_on_opened)


## 0 = shut, 1 = open.
func _set_leaves(t: float) -> void:
	left_leaf.position.x = -1.0 - open_distance * t
	right_leaf.position.x = 1.0 + open_distance * t


func _on_opened() -> void:
	state.call(&"set_phase", GameStateScript.Phase.EVACUATION)
	state.call(&"complete_evacuation")
