extends "res://tests/unit_test_base.gd"
## MaterialTrim: black emission on glTF materials is switched off, glowing ones are kept.


func _glb_material(emission: Color, with_texture: bool) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.resource_path = "res://assets/models/test.glb::StandardMaterial3D_x"
	m.emission_enabled = true
	m.emission = emission
	if with_texture:
		m.emission_texture = PlaceholderTexture2D.new()
	return m


func test_black_emission_is_trimmed() -> void:
	check(MaterialTrim.should_change(_glb_material(Color.BLACK, false)), "black emission trimmed")


func test_glowing_emission_is_kept() -> void:
	check(not MaterialTrim.should_change(_glb_material(Color(1.0, 0.9, 0.7), false)), "glow kept")


func test_emission_texture_is_kept() -> void:
	check(not MaterialTrim.should_change(_glb_material(Color.BLACK, true)), "textured emission kept")


func test_only_glb_materials_change() -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.emission_enabled = true
	m.emission = Color.BLACK
	check(not MaterialTrim.should_change(m), "a material that is not from a glb is left alone")


func test_grey_multiply_emission_is_folded_into_add() -> void:
	var m: StandardMaterial3D = _glb_material(Color(0.5, 0.5, 0.5), true)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	check(MaterialTrim.should_change(m), "grey multiply folded")
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.material = m
	mi.mesh = mesh
	root.add_child(mi)
	check_eq(MaterialTrim.apply(root), 1, "one material changed")
	check_eq(m.emission_operator, BaseMaterial3D.EMISSION_OP_ADD, "now ADD")
	check(MaterialTrim.is_black(m.emission), "colour is black")
	check_eq(snappedf(m.emission_energy_multiplier, 0.001), snappedf(Color(0.5, 0.5, 0.5).srgb_to_linear().r, 0.001), "energy carries the grey level")
	root.free()


func test_coloured_multiply_emission_is_kept() -> void:
	var m: StandardMaterial3D = _glb_material(Color(1.0, 0.2, 0.1), true)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	check(not MaterialTrim.should_change(m), "coloured emission kept as multiply")


func test_apply_switches_emission_off_once() -> void:
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	var m: StandardMaterial3D = _glb_material(Color.BLACK, false)
	mesh.material = m
	mi.mesh = mesh
	root.add_child(mi)
	check_eq(MaterialTrim.apply(root), 1, "one material changed")
	check(not m.emission_enabled, "emission is off")
	check_eq(MaterialTrim.apply(root), 0, "second call changes nothing")
	root.free()
