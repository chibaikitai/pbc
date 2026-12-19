class_name StairsGate
extends ExitDoor
## The black barred sliding door at the end of the corridor that leads into the emergency
## stairwell (#20). It slides sideways into the wall (towards +Z) instead of swinging.

@export var slide_direction: Vector3 = Vector3(0, 0, 1)

var _slide_tween: Tween = null


func get_prompt() -> String:
	return GameText.get_text("prompt.stairs.close" if is_open else "prompt.stairs.open")


func set_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open
	if _slide_tween != null and _slide_tween.is_valid():
		_slide_tween.kill()
	var target: Vector3 = _closed_transform.origin
	if open:
		target += slide_direction.normalized() * (door_width - 0.05)
	_slide_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_slide_tween.tween_property(self, "global_position", target, open_duration)
