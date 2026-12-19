class_name StairsGate
extends ExitDoor
## The door at the end of the corridor that leads into the emergency stairwell (#20).
## It opens and closes like any room door; only the prompt text differs.


func get_prompt() -> String:
	return GameText.get_text("prompt.stairs.close" if is_open else "prompt.stairs.open")
