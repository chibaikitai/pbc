class_name PackingPickupSpawner
extends Node3D
## Places the collectible bag items in the apartment.
##
## Item locations are chosen in the scene, not in code: add a Marker3D under the
## `PackingSpots` node and name it after the item ID (for example `power_bank`).
## A pickup appears at that marker. See docs/ITEMS.md for the IDs.
##
## Items are only ever obtained in the room: the bag starts empty. Most items are placed
## 3D props (see `ItemProp`); the bookshelf items are taken from the shelf.

const PICKUP_SCENE: PackedScene = preload("res://scenes/props/packing_pickup.tscn")
const BAG_SCENE: PackedScene = preload("res://scenes/props/emergency_bag.tscn")
const SPOTS_NODE: String = "PackingSpots"


func _ready() -> void:
	var backpack: Node3D = BAG_SCENE.instantiate() as Node3D
	# For now it stands in front of the kitchen run, turned along the counter so the hallway stays open.
	backpack.position = Vector3(-1.75, 0.1, -1.5)
	backpack.rotation.y = PI / 2.0
	add_child(backpack)
	var spots: Node = null
	if get_parent() != null:
		spots = get_parent().get_node_or_null(SPOTS_NODE)
	for item: ItemDefinition in ItemCatalog.all_items():
		if ItemCatalog.SHELF_ITEM_IDS.has(item.id):
			continue  # taken from the bookshelf instead
		var marker: Marker3D = null
		if spots != null:
			marker = spots.get_node_or_null(item.id) as Marker3D
		if marker != null:
			var pickup: PackingPickup = PICKUP_SCENE.instantiate() as PackingPickup
			pickup.item_id = item.id
			add_child(pickup)
			pickup.global_position = marker.global_position
