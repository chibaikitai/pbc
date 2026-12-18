class_name SlidingGlassDoor
extends Interactable

@export var slide_distance: float = 0.9
@export var slide_duration: float = 0.5

var is_open: bool = false
var _closed_x: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	_closed_x = position.x


func get_prompt() -> String:
	return GameText.get_text("prompt.sliding_door.close" if is_open else "prompt.sliding_door.open")


func interact(interactor: Node) -> void:
	is_open = not is_open
	if _tween and _tween.is_running():
		_tween.kill()
	var target_x := _closed_x + slide_distance if is_open else _closed_x
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position:x", target_x, slide_duration)
	super.interact(interactor)
