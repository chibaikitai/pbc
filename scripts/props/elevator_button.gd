class_name ElevatorButton
extends Interactable

@export var elevator: Node3D
@export_enum("toggle", "open", "close") var action: String = "toggle"
@export var custom_prompt: String = ""


func get_prompt() -> String:
	if custom_prompt != "":
		return custom_prompt
	match action:
		"open":
			return "[E] Open Elevator (< >)"
		"close":
			return "[E] Close Elevator (> <)"
		_:
			if is_instance_valid(elevator) and elevator.get("is_open"):
				return "[E] Close Elevator"
			return "[E] Call Elevator"


func interact(interactor: Node) -> void:
	if is_instance_valid(elevator):
		match action:
			"open":
				if elevator.has_method("set_open"):
					elevator.set_open(true)
			"close":
				if elevator.has_method("set_open"):
					elevator.set_open(false)
			_:
				if elevator.has_method("toggle_doors"):
					elevator.toggle_doors()
	super.interact(interactor)
