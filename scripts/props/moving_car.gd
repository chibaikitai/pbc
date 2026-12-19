class_name MovingCar
extends AnimatableBody3D
## A car driving through the night town (scenes/props/moving_car.tscn). It follows
## `route` (an open polyline in the parent's space, on the left-hand lane: Japan drives on
## the left) at `speed_kmh`; at the end of the route, outside the town's boundary walls,
## it jumps back to the start. It slows down and stops for the player and for people in
## the group "town_evacuees" in its way (it steers round them towards the road centre when
## there is room) and keeps its distance to the car ahead.
##
## Earthquake (what Japanese drivers are told to do): during QUAKE it brakes gently, pulls
## over to the left and stops with the hazard lights blinking; after the quake it stays
## where it is (the driver has left on foot). The town's evacuation controller calls
## start_evacuation() on the group "town_evacuees"; for a car that just makes sure it is
## stopped with its hazards on.
##
## Night look without real lights: the head lights, tail lights and indicators are
## vertex-coloured meshes drawn with assets/shaders/car_lamp.gdshader (brighter than 1, so
## the environment glow makes them shine), and an additive light_pool.gdshader quad lights
## the road in front of the car. Placed by docs/models/make_town_scene.py (CARS) in
## scenes/world/neighborhood.tscn.
##
## The body is a box on layer 1 so the player cannot walk through it; it is moved by
## setting position (keep sync_to_physics = false, as with Pedestrian).

const GameStateScript = preload("res://autoloads/game_state.gd")
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/town/car_drive_kei.glb"),
	preload("res://assets/models/town/car_drive_sedan.glb"),
	preload("res://assets/models/town/car_drive_taxi.glb"),
	preload("res://assets/models/town/car_drive_van.glb"),
]
## Half length, half width and height of each model (bumpers and mirrors included).
const SIZES: Array[Vector3] = [
	Vector3(1.78, 0.83, 1.7), Vector3(2.38, 0.99, 1.45), Vector3(2.38, 0.97, 1.66), Vector3(2.38, 0.97, 1.95),
]
const LAMP_MATERIAL: Material = preload("res://assets/materials/car_lamp.tres")
const GROUP: StringName = &"town_evacuees"

## Normal driving: speeding up, braking for something in the way (m/s^2).
const ACCEL: float = 2.2
const BRAKE: float = 6.5
## Comfortable braking used to plan a stop before an obstacle (m/s^2).
const PLAN_BRAKE: float = 2.8
## Gentle braking when the quake starts (m/s^2).
const QUAKE_BRAKE: float = 2.6
## How far ahead (m, beyond the front bumper) the car looks for people and cars.
const LOOK_AHEAD: float = 20.0
## Distance kept to the car ahead and to a person it stops for (m).
const CAR_GAP: float = 2.5
const PERSON_GAP: float = 1.5
## Room kept between the car's side and a person it passes (person radius included).
const PERSON_CLEARANCE: float = 0.4
## Furthest the car moves towards the road centre to pass someone (m).
const MAX_SWERVE: float = 1.6
## Where it stops in the quake: this far left of its lane (m, negative = left).
const PULL_OVER: float = -0.25
## Sideways speed limit (m/s) and the share of the forward speed it may use.
const LATERAL_SPEED: float = 1.0
const LATERAL_SHARE: float = 0.3
const MIN_LATERAL_SPEED: float = 0.3
## Hazard lights: blinks per second.
const HAZARD_HZ: float = 1.5
## The direction the car faces is taken this far along the route (smooth corners).
const HEADING_LOOK: float = 2.5
const DRAW_DISTANCE: float = 80.0
## Cars further away than this (squared, m^2) are not checked at all.
const NEAR_SQ: float = 900.0
## Seconds between refreshes of the list of people and cars to watch.
const REFRESH_TIME: float = 0.5

@export_enum("Kei", "Sedan", "Taxi", "Van") var variant: int = 1
## The lane to drive along, in the parent's local space (y is ignored: the car stays at
## its own height). Open: at the last point the car jumps back to the first.
@export var route: PackedVector3Array = PackedVector3Array()
@export_range(5.0, 60.0) var speed_kmh: float = 30.0
## Metres along the route where this car starts.
@export var start_offset: float = 0.0
## The car is hidden beyond this distance from the parent's origin in x or z (where it
## leaves the town to wrap round); 0 = never hidden.
@export var hide_beyond: float = 77.0

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
## Something the car must not run over besides the town_evacuees group (the player).
## Found from the active camera when left empty; tests set it.
var player: Node3D = null
var model: Node3D = null
var indicators: Node3D = null
## Current speed (m/s) and distance along the route (m).
var speed: float = 0.0
var distance: float = 0.0
## Sideways offset from the lane (m, positive = right, towards the road centre).
var lateral: float = 0.0
## True once the quake has stopped the car for good.
var abandoned: bool = false

var _lengths: PackedFloat32Array = PackedFloat32Array()
var _total: float = 0.0
var _half_length: float = 2.0
var _half_width: float = 0.9
var _blink: float = 0.0
var _refresh: float = 0.0
var _people: Array[Node3D] = []
var _cars: Array[MovingCar] = []
var _waiting_at_end: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if state == null and is_inside_tree():
		state = get_node_or_null(^"/root/GameState")
	var v: int = clampi(variant, 0, MODELS.size() - 1)
	_half_length = SIZES[v].x
	_half_width = SIZES[v].y
	model = MODELS[v].instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var geom: GeometryInstance3D = node as GeometryInstance3D
		geom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geom.visibility_range_end = DRAW_DISTANCE
		if geom.name == &"Lamps" or geom.name == &"Indicators":
			geom.material_override = LAMP_MATERIAL
	indicators = model.find_child("Indicators", true, false) as Node3D
	if indicators != null:
		indicators.visible = false
	var pool: GeometryInstance3D = get_node_or_null(^"HeadlightPool") as GeometryInstance3D
	if pool != null:
		pool.visibility_range_end = DRAW_DISTANCE
		pool.position.x = _half_length + 4.3
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(_half_length * 2.0, SIZES[v].z, _half_width * 2.0)
	var collision: CollisionShape3D = get_node_or_null(^"Collision") as CollisionShape3D
	if collision != null:
		collision.shape = shape
		collision.position = Vector3(0.0, SIZES[v].z * 0.5, 0.0)
	_measure_route()
	distance = fposmod(start_offset, _total) if _total > 0.0 else 0.0
	speed = cruise_speed()
	if _quake_has_hit():
		abandoned = true
		speed = 0.0
	_apply_pose()


func _physics_process(delta: float) -> void:
	step(delta)


## Driving speed in m/s.
func cruise_speed() -> float:
	return speed_kmh / 3.6


## True while the hazard lights are on (the car has stopped for the quake).
func hazards_on() -> bool:
	return abandoned


## Called by the town's evacuation controller (group "town_evacuees") once the player
## reaches the building's ground floor after the quake. A car just stays pulled over with its hazards on.
func start_evacuation() -> void:
	abandoned = true


## Advances the car by delta seconds (called every physics frame).
func step(delta: float) -> void:
	if _total <= 0.0:
		return
	if not abandoned and _quake_has_hit():
		abandoned = true
	var target_speed: float = 0.0
	var target_lateral: float = PULL_OVER
	var brake: float = QUAKE_BRAKE
	if not abandoned:
		_refresh -= delta
		if _refresh <= 0.0:
			_refresh = REFRESH_TIME
			_collect_obstacles()
		var plan: Vector2 = _plan()   # x = free distance ahead, y = sideways target
		target_lateral = plan.y
		target_speed = cruise_speed()
		if target_lateral > 0.2:
			target_speed *= 0.6
		if plan.x < INF:
			target_speed = minf(target_speed, sqrt(2.0 * PLAN_BRAKE * maxf(plan.x, 0.0)))
		brake = BRAKE
	if target_speed > speed:
		speed = minf(target_speed, speed + ACCEL * delta)
	else:
		speed = maxf(target_speed, speed - brake * delta)
	# Moving over to pass someone also works at a crawl (edging round them); pulling over
	# in the quake only while still rolling.
	var side_rate: float = minf(LATERAL_SPEED, speed * LATERAL_SHARE)
	if not abandoned:
		side_rate = maxf(side_rate, MIN_LATERAL_SPEED)
	lateral = move_toward(lateral, target_lateral, side_rate * delta)
	distance += speed * delta
	if distance >= _total:
		if _start_is_clear():
			distance = fmod(distance, _total)
			_waiting_at_end = false
		else:
			distance = _total
			speed = 0.0
			_waiting_at_end = true
	_apply_pose()
	if abandoned:
		_blink += delta
		if indicators != null:
			indicators.visible = fmod(_blink * HAZARD_HZ, 1.0) < 0.5


# ---------------------------------------------------------------- route


func _measure_route() -> void:
	_lengths = PackedFloat32Array()
	_total = 0.0
	for i: int in maxi(route.size() - 1, 0):
		var seg: float = _flat(route[i]).distance_to(_flat(route[i + 1]))
		_lengths.append(seg)
		_total += seg


## The point `d` metres along the route (clamped to its ends), at y = 0.
func route_point(d: float) -> Vector3:
	if route.is_empty():
		return Vector3.ZERO
	var left: float = clampf(d, 0.0, _total)
	for i: int in _lengths.size():
		var seg: float = _lengths[i]
		if left <= seg or i == _lengths.size() - 1:
			var t: float = left / seg if seg > 0.0 else 0.0
			var p: Vector3 = route[i].lerp(route[i + 1], clampf(t, 0.0, 1.0))
			return Vector3(p.x, 0.0, p.z)
		left -= seg
	return Vector3(route[0].x, 0.0, route[0].z)


func _heading(d: float) -> Vector3:
	var a: Vector3 = route_point(d)
	var b: Vector3 = route_point(d + HEADING_LOOK)
	if (b - a).length_squared() < 0.0001:
		a = route_point(d - HEADING_LOOK)
		b = route_point(d)
	var dir: Vector3 = b - a
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT


func _apply_pose() -> void:
	var dir: Vector3 = _heading(distance)
	var right: Vector3 = Vector3(-dir.z, 0.0, dir.x)
	var p: Vector3 = route_point(distance) + right * lateral
	position = Vector3(p.x, position.y, p.z)
	rotation = Vector3(0.0, atan2(-dir.z, dir.x), 0.0)
	if hide_beyond > 0.0:
		visible = not _waiting_at_end and absf(p.x) < hide_beyond and absf(p.z) < hide_beyond
	else:
		visible = not _waiting_at_end


func _start_is_clear() -> bool:
	var start: Vector3 = _to_global(route_point(0.0))
	for car: MovingCar in _cars:
		if is_instance_valid(car) and car != self and car.visible and _flat(_xf(car).origin).distance_to(_flat(start)) < 9.0:
			return false
	return true


func _to_global(p: Vector3) -> Vector3:
	var parent: Node3D = get_parent() as Node3D
	return _xf(parent) * p if parent != null else p


## The node's global transform; its local one outside the scene tree (unit tests).
static func _xf(node: Node3D) -> Transform3D:
	return node.global_transform if node.is_inside_tree() else node.transform


# ---------------------------------------------------------------- traffic


func _quake_has_hit() -> bool:
	if state == null:
		return false
	var phase: int = state.get(&"current_phase")
	return phase == GameStateScript.Phase.QUAKE or phase == GameStateScript.Phase.MITIGATION \
			or phase == GameStateScript.Phase.EVACUATION


## Refreshes the people and cars to watch: the group "town_evacuees" (people and other
## cars) and the player. Outside the scene tree (unit tests) the lists are left as set.
func _collect_obstacles() -> void:
	if not is_inside_tree():
		return
	_people.clear()
	_cars.clear()
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		if node == self or not node is Node3D:
			continue
		if node is MovingCar:
			_cars.append(node as MovingCar)
		else:
			_people.append(node as Node3D)
	var who: Node3D = player
	if who == null:
		var node: Node = get_viewport().get_camera_3d()
		while node != null and not node is CharacterBody3D:
			node = node.get_parent()
		who = node as Node3D
	if who != null:
		_people.append(who)


## Sets the people and cars to watch by hand (unit tests, outside the scene tree).
func watch(people: Array[Node3D], cars: Array[MovingCar]) -> void:
	_people = people
	_cars = cars


## Looks at the people and cars around. Returns (free distance ahead before the car must
## stop, INF if the way is clear; the sideways offset to pass people).
func _plan() -> Vector2:
	var xf: Transform3D = _xf(self)
	var fwd: Vector3 = _flat3(xf.basis.x).normalized()
	var right: Vector3 = _flat3(xf.basis.z).normalized()
	var room: float = INF
	var clear_side: float = _half_width + PERSON_CLEARANCE
	# People: each one rules out a band of sideways offsets; take the smallest offset
	# (towards the road centre) that passes everyone ahead.
	var bands: Array[Vector2] = []
	var nearest: Array[float] = []
	for person: Node3D in _people:
		if not is_instance_valid(person):
			continue
		var rel: Vector3 = _flat3(_xf(person).origin - xf.origin)
		var f: float = rel.dot(fwd)
		if f < -_half_length - 1.0 or f > _half_length + LOOK_AHEAD:
			continue
		var l_now: float = rel.dot(right)
		var l_lane: float = l_now + lateral
		bands.append(Vector2(l_lane - clear_side, l_lane + clear_side))
		nearest.append(f)
		if absf(l_now) < clear_side - 0.02 and f > -_half_length:
			room = minf(room, f - _half_length - PERSON_GAP)
	var side: float = 0.0
	if not bands.is_empty():
		var options: Array[float] = [0.0]
		for band: Vector2 in bands:
			options.append(band.y)
		options.sort()
		side = -1.0
		for s: float in options:
			if s < 0.0 or s > MAX_SWERVE:
				continue
			var ok: bool = true
			for band: Vector2 in bands:
				if s > band.x and s < band.y:
					ok = false
					break
			if ok:
				side = s
				break
		if side < 0.0:
			# No room to pass: stay in the lane and stop for whoever stands in it.
			side = 0.0
			for i: int in bands.size():
				var mid: float = (bands[i].x + bands[i].y) * 0.5
				if absf(mid) < clear_side and nearest[i] > -_half_length:
					room = minf(room, nearest[i] - _half_length - PERSON_GAP)
	# Cars: keep the gap to any car in the way (not to oncoming ones).
	for car: MovingCar in _cars:
		if not is_instance_valid(car) or not car.visible:
			continue
		# Cheap reject first: cars far away cannot be in the way.
		if _flat3(_xf(car).origin - xf.origin).length_squared() > NEAR_SQ:
			continue
		var gap: float = car_gap(car)
		if gap == INF:
			continue
		# Two cars in each other's way (at a crossing): the one made later goes first.
		if car.car_gap(self) < INF and car.get_instance_id() < get_instance_id() and not car.abandoned:
			continue
		room = minf(room, gap)
	return Vector2(room, side)


## Free distance to `other` if it is in this car's way ahead, else INF.
func car_gap(other: MovingCar) -> float:
	var xf: Transform3D = _xf(self)
	var fwd: Vector3 = _flat3(xf.basis.x).normalized()
	var right: Vector3 = _flat3(xf.basis.z).normalized()
	var oxf: Transform3D = _xf(other)
	var ofwd: Vector3 = _flat3(oxf.basis.x).normalized()
	var oright: Vector3 = _flat3(oxf.basis.z).normalized()
	if ofwd.dot(fwd) < -0.5:
		return INF
	var rel: Vector3 = _flat3(oxf.origin - xf.origin)
	var f: float = rel.dot(fwd)
	if f <= 0.0:
		return INF
	var ol: float = other._half_length
	var ow: float = other._half_width
	var ext_side: float = absf(ol * ofwd.dot(right)) + absf(ow * oright.dot(right))
	var ext_fwd: float = absf(ol * ofwd.dot(fwd)) + absf(ow * oright.dot(fwd))
	if absf(rel.dot(right)) > _half_width + ext_side + 0.2:
		return INF
	var gap: float = f - ext_fwd - _half_length - CAR_GAP
	if gap > LOOK_AHEAD:
		return INF
	return gap


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _flat3(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
