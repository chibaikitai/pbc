class_name Pedestrian
extends AnimatableBody3D
## A person walking around the town at night (scenes/props/pedestrian.tscn). Walks a
## loop of waypoints at a steady pace, turning smoothly at the corners, with a simple
## limb swing (HumanRig). During the QUAKE phase they stop, crouch and cover their head.
## Once the shaking stops (MITIGATION / EVACUATION) they stand up and stay where they are,
## looking around, until the town crowd is told to evacuate: TownEvacuation
## (scripts/world/town_evacuation.gd) calls start_evacuation() on the group
## "town_evacuees" when the player reaches the ground floor of the apartment building after the quake.
## After `reaction_delay` seconds they really run (HumanRig running gait) along
## `evac_route`, through the school gate and across the school ground up to the gym's
## doorway, which stands open (GymDoor). They slow to a walk as they reach it and carry
## straight on along `gym_route` (the doorway, the open aisles between the mat rows) to
## their own mat, where they sit down facing `seat_yaw`. Nobody waits outside.
## Placed by docs/models/make_town_scene.py (PEDESTRIANS) in scenes/world/neighborhood.tscn.
##
## The body is a thin capsule on layer 1 so the player cannot walk through them; it is
## moved directly (it never gets stuck: nothing pushes it back). From point
## `evac_ghost_index` of evac_route on (the school gate) the body leaves every collision
## layer, so the crowd never blocks the gate or the doorway or shoves the player, and the
## seated people inside have no collision. Far from the camera the limbs are posed less
## often (every third physics frame beyond POSE_FULL_DISTANCE) and not at all beyond
## DRAW_DISTANCE, where the mesh is hidden.

const GameStateScript = preload("res://autoloads/game_state.gd")
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/people/ped_office_man.glb"),
	preload("res://assets/models/people/ped_office_woman.glb"),
	preload("res://assets/models/people/ped_grandma.glb"),
	preload("res://assets/models/people/ped_highschool.glb"),
	preload("res://assets/models/people/ped_parka.glb"),
	preload("res://assets/models/people/ped_office_man_b.glb"),
	preload("res://assets/models/people/ped_office_woman_b.glb"),
	preload("res://assets/models/people/ped_highschool_b.glb"),
	preload("res://assets/models/people/ped_dad.glb"),
	preload("res://assets/models/people/ped_mom.glb"),
	preload("res://assets/models/people/ped_child_boy.glb"),
	preload("res://assets/models/people/ped_child_girl.glb"),
	preload("res://assets/models/people/ped_grandpa.glb"),
	preload("res://assets/models/people/ped_young_woman.glb"),
	preload("res://assets/models/people/ped_worker.glb"),
]
const MATERIAL: Material = preload("res://assets/materials/person_night.tres")
## Inside the brightly lit gym hall the night material reads as black silhouettes: past
## the doorway they switch to the brighter indoor people material.
const MATERIAL_INDOOR: Material = preload("res://assets/materials/person.tres")
## Walking: metres covered per half cycle of walk_phase (PI of phase = one step).
const STRIDE: float = 1.35
const TURN_SPEED: float = 5.0
const COVER_BLEND_SPEED: float = 2.5
## Running cadence (steps per second) at RUN_CADENCE_SPEED m/s, rising RUN_CADENCE_SLOPE
## steps/s per extra m/s, kept within RUN_CADENCE_MIN .. RUN_CADENCE_MAX. The step length
## is speed / cadence, so the phase always follows the ground speed (no sliding feet).
const RUN_CADENCE: float = 2.85
const RUN_CADENCE_SPEED: float = 3.8
const RUN_CADENCE_SLOPE: float = 0.25
const RUN_CADENCE_MIN: float = 2.6
const RUN_CADENCE_MAX: float = 3.3
## The gait turns from a walk (at RUN_BLEND_FROM m/s) into a full run (RUN_BLEND_FROM +
## RUN_BLEND_RANGE): a slow jog (grandma) keeps a hurried-walk look.
const RUN_BLEND_FROM: float = 1.9
const RUN_BLEND_RANGE: float = 1.6
## How fast they speed up when they set off (m/s per second).
const RUN_ACCEL: float = 5.0
## How hard they slow down for the doorway (m/s per second).
const RUN_DECEL: float = 3.0
## Beyond this distance from the camera the mesh is not drawn (and not posed).
const DRAW_DISTANCE: float = 70.0
## Within this distance the limbs are posed every physics frame; further out every third.
const POSE_FULL_DISTANCE: float = 28.0
## How far a running pedestrian keeps from a stopped car's sides (body radius and a margin).
const CAR_CLEARANCE: float = 0.28
## Before the quake a walking pedestrian waits while a car is in the way: the point
## CAR_YIELD_AHEAD metres ahead lies in a car's box widened by CAR_YIELD_MARGIN and
## stretched forward by CAR_YIELD_TIME seconds of the car's speed (a car crossing the
## crossing, or one about to). Checked every CAR_YIELD_CHECK seconds.
const CAR_YIELD_AHEAD: float = 0.8
const CAR_YIELD_MARGIN: float = 0.7
const CAR_YIELD_TIME: float = 1.5
const CAR_YIELD_CHECK: float = 0.15
## They never wait longer than this (a car that stopped for them in turn has room to go).
const CAR_YIELD_MAX_WAIT: float = 6.0
## The group TownEvacuation calls start_evacuation() on (cars join it too).
const EVACUEE_GROUP: StringName = &"town_evacuees"
## How fast they sit down on the mat (sit amount per second).
const SIT_SPEED: float = 1.1

@export_enum("Office Man", "Office Woman", "Grandma", "High School", "Parka", "Office Man B",
		"Office Woman B", "High School B", "Dad", "Mom", "Child Boy", "Child Girl", "Grandpa",
		"Young Woman", "Worker") var variant: int = 0
## Loop of points to walk through, in the parent's local space (y is ignored: the
## pedestrian stays at its own height). The last point leads back to the first.
@export var waypoints: PackedVector3Array = PackedVector3Array()
@export_range(0.5, 2.0) var walk_speed: float = 1.3
## Metres along the loop where this pedestrian starts.
@export var start_offset: float = 0.0
## After the quake: points to run through, in the parent's local space, ending just in
## front of the gym's doorway. Points they have already passed when they set off (behind
## them on the way) are skipped, so the route may start anywhere along their loop.
## Empty = they just stay where they are.
@export var evac_route: PackedVector3Array = PackedVector3Array()
@export_range(1.0, 6.0) var run_speed: float = 4.2
## Main-road people: when they start running they first cross straight (at their own x)
## to the line z = evac_cross_z, the middle of the road clear of the stopped cars, and only
## then follow evac_route (which then runs along that band).
@export var evac_cross: bool = false
@export var evac_cross_z: float = -19.6
## Seconds between start_evacuation() and starting to run, so the crowd streams off.
@export_range(0.0, 8.0) var reaction_delay: float = 0.0
## From this point of evac_route on (the school gate) they have no collision. -1: only
## from the doorway on.
@export var evac_ghost_index: int = -1
## Into the gym, straight on from the end of evac_route: the doorway (first point), the
## aisles between the mats and the seat (the last point), in the parent's local space.
## They walk it. Empty = they stop at the end of evac_route.
@export var gym_route: PackedVector3Array = PackedVector3Array()
@export_range(0.5, 3.0) var gym_walk_speed: float = 1.8
## Which way they face sitting on their mat (yaw in radians).
@export var seat_yaw: float = 0.0
@export_enum("Knees Up", "Legs Out") var sit_style: int = HumanRig.SitStyle.KNEES_UP

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
## Stopped cars to step round (unit tests hand them in; empty: found in the group).
var cars: Array[MovingCar] = []
var model: Node3D = null
## 0 walking .. 1 crouched with the arms over the head.
var cover_amount: float = 0.0
var walk_phase: float = 0.0
## Current ground speed on the way to the gym (m/s).
var speed: float = 0.0
## 0 walking gait .. 1 full running gait (follows the speed).
var run_amount: float = 0.0

## True once start_evacuation() was called (they run after reaction_delay).
var evacuation_called: bool = false
## True once they have started running to the school.
var evacuating: bool = false
## True once they have reached the end of evac_route (the doorway).
var arrived: bool = false
## True once they are on gym_route (collision is off from then on at the latest).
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
var _indoor_material: bool = false
## Seconds spent standing still (drives the look-around head turns).
var _idle_time: float = 0.0
## True when the limbs are not posed this frame (far from the camera).
var _skip_pose: bool = false
## Spreads the far-away pose updates over the frames.
var _pose_slot: int = 0
## The stopped cars (MovingCar, found in the group when they set off): from the parent's
## space into each car's own space, and each car's half length (x) and half width (z) plus
## CAR_CLEARANCE. Running, they step round them.
## Where they stood when start_evacuation() was first called (after the quake, before running),
## so a time slip can put them back: transform, route, ghost index and collision.
var _saved: bool = false
var _saved_transform: Transform3D = Transform3D.IDENTITY
var _saved_yaw: float = 0.0
var _saved_route: PackedVector3Array = PackedVector3Array()
var _saved_ghost_index: int = -1
var _saved_layer: int = 0
var _saved_mask: int = 0
var _car_inverse: Array[Transform3D] = []
## Moving cars to give way to while walking (found once in the group).
var _traffic: Array[MovingCar] = []
var _traffic_found: bool = false
var _yield_check: float = 0.0
var _yield_wait: float = 0.0
## True while waiting for a car to pass before the quake.
var waiting_for_car: bool = false
## True after a time slip until the next start_evacuation(): they walk their loop again
## as at the start of the game, although it is after the quake.
var walking_again: bool = false
## True while ScreenFlow holds the crowd still (set_held); nothing moves or animates.
var held: bool = false
var _car_half: PackedVector2Array = PackedVector2Array()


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


func _physics_process(delta: float) -> void:
	if held:
		return
	_skip_pose = _pose_skipped_this_frame()
	step(delta)


## Holds them still where they are (walking, running or sitting) while a mission screen or a
## phone notification is open (ScreenFlow, through TownEvacuation.hold_crowd()), so nobody
## moves on while the player reads; false lets them carry on from the same moment.
func set_held(on: bool) -> void:
	held = on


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
	if not _saved:
		_saved = true
		_saved_transform = transform
		_saved_yaw = _yaw
		_saved_route = evac_route.duplicate()
		_saved_ghost_index = evac_ghost_index
		_saved_layer = collision_layer
		_saved_mask = collision_mask
	evacuation_called = true
	walking_again = false
	_delay_left = reaction_delay


## Time slip (TownEvacuation.reset_after_time_slip): the town starts over. They go back to
## where they were at the start of the game (start_offset on their loop) and walk their loop
## again (walking_again), although it is after the quake, until start_evacuation() is called
## again (the player reaches the ground floor); then they set off from wherever they are on
## the loop, as the first time. Also when they had not set off yet.
func reset_after_time_slip() -> void:
	if _saved:
		evac_route = _saved_route.duplicate()
		evac_ghost_index = _saved_ghost_index
		collision_layer = _saved_layer
		collision_mask = _saved_mask
	evacuation_called = false
	evacuating = false
	arrived = false
	entering_gym = false
	seated = false
	sit_amount = 0.0
	speed = 0.0
	run_amount = 0.0
	cover_amount = 0.0
	waiting_for_car = false
	_yield_wait = 0.0
	_delay_left = 0.0
	_evac_target = 0
	_gym_target = 0
	_idle_time = 0.0
	walking_again = true
	_place_at_offset(start_offset)
	walk_phase = fmod(start_offset * 1.7, TAU)
	# The cars stay where they stopped in the quake: walk round them.
	_collect_cars()
	if _indoor_material:
		_indoor_material = false
		if model != null:
			HumanRig.set_material(model, MATERIAL)


## Running cadence in steps per second at `ground_speed` m/s.
static func run_cadence(ground_speed: float) -> float:
	return clampf(RUN_CADENCE + (ground_speed - RUN_CADENCE_SPEED) * RUN_CADENCE_SLOPE,
			RUN_CADENCE_MIN, RUN_CADENCE_MAX)


## 0 (walking gait) .. 1 (full run) at `ground_speed` m/s.
static func run_blend(ground_speed: float) -> float:
	return clampf((ground_speed - RUN_BLEND_FROM) / RUN_BLEND_RANGE, 0.0, 1.0)


## Sets off: drops the route points already behind them and, with evac_cross, first
## crosses straight to the road's middle at their own x.
func _set_off() -> void:
	evacuating = true
	var ref: Vector3 = Vector3(position.x, 0.0, evac_cross_z) if evac_cross else position
	# A point is behind them when the next one is no further from them than from it.
	var first: int = 0
	while first + 1 < evac_route.size():
		var next: Vector2 = _flat(evac_route[first + 1])
		if _flat(ref).distance_to(next) > _flat(evac_route[first]).distance_to(next):
			break
		first += 1
	var route: PackedVector3Array = evac_route.slice(first)
	var shift: int = -first
	if evac_cross:
		route.insert(0, ref)
		shift += 1
	evac_route = route
	_collect_cars()
	if evac_ghost_index >= 0:
		evac_ghost_index = maxi(evac_ghost_index + shift, 0)
	_evac_target = 0
	_ghost_if_past(_evac_target)


## Remembers where the cars stopped (they never move again after the quake): `cars`, or
## the MovingCars of the group EVACUEE_GROUP when that is left empty.
func _collect_cars() -> void:
	_car_inverse.clear()
	_car_half.clear()
	var found: Array[MovingCar] = cars.duplicate()
	if found.is_empty() and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(EVACUEE_GROUP):
			if node is MovingCar:
				found.append(node as MovingCar)
	var parent: Node3D = get_parent() as Node3D
	for car: MovingCar in found:
		if not car.visible:
			continue
		var xf: Transform3D = car.transform
		if parent != null and parent.is_inside_tree() and car.is_inside_tree():
			xf = parent.global_transform.affine_inverse() * car.global_transform
		var size: Vector3 = MovingCar.SIZES[clampi(car.variant, 0, MovingCar.SIZES.size() - 1)]
		_car_inverse.append(xf.affine_inverse())
		_car_half.append(Vector2(size.x + CAR_CLEARANCE, size.y + CAR_CLEARANCE))


## Moves `pos` (parent space) out of any stopped car, sideways to the way they run
## (`from` is where they were): along the road past its side, across it round its end.
func _avoid_cars(pos: Vector3, from: Vector3) -> Vector3:
	for k: int in _car_inverse.size():
		var local: Vector3 = _car_inverse[k] * pos
		var half: Vector2 = _car_half[k]
		if absf(local.x) >= half.x or absf(local.z) >= half.y:
			continue
		var way: Vector3 = _car_inverse[k].basis * (pos - from)
		if absf(way.x) >= absf(way.z):
			local.z = half.y if local.z >= 0.0 else -half.y
		else:
			local.x = half.x if local.x >= 0.0 else -half.x
		pos = _car_inverse[k].affine_inverse() * local
	return pos


## True if `pos` (parent space) lies in a stopped car's box (with CAR_CLEARANCE).
func _inside_car(pos: Vector3) -> bool:
	for k: int in _car_inverse.size():
		var local: Vector3 = _car_inverse[k] * pos
		if absf(local.x) < _car_half[k].x and absf(local.z) < _car_half[k].y:
			return true
	return false


## No collision from evac_ghost_index on.
func _ghost_if_past(target: int) -> void:
	if evac_ghost_index >= 0 and target >= evac_ghost_index:
		collision_layer = 0
		collision_mask = 0


## Advances the pedestrian by delta seconds (called every physics frame).
func step(delta: float) -> void:
	var shelter: bool = is_sheltering()
	cover_amount = move_toward(cover_amount, 1.0 if shelter else 0.0, delta * COVER_BLEND_SPEED)
	if evacuation_called and not evacuating and not shelter and not evac_route.is_empty():
		_delay_left -= delta
		if _delay_left <= 0.0 and cover_amount <= 0.0:
			_set_off()
	if entering_gym:
		_step_gym(delta)
		return
	if evacuating and not arrived:
		_run(delta)
		return
	if evacuation_called or (is_after_quake() and not walking_again) or shelter:
		# After the quake: stand up where they stopped and look around.
		_stand(delta)
		return
	var moving: bool = cover_amount <= 0.0 and waypoints.size() >= 2
	if moving:
		_update_yield(delta)
		if waiting_for_car:
			moving = false
			speed = 0.0
		else:
			_walk(delta)
	_pose((1.0 - cover_amount) if moving else 0.0, 0.0)


## Runs along evac_route, slowing to the gym walking pace for its last point (the
## doorway), then straight on into the gym.
func _run(delta: float) -> void:
	_idle_time = 0.0
	var want: float = run_speed
	if not gym_route.is_empty() and _evac_target == evac_route.size() - 1:
		var left: float = _flat(position).distance_to(_flat(evac_route[_evac_target]))
		want = minf(run_speed, sqrt(gym_walk_speed * gym_walk_speed + 2.0 * RUN_DECEL * left))
	speed = minf(move_toward(speed, run_speed, RUN_ACCEL * delta), want)
	# A route point a car stopped on is skipped (they make for the next one).
	while _evac_target < evac_route.size() - 1 and _inside_car(evac_route[_evac_target]):
		_evac_target += 1
	var from: Vector3 = position
	_evac_target = _advance(evac_route, _evac_target, speed, delta)
	if not _car_inverse.is_empty():
		var y: float = position.y
		position = _avoid_cars(position, from)
		position.y = y
	_ghost_if_past(_evac_target)
	_advance_phase(delta)
	if _evac_target >= evac_route.size():
		arrived = true
		if not gym_route.is_empty():
			_begin_gym()
			return
		speed = 0.0
		run_amount = 0.0
	_pose(1.0 if speed > 0.0 else 0.0, 0.0)


## Walk cycle phase for the current speed: walking cadence blended into the running one.
func _advance_phase(delta: float) -> void:
	run_amount = run_blend(speed / maxf(_rig.body_scale, 0.3))
	var legs: float = maxf(_rig.body_scale, 0.3)
	var cadence: float = lerpf(speed / (STRIDE * legs), run_cadence(speed / legs), run_amount)
	walk_phase = fmod(walk_phase + cadence * PI * delta, TAU)


func _begin_gym() -> void:
	entering_gym = true
	_gym_target = 0
	# Never block the doorway or push the player from here on.
	collision_layer = 0
	collision_mask = 0


## Into the gym along gym_route (walking), then sitting down on the mat.
func _step_gym(delta: float) -> void:
	if not seated:
		speed = move_toward(speed, gym_walk_speed, RUN_DECEL * delta)
		_gym_target = _advance(gym_route, _gym_target, speed, delta)
		if _gym_target >= 1 and not _indoor_material:
			_indoor_material = true
			HumanRig.set_material(model, MATERIAL_INDOOR)
		_advance_phase(delta)
		if _gym_target >= gym_route.size():
			seated = true
			speed = 0.0
			run_amount = 0.0
		_idle_time = 0.0
		_pose(1.0, 0.0)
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
	_rig.apply(walk_phase, walk, cover_amount, cover_amount, 0.0, head_yaw, run_amount)


## Moves `move_speed * delta` metres along the open route from point `target` on, turning
## towards the way on. Returns the next target index, or route.size() at the end.
func _advance(route: PackedVector3Array, target: int, move_speed: float, delta: float) -> int:
	var budget: float = move_speed * delta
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
	if walking_again and not _car_inverse.is_empty():
		pos = _avoid_cars(pos, position)
	position = pos
	rotation = Vector3(0.0, _yaw, 0.0)
	walk_phase = fmod(walk_phase + walk_speed / (STRIDE * maxf(_rig.body_scale, 0.3)) * PI * delta, TAU)


## Decides (every CAR_YIELD_CHECK seconds) whether to wait for a car in the way.
func _update_yield(delta: float) -> void:
	if waiting_for_car:
		_yield_wait += delta
	_yield_check -= delta
	if _yield_check > 0.0:
		return
	_yield_check = CAR_YIELD_CHECK
	var wait: bool = _yield_wait < CAR_YIELD_MAX_WAIT and car_in_way()
	if not wait:
		_yield_wait = 0.0
	waiting_for_car = wait


## True if a car is where this pedestrian is about to step, or will be within
## CAR_YIELD_TIME seconds (see CAR_YIELD_AHEAD).
func car_in_way() -> bool:
	if not _traffic_found:
		_traffic_found = true
		_traffic = cars.duplicate()
		if _traffic.is_empty() and is_inside_tree():
			for node: Node in get_tree().get_nodes_in_group(EVACUEE_GROUP):
				if node is MovingCar:
					_traffic.append(node as MovingCar)
	if _traffic.is_empty():
		return false
	var xf: Transform3D = MovingCar._xf(self)
	var ahead: Vector3 = xf.origin + Vector3(sin(_yaw), 0.0, cos(_yaw)) * CAR_YIELD_AHEAD
	for car: MovingCar in _traffic:
		if not is_instance_valid(car) or not car.visible or car.abandoned:
			continue
		var local: Vector3 = MovingCar._xf(car).affine_inverse() * ahead
		var size: Vector3 = MovingCar.SIZES[clampi(car.variant, 0, MovingCar.SIZES.size() - 1)]
		var front: float = size.x + CAR_YIELD_MARGIN + car.speed * CAR_YIELD_TIME
		if local.x > -size.x - CAR_YIELD_MARGIN and local.x < front \
				and absf(local.z) < size.y + CAR_YIELD_MARGIN:
			return true
	return false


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
