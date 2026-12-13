class_name EmergencyBagProp
extends Interactable

func interact(interactor: Node) -> void:
	GameState.request_bag_packing()
	super.interact(interactor)
	
func get_prompt() -> String:
	if GameState.bag_packed:
		return "[E] Repack Emergency Bag"
	return "[E] Pack Emergency Bag"
