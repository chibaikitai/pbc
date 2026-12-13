class_name Interactable
extends StaticBody3D

signal interacted(interactor: Node)

@export var prompt_text: String = "[E] Interact"


func get_prompt() -> String:
	return prompt_text


func interact(interactor: Node) -> void:
	interacted.emit(interactor)
