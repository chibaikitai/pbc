class_name StudyDeskProp
extends StaticBody3D
## Study desk with open space underneath. The chair is its own body that rolls away from
## the desk when the earthquake starts, so the player can crouch under the desk.

const ROLL_TIME: float = 1.0
## Chair roll offset in desk-local space (+Z is out from the desk front).
const ROLL_OFFSET: Vector3 = Vector3(0.1, 0.0, 0.95)
const ROLL_YAW: float = 0.9

## Take-cover animation (desk-local positions; +Z is out from the desk front, the player ends
## facing +Z, into the room). Step 1: crouch down in front of the desk, turning to face it.
## Step 2: crawl in under the top.
const CROUCH_TIME: float = 0.45
const CRAWL_IN_TIME: float = 0.6
const FRONT_Z_MAX: float = 1.2
const COVER_POS: Vector3 = Vector3(-0.1, 0.0, 0.36)
const CROUCH_HEAD_Y: float = 0.6
const COVER_PITCH: float = -0.18
## Coming out: crawl to the front, then stand up.
const CRAWL_OUT_POS: Vector3 = Vector3(0.0, 0.0, 1.15)
const CRAWL_OUT_TIME: float = 0.6
const STAND_UP_TIME: float = 0.45

@export var chair_body: AnimatableBody3D
@export var cover_target: StaticBody3D

var _rolled: bool = false
var _tween: Tween
var _cover_player: Node3D = null
var _in_cover: bool = false
var _animating: bool = false
var _frozen_by_other: bool = false


func _ready() -> void:
	add_to_group(&"quake_furniture")
	var chair: Node3D = get_node_or_null("Model/StudyDesk/Chair") as Node3D
	if chair != null and chair_body != null:
		chair.reparent(chair_body, true)
	_set_target_active(GameState.current_phase == GameState.Phase.QUAKE)
	GameState.phase_changed.connect(_on_phase_changed)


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


## The [E] target is only solid for the player's ray while the quake shakes.
func _set_target_active(active: bool) -> void:
	if cover_target != null:
		cover_target.collision_layer = 2 if active else 0


## True while "Take cover" is offered: during the quake, not already under the desk.
func can_take_cover() -> bool:
	return GameState.current_phase == GameState.Phase.QUAKE and not _in_cover and not _animating


## Crouch and crawl under the desk (called by DeskCoverTarget). Stays there until the quake ends.
func take_cover(player: Node3D) -> void:
	if not can_take_cover() or not player.has_method(&"play_move"):
		return
	_animating = true
	_cover_player = player
	player.call(&"hold_stance", player.Stance.DUCK)
	var local: Vector3 = to_local(player.global_position)
	var front: Vector3 = Vector3(clampf(local.x, -0.3, 0.3), 0.0, minf(local.z, FRONT_Z_MAX))
	var yaw_to_desk: float = atan2(global_basis.z.x, global_basis.z.z)
	var step1: Tween = player.call(&"play_move", to_global(front), yaw_to_desk, CROUCH_HEAD_Y, -0.3, CROUCH_TIME)
	await step1.finished
	if not is_instance_valid(player):
		return
	var yaw_out: float = atan2(-global_basis.z.x, -global_basis.z.z)
	var step2: Tween = player.call(&"play_move", to_global(COVER_POS), yaw_out, player.DUCK_HEAD_Y, COVER_PITCH, CRAWL_IN_TIME)
	await step2.finished
	_animating = false
	_in_cover = true


func _on_phase_changed(new_phase: GameState.Phase) -> void:
	_set_target_active(new_phase == GameState.Phase.QUAKE)
	if new_phase != GameState.Phase.QUAKE and _cover_player != null:
		_leave_cover()


## The shaking stopped: crawl out, stand up. ScreenFlow freezes the player for the result message
## (its handler runs first), so can_move only comes back here when nothing else froze the player.
func _leave_cover() -> void:
	var player: Node3D = _cover_player
	_cover_player = null
	_in_cover = false
	_animating = false
	if not is_instance_valid(player):
		return
	_frozen_by_other = not player.can_move
	var yaw_out: float = atan2(-global_basis.z.x, -global_basis.z.z)
	var out: Tween = player.call(&"play_move", to_global(CRAWL_OUT_POS), yaw_out, player.DUCK_HEAD_Y, 0.0, CRAWL_OUT_TIME)
	await out.finished
	if not is_instance_valid(player):
		return
	player.call(&"release_stance")
	var up: Tween = player.call(&"play_move", to_global(CRAWL_OUT_POS), yaw_out, player.STAND_HEAD_Y, 0.0, STAND_UP_TIME)
	await up.finished
	if is_instance_valid(player) and not _frozen_by_other:
		player.can_move = true
