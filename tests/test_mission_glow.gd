extends "res://tests/unit_test_base.gd"
## MissionGlow (#189): the Mission 2 belongings glow is an overlay on every mesh of the prop and
## comes off again.


func _make_prop() -> Node3D:
	var root: Node3D = Node3D.new()
	var mesh_a: MeshInstance3D = MeshInstance3D.new()
	root.add_child(mesh_a)
	var model: Node3D = Node3D.new()
	root.add_child(model)
	var mesh_b: MeshInstance3D = MeshInstance3D.new()
	model.add_child(mesh_b)
	return root


func test_apply_sets_overlay_on_every_mesh() -> void:
	var root: Node3D = _make_prop()
	MissionGlow.apply(root, true)
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	check_eq(meshes.size(), 2, "two meshes")
	for node: Node in meshes:
		check((node as MeshInstance3D).material_overlay == MissionGlow.material(), "glow overlay set")
	check(MissionGlow.is_glowing(root), "is glowing")
	root.free()


func test_apply_off_clears_overlay() -> void:
	var root: Node3D = _make_prop()
	MissionGlow.apply(root, true)
	MissionGlow.apply(root, false)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		check((node as MeshInstance3D).material_overlay == null, "overlay cleared")
	check(not MissionGlow.is_glowing(root), "not glowing")
	root.free()


func test_glow_material_is_shared_shader() -> void:
	var material: ShaderMaterial = MissionGlow.material()
	check(material != null and material.shader != null, "has a shader")
	check(material == MissionGlow.material(), "one shared material")
	MissionGlow.apply(null, true)  # no crash
