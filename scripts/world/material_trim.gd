class_name MaterialTrim
extends RefCounted
## Web performance: every distinct StandardMaterial3D feature set generates its own shader that
## the browser must compile before the first frame (about 4.4 s each with its instanced twin,
## measured with ANGLE on Windows). This pass folds look-alike materials into one shader without
## changing the picture. Only materials embedded in a .glb are touched; call apply() before the
## first 3D frame (test_room.gd _ready()). The materials are shared resources, so every instance
## changes, and calling it again does nothing new.
##
## 1. Black emission: the glTF importer switches emission on for materials whose emission colour
##    is black (nothing glows), and an enabled emission adds a texture lookup to the shader code.
##    Emission is switched off on them.
## 2. Window emission: textured grey emission is `colour * texture` in MULTIPLY mode, which is a
##    second emission shader next to the ADD one the lamps use. `black + texture` in ADD mode with
##    the grey level as the energy is the same picture, so they share the lamps' shader.

const BLACK_LIMIT: float = 0.002
const GREY_TOLERANCE: float = 0.01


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
	return should_switch_off(material) or should_fold_multiply(material)


static func should_switch_off(material: Material) -> bool:
	var m: BaseMaterial3D = material as BaseMaterial3D
	if m == null or not m.emission_enabled or m.emission_texture != null:
		return false
	if not m.resource_path.contains(".glb"):
		return false
	return is_black(m.emission)


static func should_fold_multiply(material: Material) -> bool:
	var m: BaseMaterial3D = material as BaseMaterial3D
	if m == null or not m.emission_enabled or m.emission_texture == null:
		return false
	if m.emission_operator != BaseMaterial3D.EMISSION_OP_MULTIPLY or not m.resource_path.contains(".glb"):
		return false
	return is_grey(m.emission)


static func is_black(color: Color) -> bool:
	return color.r <= BLACK_LIMIT and color.g <= BLACK_LIMIT and color.b <= BLACK_LIMIT


static func is_grey(color: Color) -> bool:
	return absf(color.r - color.g) <= GREY_TOLERANCE and absf(color.g - color.b) <= GREY_TOLERANCE


static func _fix(material: Material, changed: Dictionary) -> void:
	if material == null or changed.has(material):
		return
	var m: BaseMaterial3D = material as BaseMaterial3D
	if should_switch_off(material):
		m.emission_enabled = false
		changed[material] = true
	elif should_fold_multiply(material):
		var level: float = m.emission.srgb_to_linear().r
		m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		m.emission = Color.BLACK
		m.emission_energy_multiplier *= level
		changed[material] = true
