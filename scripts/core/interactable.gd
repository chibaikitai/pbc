class_name Interactable
extends StaticBody3D
## Base class for 3D props targeted by the player's interaction raycast (Collision Layer 2).
## Subclasses override `get_prompt()` and `interact(interactor)`.

signal interacted(interactor: Node)

@export var prompt_key: String = "prompt.interact.default"
## Optional literal override set in a `.tscn`; when empty, `prompt_key` is looked up in `GameText`.
@export var prompt_text: String = "__UNSET__"


## The colour of the prompt text; null (the default) keeps the player's normal prompt colour.
## A prop that must stand out (the desk during the quake) returns a Color.
func get_prompt_color() -> Variant:
	return null


func get_prompt() -> String:
	if prompt_text != "__UNSET__":
		return prompt_text
	return GameText.get_text(prompt_key)


func interact(interactor: Node) -> void:
	interacted.emit(interactor)
