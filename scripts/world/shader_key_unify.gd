class_name ShaderKeyUnify
extends RefCounted
## Web performance: gives the level's materials as few different shaders as possible.
##
## Measured in Chrome on Windows (2026-12-21, WebGL hook): every distinct StandardMaterial3D
## setup costs one big "all light types" shader program plus its instanced twin, about 1.75 s
## each, while the light-specific programs take about 30 ms. Those big programs were 84 of the
## 104 s of shader compiling, and every one first needed during play froze the game for 2-4 s
## (picking up an item, riding the elevator, the autolock). So the loading time is about
## (number of distinct setups) x 3.5 s.
##
## Setups are merged by switching features ON in a way that draws the same picture, so a
## material with the feature and one without it share one shader:
##  - Z clip scale on everywhere with scale 1.0 (no effect). Held items and the hand only change
##    the scale (a uniform), so holding something no longer needs a new shader per material.
##  - Emission on everywhere, black where nothing glows. Lamps and screens are switched off by
##    energy (set_glow()), never by emission_enabled, so switching a light needs no new shader.
##  - A shared 1x1 white albedo texture on materials without one (white x colour = colour).
##  - Anisotropic filtering (TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC) becomes plain
##    linear with mipmaps like the 460-odd other model materials.
## Call apply() after the level is built and before the first 3D frame (test_room.gd _ready()),
## and unify() on a StandardMaterial3D made in code before it is drawn. Materials are shared
## resources, so every instance changes; calling it again does nothing new.

const Z_CLIP_OFF: float = 1.0
## Material meta key: the emission energy a glowing material has when it is lit.
const LIT_ENERGY_META: StringName = &"shader_key_unify_lit_energy"

static var _white: ImageTexture = null


## Unifies every BaseMaterial3D used under root. Returns how many materials changed.
static func apply(root: Node) -> int:
	var changed: Dictionary = {}
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = node as GeometryInstance3D
		_fix(g.material_override, changed)
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = g as MeshInstance3D
			for surface: int in mi.mesh.get_surface_count():
				_fix(mi.get_active_material(surface), changed)
		elif g is CSGPrimitive3D:
			_fix((g as CSGPrimitive3D).material, changed)
	return changed.size()


static func _fix(material: Material, changed: Dictionary) -> void:
	if material == null or changed.has(material):
		return
	if material is BaseMaterial3D and unify(material as BaseMaterial3D):
		changed[material] = true


## Unifies one material. Returns true if something changed. The picture stays the same.
static func unify(m: BaseMaterial3D) -> bool:
	var changed: bool = false
	if not m.use_z_clip_scale:
		m.use_z_clip_scale = true
		m.z_clip_scale = Z_CLIP_OFF
		changed = true
	if not m.emission_enabled:
		m.emission_enabled = true
		m.emission = Color.BLACK
		m.emission_energy_multiplier = 0.0
		changed = true
	if m.albedo_texture == null:
		m.albedo_texture = white_texture()
		changed = true
	if m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		changed = true
	return changed


## Lights or darkens a glowing material without changing its shader: emission stays enabled and
## the energy goes to 0 (off) or back to the energy it had (on).
static func set_glow(m: BaseMaterial3D, on: bool) -> void:
	if not m.has_meta(LIT_ENERGY_META):
		var energy: float = m.emission_energy_multiplier if m.emission_enabled else 1.0
		m.set_meta(LIT_ENERGY_META, energy if energy > 0.0 else 1.0)
	m.emission_enabled = true
	m.emission_energy_multiplier = float(m.get_meta(LIT_ENERGY_META)) if on else 0.0


## True if the material glows now (emission on with some energy).
static func is_glowing(m: BaseMaterial3D) -> bool:
	return m.emission_enabled and m.emission_energy_multiplier > 0.0


## The shared 1x1 white texture.
static func white_texture() -> ImageTexture:
	if _white == null:
		var image: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(image)
	return _white
