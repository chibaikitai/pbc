class_name FireFlames
extends Node3D
## Flames and smoke on the burning house near the apartment (#97). They start together with the
## red window glow (FireGlow): ScreenFlow finds both through the "fire_glow" group and calls
## start() when Screen 12 begins and stop() on a new run.
## WebGL budget: two CPUParticles3D emitters (about 80 billboard quads in all), unshaded
## materials and NO real lights; the red glow of the fire is FireGlow's single light.

const GROUP: StringName = &"fire_glow"
## Metres above the flames that the view aims at (see look_point()).
const SMOKE_LOOK_HEIGHT: float = 7.0

@onready var flames: CPUParticles3D = %Flames
@onready var smoke: CPUParticles3D = %Smoke

var _active: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_apply(false)


func is_active() -> bool:
	return _active


## Where the view should look to see the fire: the base of the smoke column, above the flames,
## because the house roof is below the window and the balcony wall hides it.
func look_point() -> Vector3:
	return flames.global_position + Vector3(0.0, SMOKE_LOOK_HEIGHT, 0.0)


func start() -> void:
	if _active:
		return
	_active = true
	_apply(true)


func stop() -> void:
	_active = false
	_apply(false)


## Hidden and not emitting while off, so no particle is left over from an earlier run.
func _apply(on: bool) -> void:
	visible = on
	# Particle emission can only be switched inside the tree (a bare instance in a unit test
	# has no tree); `visible` already hides everything.
	if not is_inside_tree():
		return
	flames.emitting = on
	smoke.emitting = on
	if on:
		flames.restart()
		smoke.restart()
