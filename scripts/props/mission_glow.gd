class_name MissionGlow
extends RefCounted
## Makes a belonging glow while Mission 2 runs, so the player notices what to take (#189).
##
## A prop that the player should take when evacuating joins GROUP and has a method
## `set_mission_glow(on: bool)` that calls MissionGlow.apply(self, on) (unless it has already been
## taken). The level controller (test_room.gd) calls the group whenever the mission changes, using
## MissionRules.belongings_glow(). The glow is a pulsing, additive material_overlay on every mesh
## under the prop (belonging_glow.gdshader): no real light and no post-process glow, so it works in
## gl_compatibility (WebGL 2.0). One shared material; it has no per-prop state.

const GROUP: StringName = &"mission_belongings"
const METHOD: StringName = &"set_mission_glow"
const GLOW_SHADER: Shader = preload("res://assets/shaders/belonging_glow.gdshader")

static var _material: ShaderMaterial


## Sets (on) or clears (off) the glow overlay on every MeshInstance3D under root.
static func apply(root: Node, on: bool) -> void:
	if root == null:
		return
	var overlay: Material = material() if on else null
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = overlay
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_overlay = overlay


## The shared glow material.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = GLOW_SHADER
	return _material


## True when any mesh under root has the glow on.
static func is_glowing(root: Node) -> bool:
	if root == null:
		return false
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).material_overlay == _material and _material != null:
			return true
	return false
