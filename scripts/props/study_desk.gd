class_name StudyDeskProp
extends StaticBody3D
## Study desk with open space underneath. The chair is its own body that rolls away from
## the desk when the earthquake starts, so the player can crouch under the desk.

const ROLL_TIME: float = 1.0
## Chair roll offset in desk-local space (+Z is out from the desk front).
const ROLL_OFFSET: Vector3 = Vector3(0.1, 0.0, 0.95)
const ROLL_YAW: float = 0.9

@export var chair_body: AnimatableBody3D

var _rolled: bool = false
var _tween: Tween


func _ready() -> void:
	add_to_group(&"quake_furniture")
	var chair: Node3D = get_node_or_null("Model/StudyDesk/Chair") as Node3D
	if chair != null and chair_body != null:
		chair.reparent(chair_body, true)


func on_quake_started() -> void:
	if _rolled or chair_body == null:
		return
	_rolled = true
	if _tween != null:
		_tween.kill()
	var end_pos: Vector3 = chair_body.position + ROLL_OFFSET
	var end_yaw: float = chair_body.rotation.y + ROLL_YAW
	_tween = create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(chair_body, "position", end_pos, ROLL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(chair_body, "rotation:y", end_yaw, ROLL_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Slight wobble that settles back to level.
	var wobble: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	wobble.tween_property(chair_body, "rotation:z", 0.06, ROLL_TIME * 0.3)
	wobble.tween_property(chair_body, "rotation:z", -0.04, ROLL_TIME * 0.3)
	wobble.tween_property(chair_body, "rotation:z", 0.0, ROLL_TIME * 0.4)
