class_name DeskCoverTarget
extends Interactable
## The study desk as an [E] target during the earthquake: "Take cover under the desk". The desk
## (StudyDeskProp) plays the animation. The box only has a collision layer (2) while the quake
## shakes, so it never hides items on the desk in PREP and never blocks movement (mask 1 only).

@export var desk: StudyDeskProp


## Red, like the "EARTHQUAKE!" banner, so the way to take cover stands out while the ground shakes.
const PROMPT_COLOR: Color = Color(1.0, 0.15, 0.15)


func get_prompt_color() -> Variant:
	return PROMPT_COLOR


func get_prompt() -> String:
	if desk == null or not desk.can_take_cover():
		return ""
	return GameText.format("prompt.desk.take_cover", [InputLabels.for_action(&"interact")])


func interact(interactor: Node) -> void:
	if desk != null and desk.can_take_cover():
		desk.take_cover(interactor)
	super.interact(interactor)
