class_name GlassPatch
extends Area3D
## A patch of broken glass on the floor: a few dozen glass-coloured triangles (one mesh, no
## textures, no shadows) and a trigger over them. Stepping into it without shoes hurts the foot
## (flash, shake, notice; GameState.step_on_glass records the first one). It is only there after the quake.

const GLASS_COLOR: Color = Color(0.78, 0.92, 1.0, 0.55)

@export var size: Vector2 = Vector2(0.8, 0.6)
@export var shard_count: int = 60
@export var seed_value: int = 1


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(size.x, 0.3, size.y)
	shape.shape = box
	shape.position = Vector3(0.0, 0.15, 0.0)
	add_child(shape)
	_build_shards()
	body_entered.connect(_on_body_entered)
	visible = false
	monitoring = false  # off until the quake is over (see `activate`)


func activate() -> void:
	visible = true
	monitoring = true


func _build_shards() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	for i: int in shard_count:
		# Most pieces lie near the centre; a few have flown out to the edge.
		var spread: float = pow(rng.randf(), 0.7)
		var angle: float = rng.randf() * TAU
		var centre: Vector3 = Vector3(cos(angle) * spread * size.x * 0.5, rng.randf() * 0.004, sin(angle) * spread * size.y * 0.5)
		var piece: float = rng.randf_range(0.015, 0.05) * (1.5 if i % 9 == 0 else 1.0)
		var turn: float = rng.randf() * TAU
		var corners: Array[Vector3] = []
		for k: int in 3:
			var a: float = turn + k * TAU / 3.0 + rng.randf_range(-0.5, 0.5)
			var r: float = piece * rng.randf_range(0.5, 1.0)
			corners.append(centre + Vector3(cos(a) * r, rng.randf() * 0.006, sin(a) * r))
		for corner: Vector3 in corners:
			verts.append(corner)
			normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = GLASS_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.metallic = 0.3
	material.metallic_specular = 1.0
	material.roughness = 0.05
	mesh.surface_set_material(0, material)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


const PAIN_SCENE: PackedScene = preload("res://scenes/ui/pain_flash.tscn")
const PAIN_SHAKE: float = 0.06


## Every step onto a patch without shoes hurts (red flash, a shake, the notice); only the first
## one is recorded for scoring (GameState.step_on_glass).
func _on_body_entered(body: Node3D) -> void:
	if not GymShelterGoal.is_player(body) or not GameState.shoes_off:
		return
	GameState.step_on_glass()
	ShoesProp.show_notice(body, "notice.glass.cut")
	body.add_child(PAIN_SCENE.instantiate())
	if body.has_method("apply_camera_shake"):
		body.call("apply_camera_shake", PAIN_SHAKE)
