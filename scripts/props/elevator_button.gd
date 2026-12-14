class_name ElevatorButton
extends Interactable

@export var elevator: Node3D
@export_enum("toggle", "open", "close", "floor", "call") var action: String = "toggle"
@export var target_floor: int = 6
@export var custom_prompt: String = ""


func get_prompt() -> String:
	if GameState.current_phase == GameState.Phase.QUAKE:
		return "[Elevator] Seismic Stop Active"
	if is_instance_valid(elevator) and elevator.get("is_moving"):
		var cur_f: int = elevator.get("display_floor")
		return "[Elevator] Moving... (%dF)" % cur_f
	if custom_prompt != "":
		return custom_prompt
	match action:
		"open":
			return "[E] Open Elevator (< >)"
		"close":
			return "[E] Close Elevator (> <)"
		"floor":
			if is_instance_valid(elevator) and elevator.get("current_floor") == target_floor:
				return "[%dF] Current Floor" % target_floor
			var label := "1F (Autolock Lobby)" if target_floor == 1 else "%dF (Apartment)" % target_floor
			return "[E] Go to %s" % label
		"call":
			if is_instance_valid(elevator) and elevator.get("current_floor") == target_floor:
				if elevator.get("is_open"):
					return "[E] Close Elevator"
				return "[E] Open Elevator"
			return "[E] Call Elevator to %dF" % target_floor
		_:
			if is_instance_valid(elevator) and elevator.get("is_open"):
				return "[E] Close Elevator"
			return "[E] Call Elevator"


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
					elevator.go_to_floor(target_floor)
			"call":
				if elevator.has_method("call_to_floor"):
					elevator.call_to_floor(target_floor)
			_:
				if elevator.has_method("toggle_doors"):
					elevator.toggle_doors()
	super.interact(interactor)
