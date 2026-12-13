extends Node3D

@export var mirror_size: Vector2 = Vector2(0.7, 0.8)
@export var pixels_per_meter: int = 800

@onready var viewport: SubViewport = $SubViewport
@onready var mirror_camera: Camera3D = $SubViewport/MirrorCamera
@onready var mirror_mesh: MeshInstance3D = $MirrorMesh
@onready var frame_mesh: MeshInstance3D = $FrameMesh


func _ready() -> void:
	var quad := mirror_mesh.mesh as QuadMesh
	if quad:
		quad.size = mirror_size

	var frame := frame_mesh.mesh as BoxMesh
	if frame:
		frame.size = Vector3(mirror_size.x + 0.04, mirror_size.y + 0.04, 0.03)

	viewport.size = Vector2i(
		maxi(64, int(mirror_size.x * pixels_per_meter)),
		maxi(64, int(mirror_size.y * pixels_per_meter))
	)

	var mat := mirror_mesh.get_surface_override_material(0) as ShaderMaterial
	if mat:
		mat.set_shader_parameter("reflection_tex", viewport.get_texture())


func _process(_delta: float) -> void:
	var main_cam := get_viewport().get_camera_3d()
	if not is_instance_valid(main_cam) or main_cam == mirror_camera:
		return

	var normal := global_transform.basis.z.normalized()
	var dist := normal.dot(main_cam.global_position - global_position)
	if dist <= 0.05:
		return

	var reflected_pos := main_cam.global_position - 2.0 * dist * normal
	var mirror_up := global_transform.basis.y.normalized()

	mirror_camera.look_at_from_position(reflected_pos, reflected_pos + normal, mirror_up)

	var delta := global_position - reflected_pos
	var cam_right := mirror_camera.global_transform.basis.x.normalized()
	var cam_up := mirror_camera.global_transform.basis.y.normalized()
	var offset := Vector2(delta.dot(cam_right), delta.dot(cam_up))

	mirror_camera.set_frustum(mirror_size.y, offset, dist, main_cam.far)
