class_name HintPulse
extends Node
## Makes its parent glow red for a moment (LeakHintRules timing) so the player notices it. Put
## it as a child of the thing to highlight; every MeshInstance3D below the parent gets a
## translucent red overlay (no lights, no shadows: WebGL safe). ScreenFlow finds it through the
## "hint_pulse" group and calls pulse() for the ids LeakHintRules.targets() returns.

const GROUP: StringName = &"hint_pulse"

## One of LeakHintRules.TARGET_*.
@export var hint_id: StringName = &""
## Only for the stove cabinet door's pulse: the door whose state decides door or valve.
@export var watch_door: CabinetDoor

var _meshes: Array[MeshInstance3D] = []
var _material: StandardMaterial3D
var _tween: Tween


func _ready() -> void:
	add_to_group(GROUP)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(1.0, 0.1, 0.05, 0.0)
	_collect(get_parent())


func _collect(node: Node) -> void:
	if node is MeshInstance3D:
		_meshes.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect(child)


## True when the watched door is open (false without a door).
func door_is_open() -> bool:
	return is_instance_valid(watch_door) and watch_door.is_open


## One glow of LeakHintRules.PULSE_SECONDS.
func pulse() -> void:
	stop()
	for mesh: MeshInstance3D in _meshes:
		mesh.material_overlay = _material
	_tween = create_tween()
	_tween.tween_method(_set_alpha, 0.0, LeakHintRules.PULSE_SECONDS, LeakHintRules.PULSE_SECONDS)
	_tween.tween_callback(stop)


func _set_alpha(t: float) -> void:
	_material.albedo_color.a = LeakHintRules.alpha_at(t)


func stop() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == _material:
			mesh.material_overlay = null
