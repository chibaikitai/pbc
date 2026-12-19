class_name ItemProp
extends Node3D
## A small item model (bread, flashlight, ...) standing around the apartment.
## The Blender models carry hidden-by-script helper meshes (e.g. the flashlight's beam cone);
## hide_nodes names those so they stay invisible until a script switches them on.

@export var hide_nodes: PackedStringArray = []


func _ready() -> void:
	for node_name: String in hide_nodes:
		var node: Node3D = find_child(node_name, true, false) as Node3D
		if node != null:
			node.visible = false
