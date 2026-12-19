class_name EmergencyBagProp
extends Interactable
## Collectible 3D emergency backpack in the apartment; picking it up enables bag packing (`[B]`).

func interact(interactor: Node) -> void:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null:
		if inventory.take_backpack():
			super.interact(interactor)
			queue_free()
		return
	GameState.request_bag_packing()
	super.interact(interactor)
	
func get_prompt() -> String:
	if get_tree().get_first_node_in_group(&"packing_inventory") != null:
		return GameText.get_text("prompt.bag.pickup")
	if GameState.bag_packed:
		return GameText.get_text("prompt.bag.repack")
	return GameText.get_text("prompt.bag.pack")
