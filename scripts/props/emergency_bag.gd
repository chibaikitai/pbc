class_name EmergencyBagProp
extends Interactable

func interact(interactor: Node) -> void:
	GameState.request_bag_packing()
	super.interact(interactor)
	
func get_prompt() -> String:
	if GameState.bag_packed:
		return GameText.get_text("prompt.bag.repack")
	return GameText.get_text("prompt.bag.pack")
