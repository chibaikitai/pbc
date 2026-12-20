class_name DeskHide
extends Interactable
## The study desk as a place to take cover without crouching. Aiming at it shows
## "[E] Hide under the desk"; [E] moves the view under the desk (ViewFocus) with
## "[E] Come out from under the desk" in the middle of the screen. While the player is hiding
## (`player.is_hiding`) the quake counts it as taking cover (QuakeController). It works before
## and during the quake (PREP, QUAKE). When the quake ends the player is put back where they stood
## and the screen flow takes over the freeze. It never changes GameState.

const GameStateScript = preload("res://autoloads/game_state.gd")

## Head height under the desk (metres above the floor).
@export var hide_head_y: float = 0.4
@export var hide_point_path: NodePath = ^"HidePoint"
## The view turns this much from "straight out of the desk" (the chair is right there); the mouse
## can still look around a little.
@export var view_yaw_offset_deg: float = 35.0

var _focus: ViewFocus = null
var _enter_frame: int = -1


## True in the phases where hiding is offered (before and during the quake).
static func hide_allowed(phase: int) -> bool:
	return phase == GameStateScript.Phase.PREP or phase == GameStateScript.Phase.QUAKE


## Red like the "EARTHQUAKE!" banner while the ground shakes, so the way to take cover stands out.
const QUAKE_PROMPT_COLOR: Color = Color(1.0, 0.15, 0.15)


## True when the "[E] Hide under the desk" prompt is drawn red (during the quake only).
static func prompt_is_red(phase: int) -> bool:
	return phase == GameStateScript.Phase.QUAKE


func _ready() -> void:
	_focus = ViewFocus.new()
	_focus.name = "Focus"
	add_child(_focus)
	GameState.phase_changed.connect(_on_phase_changed)


func is_hiding() -> bool:
	return _focus != null and _focus.is_active()


func get_prompt_color() -> Variant:
	if prompt_is_red(int(GameState.current_phase)):
		return QUAKE_PROMPT_COLOR
	return null


func get_prompt() -> String:
	if is_hiding() or not hide_allowed(int(GameState.current_phase)):
		return ""
	return GameText.get_text("prompt.desk.hide")


func interact(interactor: Node) -> void:
	var player: CharacterBody3D = interactor as CharacterBody3D
	var point: Node3D = get_node_or_null(hide_point_path) as Node3D
	if player == null or point == null or is_hiding() or not hide_allowed(int(GameState.current_phase)):
		return
	# This [E] press must not also be the one that makes the player come out again.
	get_viewport().set_input_as_handled()
	_enter_frame = Engine.get_process_frames()
	# Looking out from under the desk, towards the chair side (the desk's +Z).
	var yaw: float = global_transform.basis.get_euler().y + PI + deg_to_rad(view_yaw_offset_deg)
	_focus.enter(player, point.global_position, yaw, hide_head_y)
	player.set("is_hiding", true)
	_focus.set_prompt(GameText.get_text("prompt.desk.come_out"))
	super.interact(interactor)


func _unhandled_input(event: InputEvent) -> void:
	if not is_hiding() or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	if Engine.get_process_frames() == _enter_frame:
		return
	get_viewport().set_input_as_handled()
	_come_out(true)


func _come_out(release: bool) -> void:
	var player: Variant = _focus.get("_player")
	_focus.leave(release)
	if is_instance_valid(player):
		(player as Node).set("is_hiding", false)


## The quake is over (or the run restarted): put the player back; ScreenFlow owns the freeze now.
func _on_phase_changed(new_phase: GameState.Phase) -> void:
	if is_hiding() and not hide_allowed(int(new_phase)):
		_come_out(false)
