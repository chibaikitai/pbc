extends "res://tests/unit_test_base.gd"
## StaticMeshMerge: meshes that share a material become one mesh, scripted parts stay.


func _box(material: Material, at: Vector3) -> MeshInstance3D:
	var arrays_mesh: ArrayMesh = ArrayMesh.new()
	var source: BoxMesh = BoxMesh.new()
	arrays_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.get_mesh_arrays())
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = arrays_mesh
	mi.set_surface_override_material(0, material)
	mi.position = at
	return mi


func test_group_key_separates_materials() -> void:
	var a: StandardMaterial3D = StandardMaterial3D.new()
	var b: StandardMaterial3D = StandardMaterial3D.new()
	var mi: MeshInstance3D = _box(a, Vector3.ZERO)
	check_eq(StaticMeshMerge.group_key(mi, 0, a), StaticMeshMerge.group_key(mi, 0, a), "same material, same key")
	check(StaticMeshMerge.group_key(mi, 0, a) != StaticMeshMerge.group_key(mi, 0, b), "other material, other key")
	mi.free()


func test_see_through_material_is_not_merged() -> void:
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi: MeshInstance3D = _box(glass, Vector3.ZERO)
	check_eq(StaticMeshMerge.group_key(mi, 0, glass), "", "transparent surface has no group")
	check(not StaticMeshMerge.is_mergeable(mi), "mesh with a see-through surface stays")
	mi.free()


func test_relative_transform_uses_local_chain() -> void:
	var root: Node3D = Node3D.new()
	var mid: Node3D = Node3D.new()
	mid.position = Vector3(1, 0, 0)
	var leaf: Node3D = Node3D.new()
	leaf.position = Vector3(0, 2, 0)
	root.add_child(mid)
	mid.add_child(leaf)
	check_eq(StaticMeshMerge.relative_transform(leaf, root).origin, Vector3(1, 2, 0), "origin is the sum")
	root.free()
