class_name PackingPickupSpawner
extends Node3D
## Temporary placements until the team supplies final 3D models and locations.

const PICKUP_SCENE: PackedScene = preload("res://scenes/props/packing_pickup.tscn")
const BAG_SCENE: PackedScene = preload("res://scenes/props/emergency_bag.tscn")


func _ready() -> void:
	var backpack: Node3D = BAG_SCENE.instantiate() as Node3D
	backpack.position = Vector3(-0.85, 0.1, 0.35)
	add_child(backpack)
	var items: Array[ItemDefinition] = ItemCatalog.all_items()
	for i: int in range(items.size()):
		var pickup: PackingPickup = PICKUP_SCENE.instantiate() as PackingPickup
		pickup.item_id = items[i].id
		# Three visible groups around the apartment; each pickup remains independently targetable.
		var group: int = i / 10
		var in_group: int = i % 10
		var column: int = in_group % 5
		var row: int = in_group / 5
		match group:
			0:
				pickup.position = Vector3(-1.35 + column * 0.30, 0.95 + row * 0.31, 1.1)
			1:
				pickup.position = Vector3(-1.55 + column * 0.30, 0.95 + row * 0.31, -2.0)
			_:
				pickup.position = Vector3(0.75 + column * 0.30, 0.95 + row * 0.31, 1.4)
		add_child(pickup)
