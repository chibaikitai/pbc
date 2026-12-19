class_name ElevatorButton
extends Interactable
## Button on an inside or outside elevator panel (floor selection, door open/close, or call).

@export var elevator: Node3D
@export_enum("toggle", "open", "close", "floor", "call") var action: String = "toggle"
@export var target_floor: int = 6
@export var custom_prompt: String = ""


func get_prompt() -> String:
	if GameState.current_phase == GameState.Phase.QUAKE:
		return GameText.get_text("prompt.elevator.seismic_stop")
	if is_instance_valid(elevator) and elevator.get("is_trapped"):
		return GameText.get_text("prompt.elevator.stopped")
	if is_instance_valid(elevator) and elevator.get("is_moving"):
		var cur_f: int = elevator.get("display_floor")
		return GameText.format("prompt.elevator.moving", [cur_f])
	if custom_prompt != "":
		return custom_prompt
	match action:
		"open":
			return GameText.get_text("prompt.elevator.open_doors_button")
		"close":
			return GameText.get_text("prompt.elevator.close_doors_button")
		"floor":
			if is_instance_valid(elevator) and elevator.get("current_floor") == target_floor:
				return GameText.format("prompt.elevator.current_floor", [target_floor])
			var label: String = GameText.get_text("prompt.elevator.floor_lobby") if target_floor == 1 else GameText.format("prompt.elevator.floor_apartment", [target_floor])
			return GameText.format("prompt.elevator.go_to", [label])
		"call":
			if is_instance_valid(elevator) and elevator.get("current_floor") == target_floor:
				if elevator.get("is_open"):
					return GameText.get_text("prompt.elevator.close")
				return GameText.get_text("prompt.elevator.open")
			return GameText.format("prompt.elevator.call_to", [target_floor])
		_:
			if is_instance_valid(elevator) and elevator.get("is_open"):
				return GameText.get_text("prompt.elevator.close")
			return GameText.get_text("prompt.elevator.call")


func interact(interactor: Node) -> void:
	if GameState.current_phase == GameState.Phase.QUAKE:
		return
	if is_instance_valid(elevator):
		match action:
			"open":
				if elevator.has_method("set_open"):
					elevator.set_open(true)
			"close":
				if elevator.has_method("set_open"):
					elevator.set_open(false)
			"floor":
				if elevator.has_method("go_to_floor"):
					elevator.go_to_floor(target_floor, true)
			"call":
				if elevator.has_method("call_to_floor"):
					elevator.call_to_floor(target_floor)
			_:
				if elevator.has_method("toggle_doors"):
					elevator.toggle_doors()
	super.interact(interactor)
