class_name Pedestrian
extends AnimatableBody3D
## A person walking around the town at night (scenes/props/pedestrian.tscn). Walks a
## loop of waypoints at a steady pace, turning smoothly at the corners, with a simple
## limb swing (HumanRig). During the QUAKE phase they stop, crouch and cover their head;
## after it they walk on. Placed by docs/models/make_town_scene.py (PEDESTRIANS) in
## scenes/world/neighborhood.tscn.
##
## The body is a thin capsule on layer 1 so the player cannot walk through them; it is
## moved directly (it never gets stuck: nothing pushes it back).

const GameStateScript = preload("res://autoloads/game_state.gd")
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/people/ped_office_man.glb"),
	preload("res://assets/models/people/ped_office_woman.glb"),
	preload("res://assets/models/people/ped_grandma.glb"),
	preload("res://assets/models/people/ped_highschool.glb"),
	preload("res://assets/models/people/ped_parka.glb"),
]
const MATERIAL: Material = preload("res://assets/materials/person_night.tres")
## Stride length in metres per walk cycle (2 pi of phase = two steps).
const STRIDE: float = 1.35
const TURN_SPEED: float = 5.0
const COVER_BLEND_SPEED: float = 2.5
## Beyond this distance from the camera the mesh is not drawn.
const DRAW_DISTANCE: float = 70.0

@export_enum("Office Man", "Office Woman", "Grandma", "High School", "Parka") var variant: int = 0
## Loop of points to walk through, in the parent's local space (y is ignored: the
## pedestrian stays at its own height). The last point leads back to the first.
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export_range(0.5, 2.0) var walk_speed: float = 1.3
## Metres along the loop where this pedestrian starts.
@export var start_offset: float = 0.0

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var model: Node3D = null
## 0 walking .. 1 crouched with the arms over the head.
var cover_amount: float = 0.0
var walk_phase: float = 0.0

var _rig: HumanRig = HumanRig.new()
var _target: int = 0
var _yaw: float = 0.0


func _ready() -> void:
	if state == null and is_inside_tree():
		state = get_node_or_null(^"/root/GameState")
	model = MODELS[clampi(variant, 0, MODELS.size() - 1)].instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var geom: GeometryInstance3D = node as GeometryInstance3D
		geom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geom.visibility_range_end = DRAW_DISTANCE
		geom.material_override = MATERIAL
	_rig.setup(model)
	_place_at_offset(start_offset)
	walk_phase = fmod(start_offset * 1.7, TAU)


func _physics_process(delta: float) -> void:
	step(delta)


## True while the quake shakes the town (they stop and take cover).
func is_sheltering() -> bool:
	if state == null:
		return false
	var phase: int = state.get(&"current_phase")
	return phase == GameStateScript.Phase.QUAKE


## Advances the pedestrian by delta seconds (called every physics frame).
func step(delta: float) -> void:
	var shelter: bool = is_sheltering()
	cover_amount = move_toward(cover_amount, 1.0 if shelter else 0.0, delta * COVER_BLEND_SPEED)
	var moving: bool = cover_amount <= 0.0 and waypoints.size() >= 2
	if moving:
		_walk(delta)
	var walk: float = (1.0 - cover_amount) if moving else 0.0
	_rig.apply(walk_phase, walk, cover_amount, cover_amount, 0.0)


func _walk(delta: float) -> void:
	var budget: float = walk_speed * delta
	var pos: Vector3 = position
	var guard: int = 0
	while budget > 0.0 and guard < 8:
		guard += 1
		var goal: Vector3 = waypoints[_target]
		goal.y = pos.y
		var to_goal: Vector3 = goal - pos
		var dist: float = to_goal.length()
		if dist <= budget:
			pos = goal
			budget -= dist
			_target = (_target + 1) % waypoints.size()
		else:
			pos += to_goal / dist * budget
			budget = 0.0
	var dir: Vector3 = waypoints[_target] - pos
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		var want: float = atan2(dir.x, dir.z)
		_yaw = rotate_toward(_yaw, want, TURN_SPEED * delta)
	position = pos
	rotation = Vector3(0.0, _yaw, 0.0)
	walk_phase = fmod(walk_phase + walk_speed / STRIDE * PI * delta, TAU)


## Puts the pedestrian `offset` metres along the loop, facing the way on.
func _place_at_offset(offset: float) -> void:
	if waypoints.is_empty():
		return
	var y: float = position.y
	var count: int = waypoints.size()
	var total: float = 0.0
	for i: int in count:
		total += _flat(waypoints[i]).distance_to(_flat(waypoints[(i + 1) % count]))
	var left: float = fposmod(offset, total) if total > 0.0 else 0.0
	var pos: Vector3 = waypoints[0]
	_target = 1 % count
	for i: int in count:
		var a: Vector3 = waypoints[i]
		var b: Vector3 = waypoints[(i + 1) % count]
		var seg: float = _flat(a).distance_to(_flat(b))
		if left <= seg:
			pos = a.lerp(b, left / seg) if seg > 0.0 else a
			_target = (i + 1) % count
			break
		left -= seg
	position = Vector3(pos.x, y, pos.z)
	var dir: Vector3 = waypoints[_target] - position
	if Vector2(dir.x, dir.z).length() > 0.001:
		_yaw = atan2(dir.x, dir.z)
	rotation = Vector3(0.0, _yaw, 0.0)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
