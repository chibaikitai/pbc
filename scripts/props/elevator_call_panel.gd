class_name ElevatorCallPanel
extends Node3D
## Hallway elevator call panel: assigns `floor_number` to its child call buttons on ready.

@export var floor_number: int = 6


func _ready() -> void:
	for child in get_children():
		if "target_floor" in child:
			child.target_floor = floor_number
