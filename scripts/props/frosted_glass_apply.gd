extends Node3D
## Put on the instanced bath_door_leaf.glb: swaps the glass mesh ("FrostedGlass") to the blurring shader material.

const FROST := preload("res://assets/materials/frosted_glass.tres")

func _ready() -> void:
	var glass := find_child("FrostedGlass", true, false) as MeshInstance3D
	if glass:
		glass.material_override = FROST
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		push_warning("frosted_glass_apply: no node named FrostedGlass found")
