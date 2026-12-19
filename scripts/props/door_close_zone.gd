class_name DoorCloseZone
extends Interactable
## An invisible aim target in the doorway of a sliding door. While the door is open its leaf is
## slid into the wall, so it cannot be aimed at from the other side; this lets the player close
## the door from either side by looking at the empty doorway. It only exists while the door is open.

@export var door: ExitDoor

@onready var _shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_update()


func _process(_delta: float) -> void:
	_update()


func _update() -> void:
	if _shape != null and door != null:
		_shape.disabled = not door.is_open


func get_prompt() -> String:
	if door == null or not door.is_open:
		return ""
	return door.get_prompt()


func interact(interactor: Node) -> void:
	if door != null and door.is_open:
		door.interact(interactor)
