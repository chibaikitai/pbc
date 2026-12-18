class_name SlidingDrawer
extends Interactable
## Drawer that slides out. Put this body as a child of the node holding the drawer model
## (origin on the drawer's front plane); interacting slides that parent toward +Z (out of the unit).

signal opened
signal closed

@export var open_prompt: String = "[E] Open Drawer"
@export var close_prompt: String = "[E] Close Drawer"
@export var slide_distance: float = 0.34
@export var slide_time: float = 0.35
## An open drawer normally does not block the player (see CabinetDoor.blocks_player, #68).
@export var blocks_player: bool = false

var is_open: bool = false
var _pivot: Node3D = null
var _closed_z: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	_pivot = get_parent() as Node3D
	if not blocks_player:
		collision_layer &= ~1
	if _pivot != null:
		_closed_z = _pivot.position.z


func get_prompt() -> String:
	return close_prompt if is_open else open_prompt


func interact(interactor: Node) -> void:
	if _pivot == null:
		return
	is_open = not is_open
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_pivot, "position:z", _closed_z + (slide_distance if is_open else 0.0), slide_time)
	if is_open:
		opened.emit()
	else:
		closed.emit()
	super.interact(interactor)
