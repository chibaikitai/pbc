class_name FullLengthMirror
extends StaticBody3D
## Standing full-length mirror: its arched glass shows the real reflection of the room (and the
## player's avatar), using the same planar-mirror camera as the washroom mirror (mirror.gd).
##
## The glass is the model's `Mirror_Glass` mesh, which leans back a little: the reflection plane is
## taken from the mesh's own transform. The mirror camera only runs while the glass is on screen
## and close (mirror.gd), so the cost stays low.
##
## In the quake it falls over (QuakeAftermath calls `fall_over()` once the shaking has stopped): it
## tips forwards onto the floor and its reflection camera stops for good.

const MIRROR_SCENE: PackedScene = preload("res://scenes/props/mirror.tscn")
const GLASS_SHADER: Shader = preload("res://assets/shaders/mirror_arch.gdshader")

@export var glass_name: String = "Mirror_Glass"
## Reflection resolution: the glass is tall and thin, so a low value is enough.
@export var pixels_per_meter: int = 400

## How far it tips over (degrees about its own X axis, towards its front): nearly flat.
const FALL_ANGLE_DEG: float = 84.0
const FALL_SECONDS: float = 0.8

var _fallen: bool = false
var _tween: Tween = null


func _ready() -> void:
	var glass: MeshInstance3D = find_child(glass_name, true, false) as MeshInstance3D
	if glass == null:
		push_warning("FullLengthMirror: no mesh named %s" % glass_name)
		return
	var box: AABB = glass.get_aabb()
	var mirror: Node3D = MIRROR_SCENE.instantiate() as Node3D
	mirror.set("mirror_size", Vector2(box.size.x, box.size.y))
	mirror.set("pixels_per_meter", pixels_per_meter)
	add_child(mirror)
	mirror.global_transform = glass.global_transform * Transform3D(Basis.IDENTITY, box.get_center())
	(mirror.get_node("MirrorMesh") as Node3D).visible = false
	(mirror.get_node("FrameMesh") as Node3D).visible = false
	var material := ShaderMaterial.new()
	material.shader = GLASS_SHADER
	material.set_shader_parameter("glass_min", Vector2(box.position.x, box.position.y))
	material.set_shader_parameter("glass_size", Vector2(box.size.x, box.size.y))
	material.set_shader_parameter("reflection_tex", (mirror.get_node("SubViewport") as SubViewport).get_texture())
	glass.material_override = material
	glass.layers = 2  # the mirror camera (cull mask: layer 1 + 11) must not see its own glass


func has_fallen() -> bool:
	return _fallen


## The mirror topples forwards (once). The reflection stops updating and the stand no longer
## blocks the way: it lies low on the floor, over the glass patch (QuakeAftermath.PATCHES).
func fall_over() -> void:
	if _fallen:
		return
	_fallen = true
	var collision: CollisionShape3D = get_node_or_null(^"Collision") as CollisionShape3D
	if collision != null:
		collision.set_deferred(&"disabled", true)
	var mirror: Node = get_node_or_null(^"Mirror")
	if mirror != null:
		mirror.set_process(false)
		var viewport: SubViewport = mirror.get_node_or_null(^"SubViewport") as SubViewport
		if viewport != null:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:x", rotation.x + deg_to_rad(FALL_ANGLE_DEG), FALL_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
