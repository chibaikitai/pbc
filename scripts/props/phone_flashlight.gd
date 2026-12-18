class_name PhoneFlashlight
extends RefCounted
## The smartphone's flashlight (Screen 11 phone, #12): one SpotLight3D on the player camera.
## ScreenFlow calls set_on() when the phone reports flashlight_toggled. The light is made from
## code on first use, so player.tscn needs no edit and the light costs nothing until it is used.
## WebGL light budget (CLAUDE.md §3): no shadows, short range, one light only.

const NODE_NAME: String = "PhoneFlashlight"
const RANGE: float = 8.0
const ENERGY: float = 2.0
const ANGLE_DEGREES: float = 28.0
## Slightly right of and below the eye, where the phone is held. A SpotLight3D shines
## along its -Z axis, the same way the camera looks, so no rotation is needed.
const OFFSET: Vector3 = Vector3(0.12, -0.08, 0.0)


## Turns the flashlight on or off. Creates the light the first time it is turned on.
static func set_on(camera: Camera3D, on: bool) -> void:
	if not is_instance_valid(camera):
		return
	var light: SpotLight3D = get_light(camera)
	if light == null:
		if not on:
			return
		light = _create_light()
		camera.add_child(light)
	light.visible = on


## The flashlight under this camera, or null if it was never turned on.
static func get_light(camera: Camera3D) -> SpotLight3D:
	if not is_instance_valid(camera):
		return null
	return camera.get_node_or_null(NODE_NAME) as SpotLight3D


static func _create_light() -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.name = NODE_NAME
	light.position = OFFSET
	light.shadow_enabled = false
	light.spot_range = RANGE
	light.spot_angle = ANGLE_DEGREES
	light.light_energy = ENERGY
	light.light_color = Color(1.0, 0.97, 0.92)
	# The flashlight only lights the scene; it must not bake into the lightmap.
	light.light_bake_mode = Light3D.BAKE_DISABLED
	return light
