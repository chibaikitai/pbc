class_name OneSidedMaterials
extends RefCounted
## Web performance: the furniture and item models (assets/models/*.glb) were exported from Blender
## double-sided, so Godot imports their materials with cull_mode = CULL_DISABLED. In the
## Compatibility renderer every double-sided lit material compiles an extra shader variant
## (DO_SIDE_CHECK), which cost about 35 s of the ~90 s shader-compile freeze at Game Start in
## the browser. The models are closed, so their back faces are never seen: draw them one-sided.
##
## Only opaque materials embedded in a .glb under assets/models/ are changed. See-through or
## cut-out materials (transparency, alpha scissor/hash) and the town models (doubleSided on
## purpose, e.g. fences and foliage cards) keep drawing both sides. Call apply() before the
## first 3D frame (test_room.gd _ready(); the title does not draw 3D). The materials are shared
## resources, so this changes every instance, and calling it again does nothing new.

const MODELS_DIR: String = "res://assets/models/"
const KEEP_DIRS: Array[String] = ["res://assets/models/town/"]


static func apply(root: Node) -> int:
	var changed: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			_fix(mi.get_active_material(i), changed)
	return changed.size()


static func should_change(material: Material) -> bool:
	var m: BaseMaterial3D = material as BaseMaterial3D
	if m == null or m.cull_mode != BaseMaterial3D.CULL_DISABLED:
		return false
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	var path: String = m.resource_path
	if not path.begins_with(MODELS_DIR) or not path.contains(".glb"):
		return false
	for keep in KEEP_DIRS:
		if path.begins_with(keep):
			return false
	return true


static func _fix(material: Material, changed: Dictionary) -> void:
	if material == null or changed.has(material) or not should_change(material):
		return
	(material as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_BACK
	changed[material] = true
