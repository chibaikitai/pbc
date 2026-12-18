class_name JacketSleeves
extends Node3D
## First-person sleeves of the jacket the player has put on. JacketPickup adds this
## scene as a child of the current Camera3D. The sleeves come in from the bottom
## corners of the screen; their material skips the depth test so they never clip
## into walls. A short notice fades out at the bottom of the screen.

const NOTICE_SECONDS: float = 2.5
const FADE_SECONDS: float = 0.6
## Cuff (front end) and elbow (back end) of the right sleeve, in camera space.
## The left sleeve mirrors it.
const CUFF: Vector3 = Vector3(0.21, -0.3, -0.58)
const ELBOW: Vector3 = Vector3(0.31, -0.45, -0.02)

@onready var right_sleeve: Node3D = $RightSleeve
@onready var left_sleeve: Node3D = $LeftSleeve
@onready var notice_label: Label = %NoticeLabel

var _tween: Tween


func _ready() -> void:
	_aim(right_sleeve, CUFF, ELBOW)
	_aim(left_sleeve, Vector3(-CUFF.x, CUFF.y, CUFF.z), Vector3(-ELBOW.x, ELBOW.y, ELBOW.z))
	notice_label.text = GameText.get_text("notice.jacket.worn")
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(NOTICE_SECONDS)
	_tween.tween_property(notice_label, "modulate:a", 0.0, FADE_SECONDS)


## Places a sleeve so its local +Y runs from the cuff back towards the elbow.
func _aim(sleeve: Node3D, cuff: Vector3, elbow: Vector3) -> void:
	var y_axis: Vector3 = (elbow - cuff).normalized()
	var x_axis: Vector3 = y_axis.cross(Vector3.FORWARD).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	sleeve.transform = Transform3D(Basis(x_axis, y_axis, z_axis), cuff)
