class_name DoorCloseProxy
extends Interactable
## Invisible interaction area over the opening of a door that is currently open, so the player can aim at the
## opening (not the edge-on door) to close it. Inactive while the door is closed.

@export var door: CabinetDoor

var _shape_nodes: Array[CollisionShape3D] = []


func _ready() -> void:
	# Only the interaction ray may hit this area; it must never block the player (#68).
	collision_layer &= ~1
	for c in get_children():
		if c is CollisionShape3D:
			_shape_nodes.append(c as CollisionShape3D)
	if is_instance_valid(door):
		door.opened.connect(_on_door_opened)
		door.closed.connect(_on_door_closed)
	_set_active(false)


func get_prompt() -> String:
	return door.get_prompt() if is_instance_valid(door) else ""


func interact(interactor: Node) -> void:
	if is_instance_valid(door):
		door.interact(interactor)


func _on_door_opened() -> void:
	_set_active(true)


func _on_door_closed() -> void:
	_set_active(false)


func _set_active(active: bool) -> void:
	for s in _shape_nodes:
		s.set_deferred("disabled", not active)
