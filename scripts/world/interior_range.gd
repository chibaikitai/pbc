class_name InteriorRange
extends Node
## Stops drawing the flat's interior props when the camera is far from them. The flat is small
## (nothing inside is more than about 12 m from the player's eye), but from the street, the
## forecourt or the 1F lobby, 15-30 m away, the walls hide the props and the engine still drew
## them (about 1,000 draw calls at the game's start, which the web build pays 7.7 us each).
## Sets visibility_range_end on every GeometryInstance3D below `targets` (hard cut, no fade).

@export var targets: Array[NodePath] = []
@export var range_end: float = 14.0


func _ready() -> void:
	for path: NodePath in targets:
		var node: Node = get_node_or_null(path)
		if node != null:
			apply_range(node, range_end)


static func apply_range(node: Node, range_end_m: float) -> int:
	var count: int = 0
	if node is GeometryInstance3D:
		var gi: GeometryInstance3D = node as GeometryInstance3D
		if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > range_end_m:
			gi.visibility_range_end = range_end_m
			count += 1
	for child: Node in node.get_children():
		count += apply_range(child, range_end_m)
	return count
