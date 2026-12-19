class_name PackingPickupSpawner
extends Node3D
## Places the collectible bag items in the apartment.
##
## Item locations are chosen in the scene, not in code: add a Marker3D under the
## `PackingSpots` node and name it after the item ID (for example `flashlight`).
## A pickup appears at that marker. See docs/ITEMS.md for the IDs.
##
## TEMPORARY: any catalog item without a marker is given to the player at the start
## of the run, so the bag minigame stays playable until every item has a spot.
## Delete GIVE_UNPLACED_ITEMS (and its fallback) once Mentaiko has placed them all.

const PICKUP_SCENE: PackedScene = preload("res://scenes/props/packing_pickup.tscn")
const BAG_SCENE: PackedScene = preload("res://scenes/props/emergency_bag.tscn")
const SPOTS_NODE: String = "PackingSpots"
const GIVE_UNPLACED_ITEMS: bool = true


func _ready() -> void:
	var backpack: Node3D = BAG_SCENE.instantiate() as Node3D
	# For now it stands in front of the kitchen run, turned along the counter so the hallway stays open.
	backpack.position = Vector3(-1.75, 0.1, -1.5)
	backpack.rotation.y = PI / 2.0
	add_child(backpack)
	var spots: Node = null
	if get_parent() != null:
		spots = get_parent().get_node_or_null(SPOTS_NODE)
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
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
		elif GIVE_UNPLACED_ITEMS and inventory != null:
			inventory.grant_item(item.id)
