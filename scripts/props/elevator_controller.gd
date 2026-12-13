class_name ElevatorController
extends Node3D

@export var door: Node3D
@export var slide_offset: Vector3 = Vector3(0.86, 0, 0)
@export var slide_duration: float = 0.75

var is_open: bool = false
var _closed_pos: Vector3 = Vector3.ZERO
var _tween: Tween = null


func _ready() -> void:
	if is_instance_valid(door):
		_closed_pos = door.position
	_wire_child_buttons(self)


func _wire_child_buttons(node: Node) -> void:
	for child in node.get_children():
		if "elevator" in child and child.elevator == null:
			child.elevator = self
		_wire_child_buttons(child)


func toggle_doors() -> void:
	set_open(not is_open)


func set_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open

	if _tween and _tween.is_running():
		_tween.kill()

	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(door):
		var target_pos := _closed_pos + slide_offset if is_open else _closed_pos
		_tween.tween_property(door, "position", target_pos, slide_duration)
