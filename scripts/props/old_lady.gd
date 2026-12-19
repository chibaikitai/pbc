class_name OldLady
extends Node3D
## The old woman of the opening scene (scenes/props/old_lady.tscn). ScreenFlow's GRANDMA_INTRO
## step puts her near the player: she walks up (approach), stands facing them while the
## dialogue plays, then walks away (leave) and hides. She is not a physics body (the player is
## frozen during the scene, nothing can block her) and she never reads GameState.
## Same low-poly grandma model and HumanRig walk cycle as the town Pedestrian.

## She has reached the spot given to approach() and now faces the player.
signal arrived
## She has walked out of sight (leave()) and is hidden; ScreenFlow frees her.
signal left

enum State { IDLE, WALKING_IN, WAITING, WALKING_OUT, GONE }

const MODEL: PackedScene = preload("res://assets/models/people/ped_grandma.glb")
const MATERIAL: Material = preload("res://assets/materials/person_night.tres")
## Metres per second: an unhurried stroll.
const WALK_SPEED: float = 1.4
## Walking away is brisker, so the Mission 1-1 screen does not wait long after the dialogue.
const LEAVE_SPEED: float = 2.6
## Metres covered per half cycle of walk_phase (the same as Pedestrian.STRIDE).
const STRIDE: float = 1.35
const TURN_SPEED: float = 5.0

var state: State = State.IDLE
var walk_phase: float = 0.0

var _rig: HumanRig = HumanRig.new()
var _goal: Vector3 = Vector3.ZERO
var _face_point: Vector3 = Vector3.ZERO
var _yaw: float = 0.0


func _ready() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var geom: GeometryInstance3D = node as GeometryInstance3D
		geom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geom.material_override = MATERIAL
	_rig.setup(model)
	_pose(0.0)


## All points are in the parent's local space (a node can be moved before it is in the tree).
## Walk to `goal` (the y is ignored), stop there and turn to face `face_point`.
func approach(goal: Vector3, face_point: Vector3) -> void:
	_goal = goal
	_face_point = face_point
	state = State.WALKING_IN


## Walk away to `goal`, then hide.
func leave(goal: Vector3) -> void:
	_goal = goal
	state = State.WALKING_OUT


func _process(delta: float) -> void:
	step(delta)


## Advances her by `delta` seconds (also called by tests).
func step(delta: float) -> void:
	match state:
		State.WALKING_IN:
			_walk_towards_goal(delta)
			if _at_goal():
				state = State.WAITING
				arrived.emit()
		State.WAITING:
			_turn_towards(yaw_to(position, _face_point), delta)
			_pose(0.0)
		State.WALKING_OUT:
			_walk_towards_goal(delta, LEAVE_SPEED)
			if _at_goal():
				state = State.GONE
				visible = false
				left.emit()


func _walk_towards_goal(delta: float, speed: float = WALK_SPEED) -> void:
	var pos: Vector3 = position
	_turn_towards(yaw_to(pos, _goal), delta)
	position = step_toward(pos, _goal, speed * delta)
	walk_phase = fmod(walk_phase + speed / STRIDE * PI * delta, TAU)
	_pose(1.0)


func _at_goal() -> bool:
	var flat: Vector3 = _goal - position
	flat.y = 0.0
	return flat.length() < 0.01


func _turn_towards(want: float, delta: float) -> void:
	_yaw = rotate_toward(_yaw, want, TURN_SPEED * delta)
	rotation = Vector3(0.0, _yaw, 0.0)


func _pose(walk: float) -> void:
	if _rig.skeleton != null:
		_rig.apply(walk_phase, walk, 0.0, 0.0, 0.0, 0.0, 0.0)


## `pos` moved up to `budget` metres towards `goal` on the ground (y stays), never past it.
static func step_toward(pos: Vector3, goal: Vector3, budget: float) -> Vector3:
	var flat: Vector3 = goal - pos
	flat.y = 0.0
	var dist: float = flat.length()
	if dist <= budget:
		return Vector3(goal.x, pos.y, goal.z)
	return pos + flat / dist * budget


## The yaw (about +Y) that makes a model facing +Z look from `from` towards `to`.
static func yaw_to(from: Vector3, to: Vector3) -> float:
	var dir: Vector3 = to - from
	return atan2(dir.x, dir.z)
