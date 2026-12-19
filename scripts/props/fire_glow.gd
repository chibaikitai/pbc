class_name FireGlow
extends Node3D
## The window glows red when a fire breaks out nearby (Screen 12, #13): one red light on the
## balcony (there is no red panel; the flames are FireFlames). Call start() to begin and stop() for a new run.
## ScreenFlow finds it through the "fire_glow" group, so it needs no scene reference.
## WebGL light budget: one SpotLight3D, no shadows, short range, never baked.
## A spot, not an omni light: without shadows a light shines through walls, and an omni light on
## the balcony turned the bathroom next to it red (#181). The cone starts at the bathroom side of
## the balcony, so the bathroom is behind it, and points across the balcony and in through the
## sliding door (see lights_point()).

const GROUP: StringName = &"fire_glow"
## Seconds to fade in, and the time of one flicker.
## Shorter than ScreenFlow.FIRE_VIEW_SECONDS: the glow starts with the view turn and is full
## by the time the view reaches the window.
const FADE_SECONDS: float = 1.0
const FLICKER_SECONDS: float = 0.9
## Half the width of the balcony sliding door opening (the cutout is 1.6 m wide).
const WINDOW_HALF_WIDTH: float = 0.8
const LIGHT_ENERGY_HIGH: float = 1.6
const LIGHT_ENERGY_LOW: float = 1.0

@onready var light: SpotLight3D = %GlowLight
@onready var look_target: Marker3D = %LookTarget
@onready var window_target: Marker3D = %WindowTarget

var _tween: Tween
var _active: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_apply(0.0)


func is_active() -> bool:
	return _active


## Where the view should look to see the fire.
func look_point() -> Vector3:
	return look_target.global_position


## What to look at from `from` to see the fire at `fire_point` through the balcony window.
## The window faces +Z. If the straight line to the fire crosses the window plane inside the
## opening the player can see it, so look at the fire; otherwise (for example at the desk, where
## the line hits the wall beside the window) look at the middle of the window instead.
func aim_point(from: Vector3, fire_point: Vector3) -> Vector3:
	# FireGlow sits at the origin of the apartment, so the local position is the world position.
	var window: Vector3 = window_target.position
	var span: float = fire_point.z - from.z
	if absf(span) > 0.001:
		var crossing_x: float = from.x + (fire_point.x - from.x) * (window.z - from.z) / span
		if absf(crossing_x - window.x) <= WINDOW_HALF_WIDTH:
			return fire_point
	return window


## True when `point` (apartment space; FireGlow sits at its origin) is inside the light's cone
## and range, i.e. the red glow can fall on it.
func lights_point(point: Vector3) -> bool:
	var offset: Vector3 = point - light.position
	var distance: float = offset.length()
	if distance > light.spot_range:
		return false
	if distance < 0.001:
		return true
	var axis: Vector3 = -light.basis.z.normalized()
	return rad_to_deg(axis.angle_to(offset)) <= light.spot_angle


func start() -> void:
	if _active:
		return
	_active = true
	_kill_tween()
	_tween = create_tween()
	_tween.tween_method(_apply, 0.0, 1.0, FADE_SECONDS)
	_tween.tween_callback(_start_flicker)


func stop() -> void:
	_active = false
	_kill_tween()
	_apply(0.0)


## `amount` 0 = off, 1 = full glow.
func _apply(amount: float) -> void:
	light.visible = amount > 0.0
	light.light_energy = LIGHT_ENERGY_HIGH * amount


func _start_flicker() -> void:
	if not _active:
		return
	_kill_tween()
	_tween = create_tween().set_loops()
	_tween.tween_method(_flicker, 1.0, 0.0, FLICKER_SECONDS * 0.5)
	_tween.tween_method(_flicker, 0.0, 1.0, FLICKER_SECONDS * 0.5)


## `t` 1 = brightest, 0 = dimmest.
func _flicker(t: float) -> void:
	light.light_energy = lerpf(LIGHT_ENERGY_LOW, LIGHT_ENERGY_HIGH, t)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
