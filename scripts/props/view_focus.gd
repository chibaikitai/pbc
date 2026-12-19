class_name ViewFocus
extends Node
## Puts the player's camera at a given spot (under the desk, in front of the gas valve cabinet)
## and gives it back. While it is active the player is frozen (`can_move = false`), the mouse stays
## captured and the player may look around a little. A centred prompt shows what [E] does there.
## It is a child of the prop that uses it; the prop decides when to enter and leave, and handles [E].
## It never reads GameState and never changes the phase.

const PROMPT_LAYER: int = 6
const PROMPT_FONT_SIZE: int = 30

@export var yaw_limit_deg: float = 40.0
@export var pitch_min_deg: float = -35.0
@export var pitch_max_deg: float = 30.0

var _player: CharacterBody3D = null
## True when the player keeps the crosshair and [E] while the view is held (`player.view_locked`),
## instead of being frozen.
var _aiming: bool = false
var _saved_position: Vector3 = Vector3.ZERO
var _saved_yaw: float = 0.0
var _saved_head_y: float = 0.0
var _saved_pitch: float = 0.0
var _base_yaw: float = 0.0
var _layer: CanvasLayer = null
var _label: Label = null


func _ready() -> void:
	_build_prompt()


func is_active() -> bool:
	return _player != null


## The player sees the world from `pos` (the point on the floor under the camera) looking along
## `yaw`, with the head `head_y` above the floor and tilted by `pitch` (radians). `aim`: the player
## is not frozen: they cannot walk but the crosshair and [E] work on what they look at.
func enter(player: CharacterBody3D, pos: Vector3, yaw: float, head_y: float, pitch: float = 0.0,
		aim: bool = false) -> void:
	if is_active() or not is_instance_valid(player):
		return
	_player = player
	_aiming = aim
	var head: Node3D = player.get_node("Head") as Node3D
	_saved_position = _position_of(player)
	_saved_yaw = player.rotation.y
	_saved_head_y = head.position.y
	_saved_pitch = head.rotation.x
	_base_yaw = yaw
	player.velocity = Vector3.ZERO
	if aim:
		player.set("view_locked", true)
	else:
		player.set("can_move", false)
	_place(player, pos)
	player.rotation.y = yaw
	head.position.y = head_y
	head.rotation.x = pitch


## Back to where the player stood. `release`: give the controls back (false when the screen flow
## owns the freeze, for example once the quake has ended).
func leave(release: bool) -> void:
	if not is_active():
		return
	var player: CharacterBody3D = _player
	_player = null
	set_prompt("")
	if not is_instance_valid(player):
		return
	var head: Node3D = player.get_node("Head") as Node3D
	_place(player, _saved_position)
	player.rotation.y = _saved_yaw
	head.position.y = _saved_head_y
	head.rotation.x = _saved_pitch
	player.set("view_locked", false)
	if release and not _aiming:
		player.set("can_move", true)


static func _position_of(player: Node3D) -> Vector3:
	return player.global_position if player.is_inside_tree() else player.position


static func _place(player: Node3D, pos: Vector3) -> void:
	if player.is_inside_tree():
		player.global_position = pos
	else:
		player.position = pos


## The text in the middle of the screen ("" hides it).
func set_prompt(text: String) -> void:
	if _label == null:
		return
	_label.text = text
	_label.visible = text != ""


func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	look((event as InputEventMouseMotion).relative)


## Turns the view a little (the limits keep it on the desk or the cabinet).
func look(relative: Vector2) -> void:
	if not is_active():
		return
	var sens: float = float(_player.get("mouse_sensitivity"))
	var head: Node3D = _player.get_node("Head") as Node3D
	var yaw: float = _player.rotation.y - relative.x * sens
	var limit: float = deg_to_rad(yaw_limit_deg)
	_player.rotation.y = _base_yaw + clampf(wrapf(yaw - _base_yaw, -PI, PI), -limit, limit)
	head.rotation.x = clampf(head.rotation.x - relative.y * sens,
			deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func _build_prompt() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FocusPromptLayer"
	_layer.layer = PROMPT_LAYER
	add_child(_layer)
	_label = Label.new()
	_label.name = "FocusPrompt"
	_label.visible = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", PROMPT_FONT_SIZE)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 8)
	_layer.add_child(_label)
