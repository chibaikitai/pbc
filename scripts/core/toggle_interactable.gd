class_name ToggleInteractable
extends Interactable

@export_enum("gas", "breaker") var target_flag: String = "gas"
@export var off_prompt: String = "[E] Shut Off"
@export var on_prompt: String = "[E] Turn Back On"


func _is_shut_off() -> bool:
	if target_flag == "gas":
		return GameState.gas_shut_off
	if target_flag == "breaker":
		return GameState.breaker_shut_off
	return false


func get_prompt() -> String:
	return on_prompt if _is_shut_off() else off_prompt


func interact(interactor: Node) -> void:
	var new_state := not _is_shut_off()
	if target_flag == "gas":
		GameState.set_gas_shut_off(new_state)
	elif target_flag == "breaker":
		GameState.set_breaker_shut_off(new_state)

	super.interact(interactor)
