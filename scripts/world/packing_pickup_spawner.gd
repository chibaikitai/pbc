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
## In the genkan, centred on the doorway into the flat (the doorway is about 1.5 m wide and the
## bag plus the player's 0.7 m body leave no gap either side).
const BAG_POSITION: Vector3 = Vector3(0.0, 0.1, -3.4)


func _ready() -> void:
	var backpack: Node3D = BAG_SCENE.instantiate() as Node3D
	# The red backpack stands in the genkan, right in front of the doorway to the flat, so the
	# player has to pick it up to get in. Its front (the zip pocket) faces the front door.
	backpack.position = BAG_POSITION
	backpack.rotation.y = PI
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
