class_name FireGlow
extends Node3D
## The window glows red when a fire breaks out nearby (Screen 12, #13): a red haze beyond the
## balcony plus one red light on the balcony. Call start() to begin and stop() for a new run.
## ScreenFlow finds it through the "fire_glow" group, so it needs no scene reference.
## WebGL light budget: one OmniLight3D, no shadows, short range, never baked.

const GROUP: StringName = &"fire_glow"
## Seconds to fade in, and the time of one flicker.
const FADE_SECONDS: float = 1.5
const FLICKER_SECONDS: float = 0.9
const LIGHT_ENERGY_HIGH: float = 1.6
const LIGHT_ENERGY_LOW: float = 1.0
const HAZE_ALPHA_HIGH: float = 0.75
const HAZE_ALPHA_LOW: float = 0.55

@onready var light: OmniLight3D = %GlowLight
@onready var haze: MeshInstance3D = %Haze

var _tween: Tween
var _active: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_apply(0.0)


func is_active() -> bool:
	return _active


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
	var material: StandardMaterial3D = haze.get_surface_override_material(0) as StandardMaterial3D
	if material != null:
		material.albedo_color.a = HAZE_ALPHA_HIGH * amount
	haze.visible = amount > 0.0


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
	var material: StandardMaterial3D = haze.get_surface_override_material(0) as StandardMaterial3D
	if material != null:
		material.albedo_color.a = lerpf(HAZE_ALPHA_LOW, HAZE_ALPHA_HIGH, t)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
