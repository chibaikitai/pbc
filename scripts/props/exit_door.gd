class_name ExitDoor
extends Interactable


func get_prompt() -> String:
	match GameState.current_phase:
		GameState.Phase.PREP:
			return "[Door] Complete preparation first"
		GameState.Phase.QUAKE:
			return "[Door] Take cover! Do not exit during quake"
		_:
			return "[E] Evacuate Apartment"


func interact(interactor: Node) -> void:
	if GameState.current_phase in [GameState.Phase.MITIGATION, GameState.Phase.EVACUATION]:
		GameState.set_phase(GameState.Phase.EVACUATION)
		GameState.complete_evacuation()
	super.interact(interactor)
