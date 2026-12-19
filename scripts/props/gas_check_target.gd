class_name GasCheckTarget
extends Interactable
## The front of the stove cabinet, as the gas valve check target. After the quake, while the gas
## is still on, a standing player who looks at the cabinet and presses [E] gets an animation: the
## view crouches in front of the cabinet (the door swings open first), looks in at the valve and
## then the valve asks for its mini-game as usual (shut_off_requested -> test_room.gd freezes the
## player and opens the dials). When the puzzle closes test_room.gd calls stand_up() and the
## player rises again and gets control back.
## Collision layer 2 only (it never blocks walking). While it is not active (before the quake
## ends, gas already off, mid-animation) its shape is disabled, so the cabinet door works as
## normal: open and close with [E].

const PlayerScript = preload("res://scenes/player/player.gd")
const GROUP: StringName = &"gas_check_target"
## Distance from the door front to the player's centre while checking the valve.
const STAND_OFF: float = 0.6
const CROUCH_TIME: float = 0.6
const LOOK_HOLD: float = 0.3
const STAND_TIME: float = 0.5

@export var valve: ToggleInteractable
@export var door: CabinetDoor
@export var shape_node: CollisionShape3D

var _busy: bool = false
var _player: PlayerScript = null
var _stand_pos: Vector3 = Vector3.ZERO
var _stand_yaw: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	GameState.state_changed.connect(_refresh_active)
	GameState.phase_changed.connect(_on_phase_changed)
	_refresh_active()


func _on_phase_changed(_new_phase: GameState.Phase) -> void:
	_refresh_active()


## Rule for the target to be hit by the interaction ray at all.
static func is_active(can_shut_off: bool, gas_off: bool, busy: bool) -> bool:
	return can_shut_off and not gas_off and not busy


func _refresh_active() -> void:
	var on: bool = is_active(valve != null and valve.can_shut_off_now(), GameState.gas_shut_off, _busy)
	if shape_node != null:
		shape_node.set_deferred("disabled", not on)


func is_checking() -> bool:
	return _busy


func get_prompt() -> String:
	return GameText.get_text("prompt.gas.check")


func interact(interactor: Node) -> void:
	if _busy or valve == null or not valve.can_shut_off_now():
		return
	var p: PlayerScript = interactor as PlayerScript
	if p == null:
		return
	_player = p
	_busy = true
	_refresh_active()
	_crouch_in()


func _crouch_in() -> void:
	# Stand in front of the cabinet door centre, facing it.
	var normal: Vector3 = global_transform.basis.z.normalized()
	var feet_y: float = _player.global_position.y
	_stand_pos = Vector3(global_position.x, feet_y, global_position.z) + normal * STAND_OFF
	_stand_yaw = atan2(normal.x, normal.z)
	if door != null and not door.is_open:
		door.interact(_player)
	_player.hold_stance(PlayerScript.Stance.CROUCH)
	var head_pos: Vector3 = Vector3(_stand_pos.x, feet_y + PlayerScript.CROUCH_HEAD_Y, _stand_pos.z)
	var to_valve: Vector3 = valve.global_position - head_pos
	var pitch: float = atan2(to_valve.y, Vector2(to_valve.x, to_valve.z).length())
	var tween: Tween = _player.play_move(_stand_pos, _stand_yaw, PlayerScript.CROUCH_HEAD_Y, pitch, CROUCH_TIME)
	await tween.finished
	await get_tree().create_timer(LOOK_HOLD).timeout
	# test_room.gd opens the puzzle only for a player that can move, then freezes it.
	_player.can_move = true
	valve.interact(_player)
	if _player.can_move:
		# No puzzle opened (e.g. another screen is up): stand up again.
		stand_up()


## Called by test_room.gd when the puzzle closes (success or cancel): the player rises, then
## gets control back. test_room.gd does not unfreeze the player itself in that case.
func stand_up() -> void:
	if not _busy or _player == null:
		return
	_player.can_move = false
	await get_tree().process_frame
	var tween: Tween = _player.play_move(_stand_pos, _stand_yaw, PlayerScript.STAND_HEAD_Y, 0.0, STAND_TIME)
	await tween.finished
	_player.stance = PlayerScript.Stance.STAND
	_player.release_stance()
	_player.can_move = true
	_busy = false
	_player = null
	_refresh_active()
