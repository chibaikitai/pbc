extends Node3D
## Planar mirror: a SubViewport camera renders the reflected view onto the mirror quad.
##
## WebGL cost: every update renders the scene a second time, so the reflection only updates
## while the mirror is on screen, in front of the player's camera and within
## `max_update_distance`. Otherwise it keeps its last image. The reflection camera stops at
## `reflection_far`, so a mirror never draws the town far behind it.

@export var mirror_size: Vector2 = Vector2(0.7, 0.8)
@export var pixels_per_meter: int = 800
## The reflection stops updating when the player's camera is farther away than this (meters).
@export var max_update_distance: float = 8.0
## Far clip of the reflection camera (meters). Keeps the town and skyline out of the mirror.
@export var reflection_far: float = 10.0

@onready var viewport: SubViewport = $SubViewport
@onready var mirror_camera: Camera3D = $SubViewport/MirrorCamera
@onready var mirror_mesh: MeshInstance3D = $MirrorMesh
@onready var frame_mesh: MeshInstance3D = $FrameMesh
@onready var on_screen: VisibleOnScreenNotifier3D = $OnScreenNotifier


func _ready() -> void:
	var quad := mirror_mesh.mesh as QuadMesh
	if quad:
		quad.size = mirror_size

	var frame := frame_mesh.mesh as BoxMesh
	if frame:
		frame.size = Vector3(mirror_size.x + 0.04, mirror_size.y + 0.04, 0.03)

	on_screen.aabb = AABB(Vector3(-mirror_size.x * 0.5, -mirror_size.y * 0.5, -0.02),
			Vector3(mirror_size.x, mirror_size.y, 0.06))

	viewport.size = Vector2i(
		maxi(64, int(mirror_size.x * pixels_per_meter)),
		maxi(64, int(mirror_size.y * pixels_per_meter))
	)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var mat := mirror_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter("reflection_tex", viewport.get_texture())


func _process(_delta: float) -> void:
	var main_cam := get_viewport().get_camera_3d()
	if not is_instance_valid(main_cam) or main_cam == mirror_camera:
		_set_updating(false)
		return

	var normal := global_transform.basis.z.normalized()
	var dist := normal.dot(main_cam.global_position - global_position)
	var near_enough: bool = main_cam.global_position.distance_to(global_position) <= max_update_distance
	if dist <= 0.05 or not near_enough or not on_screen.is_on_screen():
		_set_updating(false)
		return
	_set_updating(true)

	var reflected_pos := main_cam.global_position - 2.0 * dist * normal
	var mirror_up := global_transform.basis.y.normalized()

	mirror_camera.look_at_from_position(reflected_pos, reflected_pos + normal, mirror_up)

	var delta := global_position - reflected_pos
	var cam_right := mirror_camera.global_transform.basis.x.normalized()
	var cam_up := mirror_camera.global_transform.basis.y.normalized()
	var offset := Vector2(delta.dot(cam_right), delta.dot(cam_up))

	mirror_camera.set_frustum(mirror_size.y, offset, dist, maxf(dist + 0.1, reflection_far))


func _set_updating(on: bool) -> void:
	var mode: SubViewport.UpdateMode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if viewport.render_target_update_mode != mode:
		viewport.render_target_update_mode = mode
