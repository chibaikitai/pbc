extends "res://tests/unit_test_base.gd"
## HumanRig.set_layers also puts the root node itself on the layer (held plush copy).


func test_set_layers_includes_a_bare_mesh_root() -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.layers = 1 << 11
	HumanRig.set_layers(mesh, 1 << 10)
	check_eq(mesh.layers, 1 << 10, "root mesh moved to the mirror layer")
	mesh.free()


func test_set_layers_covers_children() -> void:
	var root: Node3D = Node3D.new()
	var child: MeshInstance3D = MeshInstance3D.new()
	root.add_child(child)
	HumanRig.set_layers(root, 1 << 10)
	check_eq(child.layers, 1 << 10, "child mesh on the mirror layer")
	root.free()
