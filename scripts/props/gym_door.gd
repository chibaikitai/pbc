class_name GymDoor
extends Interactable
## The sliding doors of the school gym, the evacuation shelter.
## They stay shut (locked) until the earthquake. After it, [E] slides the two leaves
## apart and the phase becomes EVACUATION. The run ends (Game Clear) only when the player
## walks into the hall: see GymShelterGoal (scripts/world/gym_shelter_goal.gd).
## Placed by docs/models/make_town_scene.py in the doorway of the gym in
## scenes/world/neighborhood.tscn.

## The doors have started to open (the doorway is passable from now on).
signal opened

## Group of the gym doors, so the level controller can follow them.
const GROUP: StringName = &"gym_door"

const GameStateScript = preload("res://autoloads/game_state.gd")

## How far each leaf slides to the side (a leaf is 2 m wide).
@export var open_distance: float = 1.95
@export var open_duration: float = 1.4
## Off in unit tests: the doors open at once.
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
	add_to_group(GROUP)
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
	state.call(&"set_phase", GameStateScript.Phase.EVACUATION)
	opened.emit()
	if not animate:
		_set_leaves(1.0)
		return
	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_leaves, 0.0, 1.0, open_duration)


## 0 = shut, 1 = open.
func _set_leaves(t: float) -> void:
	left_leaf.position.x = -1.0 - open_distance * t
	right_leaf.position.x = 1.0 + open_distance * t

