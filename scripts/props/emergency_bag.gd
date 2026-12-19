class_name EmergencyBagProp
extends Interactable
## Collectible 3D emergency backpack in the apartment; picking it up enables bag packing (`[B]`).
## While Mission 2 runs and it is still here it glows (MissionGlow), so the player takes it.


func _ready() -> void:
	add_to_group(MissionGlow.GROUP)


func set_mission_glow(on: bool) -> void:
	MissionGlow.apply(self, on and not is_queued_for_deletion())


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
