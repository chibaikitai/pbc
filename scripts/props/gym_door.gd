class_name GymDoor
extends StaticBody3D
## The sliding doors of the school gym, the evacuation shelter. They stand open
## (`start_open`, set in scenes/props/gym_door.tscn): the two leaves are slid apart and
## nothing blocks the 4 m doorway, so the evacuees run straight in and the player can walk
## in after the quake. Walking into the hall after the quake ends the run (Game Clear): see
## GymShelterGoal (scripts/world/gym_shelter_goal.gd). The doors are not interactable.
## With start_open off they start shut (solid) until open() is called.
## Placed by docs/models/make_town_scene.py in the doorway of the gym in
## scenes/world/neighborhood.tscn.

## The doors have started to open (not emitted for doors that start open).
signal opened

## Group of the gym doors.
const GROUP: StringName = &"gym_door"

## Open from the start (leaves apart, no collision across the doorway).
@export var start_open: bool = false
## How far each leaf slides to the side (a leaf is 2 m wide).
@export var open_distance: float = 1.95
@export var open_duration: float = 1.4
## Off in unit tests: open() slides the leaves apart at once.
@export var animate: bool = true

var is_open: bool = false
var _tween: Tween = null

@onready var left_leaf: Node3D = $LeftLeaf
@onready var right_leaf: Node3D = $RightLeaf
@onready var collision: CollisionShape3D = $Collision


func _ready() -> void:
	add_to_group(GROUP)
	if start_open:
		is_open = true
		collision.disabled = true
		_set_leaves(1.0)


## Slides the leaves apart (once); the doorway is passable from now on.
func open() -> void:
	if is_open:
		return
	is_open = true
	collision.set_deferred(&"disabled", true)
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
