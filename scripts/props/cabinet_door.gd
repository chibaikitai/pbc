class_name CabinetDoor
extends Interactable
## Hinged cabinet door. Put this body as a child of the node that holds the door model
## (its origin must be the hinge); interacting swings that parent node open and closed.

signal opened
signal closed

@export var open_prompt_key: String = "prompt.cabinet.open"
@export var close_prompt_key: String = "prompt.cabinet.close"
@export var open_prompt: String = ""
@export var close_prompt: String = ""
@export var open_angle_deg: float = -105.0
@export var swing_time: float = 0.45
## An open door normally does not block the player: the kitchen walkway is narrow, and a solid
## open fridge or cabinet door would close it (#68). The door body then only answers the
## interaction ray (collision layer 2), so the player can walk past, or through, an open door.
@export var blocks_player: bool = false

var is_open: bool = false
var _pivot: Node3D = null
var _tween: Tween = null


func _ready() -> void:
	_pivot = get_parent() as Node3D
	if not blocks_player:
		collision_layer &= ~1


func get_prompt() -> String:
	if is_open:
		return close_prompt if not close_prompt.is_empty() else GameText.get_text(close_prompt_key)
	return open_prompt if not open_prompt.is_empty() else GameText.get_text(open_prompt_key)


func interact(interactor: Node) -> void:
	if _pivot == null:
		return
	is_open = not is_open
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var target: float = deg_to_rad(open_angle_deg) if is_open else 0.0
	_tween.tween_property(_pivot, "rotation:y", target, swing_time)
	if is_open:
		opened.emit()
	else:
		closed.emit()
	super.interact(interactor)
