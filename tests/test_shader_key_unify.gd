extends "res://tests/unit_test_base.gd"
## ShaderKeyUnify: materials get the same shader features without changing the picture.


func test_plain_material_gets_shared_features() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.4, 0.6)
	check(ShaderKeyUnify.unify(m), "a plain material changes")
	check(m.use_z_clip_scale, "z clip scale on")
	check_eq(m.z_clip_scale, 1.0, "z clip scale 1 (no effect)")
	check(m.emission_enabled, "emission on")
	check_eq(m.emission, Color.BLACK, "emission black")
	check(not ShaderKeyUnify.is_glowing(m), "it does not glow")
	check(m.albedo_texture != null, "it has an albedo texture")
	check_eq(m.albedo_color, Color(0.2, 0.4, 0.6), "the colour is unchanged")


func test_second_call_changes_nothing() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	ShaderKeyUnify.unify(m)
	check(not ShaderKeyUnify.unify(m), "unify twice changes nothing the second time")


func test_glowing_material_keeps_its_glow() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.6)
	m.emission_energy_multiplier = 2.5
	ShaderKeyUnify.unify(m)
	check_eq(m.emission, Color(1.0, 0.9, 0.6), "emission colour kept")
	check_eq(m.emission_energy_multiplier, 2.5, "emission energy kept")


func test_set_glow_switches_by_energy() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission_energy_multiplier = 3.0
	ShaderKeyUnify.set_glow(m, false)
	check(m.emission_enabled, "emission stays enabled when off")
	check(not ShaderKeyUnify.is_glowing(m), "off: no glow")
	ShaderKeyUnify.set_glow(m, true)
	check_eq(m.emission_energy_multiplier, 3.0, "on again: the old energy")


func test_set_glow_on_material_that_never_glowed() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.emission = Color(0.5, 0.5, 0.5)
	ShaderKeyUnify.set_glow(m, true)
	check(ShaderKeyUnify.is_glowing(m), "switching on a non-glowing material makes it glow")


func test_anisotropic_filter_becomes_linear_mipmaps() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ShaderKeyUnify.unify(m)
	check_eq(m.texture_filter, BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "linear with mipmaps")


func test_nearest_filter_is_kept() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	ShaderKeyUnify.unify(m)
	check_eq(m.texture_filter, BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "the team's nearest filter stays")


func test_apply_walks_meshes_and_overrides() -> void:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	var surface_mat: StandardMaterial3D = StandardMaterial3D.new()
	mesh.material = surface_mat
	mi.mesh = mesh
	root.add_child(mi)
	var other: MeshInstance3D = MeshInstance3D.new()
	other.mesh = BoxMesh.new()
	var override: StandardMaterial3D = StandardMaterial3D.new()
	other.material_override = override
	root.add_child(other)
	check_eq(ShaderKeyUnify.apply(root), 2, "both materials changed")
	check(surface_mat.use_z_clip_scale and override.use_z_clip_scale, "both unified")
	root.free()
