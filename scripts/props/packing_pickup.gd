class_name PackingPickup
extends Interactable
## Temporary 2D stand-in for a future 3D item, with a stable catalog ID.

@export var item_id: String = ""
@onready var sprite: Sprite3D = $Sprite3D


func _ready() -> void:
	if ItemCatalog.has_item(item_id):
		sprite.texture = load("res://assets/images/bag_items/%s.png" % item_id) as Texture2D


func get_prompt() -> String:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory == null or not inventory.held_id.is_empty() or ShelfItemProp.held != null or not ItemCatalog.has_item(item_id):
		return ""
	return GameText.format("prompt.pickup.item", [ItemCatalog.get_item(item_id).display_name])


func interact(interactor: Node) -> void:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and inventory.take_item(item_id):
		super.interact(interactor)
		queue_free()
