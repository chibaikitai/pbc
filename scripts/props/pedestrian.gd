class_name Pedestrian
extends AnimatableBody3D
## A person walking around the town at night (scenes/props/pedestrian.tscn). Walks a
## loop of waypoints at a steady pace, turning smoothly at the corners, with a simple
## limb swing (HumanRig). During the QUAKE phase they stop, crouch and cover their head.
## Once the shaking stops (MITIGATION / EVACUATION) they stand up and stay where they are,
## looking around, until the town crowd is told to evacuate: TownEvacuation
## (scripts/world/town_evacuation.gd) calls start_evacuation() on the group
## "town_evacuees" when the player reaches the ground floor of the apartment building after the quake.
## After `reaction_delay` seconds they run along `evac_route` to the school ground (the
## evacuation site) and wait there, facing `wait_yaw`. Once the player opens the gym doors
## (GymDoor, group "gym_door", signal `opened`) they go into the hall: those waiting walk
## in after `gym_entry_delay` seconds (a staggered stream), those still running carry on
## past their waiting spot straight in. Each follows `gym_route` (doorway, the open aisles
## between the mat rows) to their own mat and sits down on it facing `seat_yaw`.
## Placed by docs/models/make_town_scene.py (PEDESTRIANS) in scenes/world/neighborhood.tscn.
##
## The body is a thin capsule on layer 1 so the player cannot walk through them; it is
## moved directly (it never gets stuck: nothing pushes it back). From the moment they
## head into the gym the body leaves every collision layer, so the crowd never blocks the
## doorway or shoves the player, and the seated people inside have no collision. Far from the camera the
## limbs are posed less often (every third physics frame beyond POSE_FULL_DISTANCE) and
## not at all beyond DRAW_DISTANCE, where the mesh is hidden.

const GameStateScript = preload("res://autoloads/game_state.gd")
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/people/ped_office_man.glb"),
	preload("res://assets/models/people/ped_office_woman.glb"),
	preload("res://assets/models/people/ped_grandma.glb"),
	preload("res://assets/models/people/ped_highschool.glb"),
	preload("res://assets/models/people/ped_parka.glb"),
]
const MATERIAL: Material = preload("res://assets/materials/person_night.tres")
## Inside the brightly lit gym hall the night material reads as black silhouettes: past
## the doorway they switch to the brighter indoor people material.
const MATERIAL_INDOOR: Material = preload("res://assets/materials/person.tres")
## Stride length in metres per walk cycle (2 pi of phase = two steps).
const STRIDE: float = 1.35
const TURN_SPEED: float = 5.0
const COVER_BLEND_SPEED: float = 2.5
## Running: bigger limb swing than walking (HumanRig walk amount) and longer strides.
const RUN_STRIDE: float = 1.5
## Where they face once they reach the school ground: +X, towards the gym doors.
const ARRIVED_YAW: float = PI / 2.0
## Beyond this distance from the camera the mesh is not drawn (and not posed).
const DRAW_DISTANCE: float = 70.0
## Within this distance the limbs are posed every physics frame; further out every third.
const POSE_FULL_DISTANCE: float = 28.0
## The group TownEvacuation calls start_evacuation() on (cars join it too).
const EVACUEE_GROUP: StringName = &"town_evacuees"
## How fast they sit down on the mat (sit amount per second).
const SIT_SPEED: float = 1.1

@export_enum("Office Man", "Office Woman", "Grandma", "High School", "Parka") var variant: int = 0
## Loop of points to walk through, in the parent's local space (y is ignored: the
## pedestrian stays at its own height). The last point leads back to the first.
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export_range(0.5, 2.0) var walk_speed: float = 1.3
## Metres along the loop where this pedestrian starts.
@export var start_offset: float = 0.0
## After the quake: points to run through to the school ground, in the parent's local
## space. The first point must be reachable in a straight line from anywhere on the
## loop; the last one is where they wait. Empty = they just walk on.
@export var evac_route: PackedVector3Array = PackedVector3Array()
@export_range(1.0, 5.0) var run_speed: float = 3.2
## Main-road people: when they start running they first cross straight (at their own x)
## to the line z = evac_cross_z, the middle of the road clear of the stopped cars, and only
## then follow evac_route (which then runs along that line).
@export var evac_cross: bool = false
@export var evac_cross_z: float = -19.6
## Seconds between start_evacuation() and starting to run, so the crowd streams off.
@export_range(0.0, 5.0) var reaction_delay: float = 0.0
## Which way they face while waiting at the school (yaw in radians; PI / 2 = +X, the gym).
@export var wait_yaw: float = ARRIVED_YAW
## Into the gym once its doors open: points from the waiting spot through the doorway and
## the aisles between the mats to the seat (the last point), in the parent's local space.
## Empty = they stay outside.
@export var gym_route: PackedVector3Array = PackedVector3Array()
## Index in gym_route of the doorway point: a late runner keeps running up to it, inside
## the hall everyone walks.
@export var gym_door_index: int = 0
## Seconds after the doors open before someone already waiting starts to walk in.
@export_range(0.0, 10.0) var gym_entry_delay: float = 0.0
@export_range(0.5, 3.0) var gym_walk_speed: float = 1.8
## Which way they face sitting on their mat (yaw in radians).
@export var seat_yaw: float = 0.0
@export_enum("Knees Up", "Legs Out") var sit_style: int = HumanRig.SitStyle.KNEES_UP

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var model: Node3D = null
## 0 walking .. 1 crouched with the arms over the head.
var cover_amount: float = 0.0
var walk_phase: float = 0.0

## True once start_evacuation() was called (they run after reaction_delay).
var evacuation_called: bool = false
## True once they have started running to the school.
var evacuating: bool = false
## True once they have reached the last point of evac_route.
var arrived: bool = false
## The gym's doors (GymDoor). Found in _ready / start_evacuation through the group
## GymDoor.GROUP when left empty (unit tests hand in their own).
var gym_door: GymDoor = null
## True once the gym doors have opened (they go in when they can).
var gym_called: bool = false
## True once they have started walking into the gym (collision is off from then on).
var entering_gym: bool = false
## True once they have reached their seat (they sit down there).
var seated: bool = false
## 0 standing .. 1 sitting on the mat.
var sit_amount: float = 0.0

var _rig: HumanRig = HumanRig.new()
var _target: int = 0
var _evac_target: int = 0
var _yaw: float = 0.0
var _delay_left: float = 0.0
var _gym_target: int = 0
var _gym_delay_left: float = 0.0
## A late runner carries on running up to the doorway.
var _gym_running: bool = false
var _indoor_material: bool = false
## Seconds spent standing still (drives the look-around head turns).
var _idle_time: float = 0.0
## True when the limbs are not posed this frame (far from the camera).
var _skip_pose: bool = false
## Spreads the far-away pose updates over the frames.
var _pose_slot: int = 0


func _ready() -> void:
	add_to_group(EVACUEE_GROUP)
	_pose_slot = posmod(int(start_offset * 7.0 + position.x), 3)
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
	_connect_gym_door()


func _physics_process(delta: float) -> void:
	_skip_pose = _pose_skipped_this_frame()
	step(delta)


## Far from the camera the limbs are posed every third frame; out of sight never.
func _pose_skipped_this_frame() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	var dist_sq: float = camera.global_position.distance_squared_to(global_position)
	if dist_sq > DRAW_DISTANCE * DRAW_DISTANCE:
		return true
	if dist_sq > POSE_FULL_DISTANCE * POSE_FULL_DISTANCE:
		return (Engine.get_physics_frames() + _pose_slot) % 3 != 0
	return false


## True while the quake shakes the town (they stop and take cover).
func is_sheltering() -> bool:
	return _phase() == GameStateScript.Phase.QUAKE


## True after the quake (MITIGATION or EVACUATION): they stand and wait for the call.
func is_after_quake() -> bool:
	var phase: int = _phase()
	return phase == GameStateScript.Phase.MITIGATION or phase == GameStateScript.Phase.EVACUATION


func _phase() -> int:
	if state == null:
		return -1
	return int(state.get(&"current_phase"))


## Called by TownEvacuation (group "town_evacuees") when the player reaches the building's ground floor
## after the quake: run to the school after reaction_delay seconds. Calling it again does
## nothing. Without an evac_route they just stay where they are.
func start_evacuation() -> void:
	if evacuation_called:
		return
	evacuation_called = true
	_delay_left = reaction_delay
	_connect_gym_door()


## Follows the gym doors' `opened` signal (the doors found through their group if
## gym_door was left empty). If they are already open, go in when possible.
func _connect_gym_door() -> void:
	if gym_route.is_empty():
		return
	if gym_door == null and is_inside_tree():
		gym_door = get_tree().get_first_node_in_group(GymDoor.GROUP) as GymDoor
	if gym_door == null:
		return
	if not gym_door.opened.is_connected(_on_gym_door_opened):
		gym_door.opened.connect(_on_gym_door_opened)
	if gym_door.is_open:
		_on_gym_door_opened()


## The gym doors have started to open: those waiting walk in after gym_entry_delay,
## those still on the way go straight in when they reach their waiting spot.
func _on_gym_door_opened() -> void:
	if gym_called:
		return
	gym_called = true
	_gym_delay_left = gym_entry_delay


## Starts the walk into the gym (running up to the doorway if `keep_running`).
func _begin_gym(keep_running: bool) -> void:
	entering_gym = true
	_gym_running = keep_running
	_gym_target = 0
	# Never block the doorway or push the player from here on.
	collision_layer = 0
	collision_mask = 0


## Advances the pedestrian by delta seconds (called every physics frame).
func step(delta: float) -> void:
	var shelter: bool = is_sheltering()
	cover_amount = move_toward(cover_amount, 1.0 if shelter else 0.0, delta * COVER_BLEND_SPEED)
	if evacuation_called and not evacuating and not shelter and not evac_route.is_empty():
		_delay_left -= delta
		if _delay_left <= 0.0 and cover_amount <= 0.0:
			evacuating = true
			_evac_target = 0
			if evac_cross:
				evac_route.insert(0, Vector3(position.x, 0.0, evac_cross_z))
	if entering_gym:
		_step_gym(delta)
		return
	if evacuating:
		var running: bool = cover_amount <= 0.0 and not arrived
		if running:
			_run(delta)
			_idle_time = 0.0
			if arrived and not gym_route.is_empty() and (gym_called or _gym_door_open()):
				# A late runner: the doors are already open, carry straight on into the gym.
				gym_called = true
				_begin_gym(true)
			_pose(RUN_STRIDE * (1.0 - cover_amount), 0.0)
			return
		if arrived and gym_called and not gym_route.is_empty():
			_gym_delay_left -= delta
			if _gym_delay_left <= 0.0:
				_begin_gym(false)
				_step_gym(0.0)
				return
		if arrived:
			_yaw = wrapf(rotate_toward(_yaw, wait_yaw, TURN_SPEED * delta), -PI, PI)
			rotation = Vector3(0.0, _yaw, 0.0)
		_stand(delta)
		return
	if evacuation_called or is_after_quake() or shelter:
		# After the quake: stand up where they stopped and look around.
		_stand(delta)
		return
	var moving: bool = cover_amount <= 0.0 and waypoints.size() >= 2
	if moving:
		_walk(delta)
	_pose((1.0 - cover_amount) if moving else 0.0, 0.0)


func _gym_door_open() -> bool:
	return gym_door != null and gym_door.is_open


## Into the gym along gym_route, then sitting down on the mat.
func _step_gym(delta: float) -> void:
	if not seated:
		var running: bool = _gym_running and _gym_target < gym_door_index
		var speed: float = run_speed if running else gym_walk_speed
		_gym_target = _advance(gym_route, _gym_target, speed, delta)
		if _gym_target > gym_door_index and not _indoor_material:
			_indoor_material = true
			HumanRig.set_material(model, MATERIAL_INDOOR)
		walk_phase = fmod(walk_phase + speed / (STRIDE * (RUN_STRIDE if running else 1.0)) * PI * delta, TAU)
		if _gym_target >= gym_route.size():
			seated = true
		_idle_time = 0.0
		_pose(RUN_STRIDE if running else 1.0, 0.0)
		return
	_yaw = wrapf(rotate_toward(_yaw, seat_yaw, TURN_SPEED * delta), -PI, PI)
	rotation = Vector3(0.0, _yaw, 0.0)
	sit_amount = move_toward(sit_amount, 1.0, SIT_SPEED * delta)
	_idle_time += delta
	if _skip_pose:
		return
	var t: float = _idle_time * 0.35 + start_offset
	var look: float = (0.45 * sin(t) + 0.15 * sin(t * 2.1 + 0.7)) * sit_amount
	var breath: float = sin(_idle_time * 1.6 + start_offset)
	_rig.apply_sit(sit_amount, sit_style, look, breath)


## Standing still (or crouched in the quake): the head turns slowly from side to side.
func _stand(delta: float) -> void:
	_idle_time += delta
	var look: float = 0.0
	if cover_amount <= 0.0:
		var t: float = _idle_time * 0.55 + start_offset
		look = (0.55 * sin(t) + 0.2 * sin(t * 2.3 + 1.0)) * minf(_idle_time, 1.0)
	_pose(0.0, look)


func _pose(walk: float, head_yaw: float) -> void:
	if _skip_pose:
		return
	_rig.apply(walk_phase, walk, cover_amount, cover_amount, 0.0, head_yaw)


## Runs along evac_route (no loop); stops at the last point.
func _run(delta: float) -> void:
	_evac_target = _advance(evac_route, _evac_target, run_speed, delta)
	if _evac_target >= evac_route.size():
		arrived = true
	walk_phase = fmod(walk_phase + run_speed / (STRIDE * RUN_STRIDE) * PI * delta, TAU)


## Moves `speed * delta` metres along the open route from point `target` on, turning
## towards the way on. Returns the next target index, or route.size() at the end.
func _advance(route: PackedVector3Array, target: int, speed: float, delta: float) -> int:
	var budget: float = speed * delta
	var pos: Vector3 = position
	var guard: int = 0
	while budget > 0.0 and guard < 8 and target < route.size():
		guard += 1
		var goal: Vector3 = route[target]
		goal.y = pos.y
		var to_goal: Vector3 = goal - pos
		var dist: float = to_goal.length()
		if dist <= budget:
			pos = goal
			budget -= dist
			target += 1
		else:
			pos += to_goal / dist * budget
			budget = 0.0
	if target < route.size():
		var dir: Vector3 = route[target] - pos
		dir.y = 0.0
		if dir.length_squared() > 0.0001:
			_yaw = rotate_toward(_yaw, atan2(dir.x, dir.z), TURN_SPEED * 1.5 * delta)
	position = pos
	rotation = Vector3(0.0, _yaw, 0.0)
	return target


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
