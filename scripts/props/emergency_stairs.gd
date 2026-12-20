class_name EmergencyStairs
extends Node3D
## Screen 19 (#20): the emergency stairs, the safe way down after the earthquake.
##
## Before the simulation (PREP) going down is plain: no posture, nothing recorded, the run goes on.
## Behind the stairwell door at the end of the corridor the player stands on the landing (the
## StairsTop trigger). After the quake the instruction asks them to stay low: pressing [E]
## (interact) starts the descent, and so does crouching with [C] for a moment (nothing in the game
## requires the crouch key). The camera dips low while going down. The descent is a short scene
## (fade, floor numbers 5F..1F) that ends on the ground floor right next to the elevator, with
## control back. The route is recorded as Route.STAIRS (phase EVACUATION) so the scoring and the
## final review can see it. The run does not end here: reaching the evacuation shelter does
## (ShelterGoal). The elevator is never involved.

## ScreenFlow resets the stairs through this group after a time slip.
const GROUP: StringName = &"emergency_stairs"

signal descent_started
## The player stands on the ground floor next to the elevator, with control back.
signal descent_finished

## Seconds the player must stay crouched on the landing before going down (the [C] way; [E] starts
## the descent at once).
@export var crouch_hold_seconds: float = 0.8
## Floors passed on the way down (the apartment is on the 6th floor).
@export var floors: Array[int] = [5, 4, 3, 2, 1]
## Each floor number stays on screen this long (the "Going down" line stays above it).
@export var floor_seconds: float = 0.5
## Where the player stands, and which way they look, after reaching the ground floor.
@export var ground_position: Vector3 = Vector3(4.0, -14.85, -4.7)
@export var ground_yaw_deg: float = 0.0
## Pause on the ground floor (after the fade in) before control comes back. The arrival line is
## not waited for: it stays on screen for `ARRIVED_READ_SECONDS` while the player already moves.
@export var arrive_pause_seconds: float = 1.0

## About 0.06 s per character plus 1.5 s for the 49 character arrival line.
const ARRIVED_READ_SECONDS: float = 4.5
## Head height of the crouched player (player.gd CROUCH_HEAD_Y): the camera dips to it while going down.
const LOW_HEAD_Y: float = 0.65

var is_descending: bool = false
var is_finished: bool = false

var _player: CharacterBody3D = null
var _crouch_time: float = 0.0
var _hint: Label = null
var _fade: ColorRect = null
var _hint_token: int = 0

@onready var _top: Area3D = $StairsTop


func _ready() -> void:
	add_to_group(GROUP)
	_build_overlay()
	_top.body_entered.connect(_on_top_body_entered)
	_top.body_exited.connect(_on_top_body_exited)
	set_process(false)


func _process(delta: float) -> void:
	if _player == null or is_descending or is_finished:
		return
	var blocked: String = _blocked_text()
	if blocked != "":
		_show_hint(blocked)
		_crouch_time = 0.0
		return
	# Before the simulation starts (PREP) the stairs are just stairs: no posture needed.
	if GameState.current_phase == GameState.Phase.PREP:
		_descend()
		return
	if Input.is_action_just_pressed(&"interact"):
		_descend()
		return
	if bool(_player.get("is_crouching")):
		_crouch_time += delta
		_show_hint(GameText.get_text("prompt.stairs.keep_low"))
		if _crouch_time >= crouch_hold_seconds:
			_descend()
	else:
		_crouch_time = 0.0
		_show_hint(GameText.format("prompt.stairs.hint_crouch", [InputLabels.for_action(&"interact")]))


## Why the stairs cannot be used right now ("" when they can).
func _blocked_text() -> String:
	if GameState.current_phase == GameState.Phase.QUAKE:
		return GameText.get_text("prompt.door.no_exit_quake")
	return ""


## After a time slip the player is back upstairs and the way down is open again: a finished
## descent (`is_finished`) would otherwise keep the stairs shut for the rest of the run.
func reset_after_time_slip() -> void:
	is_finished = false
	is_descending = false
	_player = null
	_crouch_time = 0.0
	set_process(false)
	if _hint != null:
		_hint.visible = false
	if _fade != null:
		_fade.color.a = 0.0


func _on_top_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D and not is_finished:
		_player = body as CharacterBody3D
		_crouch_time = 0.0
		set_process(true)


func _on_top_body_exited(body: Node3D) -> void:
	if body == _player and not is_descending:
		_player = null
		_crouch_time = 0.0
		set_process(false)
		_hint.visible = false


func _descend() -> void:
	if is_descending or is_finished or _player == null:
		return
	is_descending = true
	descent_started.emit()
	# Only a real evacuation (after the quake) is recorded and ends the run.
	var evacuating: bool = GameState.current_phase != GameState.Phase.PREP
	if evacuating:
		GameState.choose_evacuation_route(ResponseRecord.Route.STAIRS)
		# Only a completed Mission 2 moves on to EVACUATION; with the gas or the breaker still on the
		# phase stays MITIGATION (the home-fire time slip follows when the player steps out).
		if MissionRules.should_start_evacuation(GameState.current_phase, GameState.bag_packed,
				GameState.gas_shut_off, GameState.breaker_shut_off):
			GameState.set_phase(GameState.Phase.EVACUATION)
	var player: CharacterBody3D = _player
	player.set("can_move", false)
	var going_down: String = GameText.get_text("prompt.stairs.descending")
	_show_hint(going_down)
	# Stay low: the camera dips while the screen fades out and rises again on the ground floor.
	var head: Node3D = player.get_node_or_null(^"Head") as Node3D
	var stand_head_y: float = head.position.y if head != null else 0.0
	_dip_head(head, LOW_HEAD_Y, 0.6)
	await _fade_to(1.0, 0.6)
	for floor_num: int in floors:
		_show_hint(going_down + "\n" + GameText.format("prompt.stairs.floor", [floor_num]))
		await get_tree().create_timer(floor_seconds).timeout
	player.global_position = ground_position
	player.velocity = Vector3.ZERO
	player.rotation.y = deg_to_rad(ground_yaw_deg)
	# Before the simulation (PREP) nothing is shown; after the quake the arrival is said.
	if evacuating:
		_show_hint(GameText.get_text("prompt.stairs.arrived"))
	else:
		_hint.visible = false
	_dip_head(head, stand_head_y, 0.8)
	await _fade_to(0.0, 0.8)
	await get_tree().create_timer(arrive_pause_seconds if evacuating else 0.0).timeout
	if evacuating:
		_hide_hint_later(_hint_token, ARRIVED_READ_SECONDS - 0.8 - arrive_pause_seconds)
	else:
		_hint.visible = false
	descent_finished.emit()
	# The player stands on the ground floor next to the elevator with control back. The run
	# is not cleared here: reaching the evacuation shelter ends it (ShelterGoal).
	player.set("can_move", true)
	is_descending = false
	_player = null
	set_process(false)
	is_finished = evacuating


## Moves the player's head (camera height) to `y`; player.gd does not touch it while control is off.
func _dip_head(head: Node3D, y: float, seconds: float) -> void:
	if head == null:
		return
	var tween: Tween = create_tween()
	tween.tween_property(head, "position:y", y, seconds)


func _fade_to(alpha: float, seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", alpha, seconds)
	await tween.finished


## Hides the hint after `seconds`, unless another text was shown meanwhile.
func _hide_hint_later(token: int, seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.0)).timeout
	if token == _hint_token and _hint != null:
		_hint.visible = false


func _show_hint(text: String) -> void:
	_hint_token += 1
	_hint.text = text
	_hint.visible = true


func _build_overlay() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_hint = Label.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.anchor_left = 0.1
	_hint.anchor_right = 0.9
	_hint.offset_left = 0.0
	_hint.offset_right = 0.0
	_hint.offset_top = -190.0
	_hint.offset_bottom = -110.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 30)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.95, 0.75))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hint.add_theme_constant_override("outline_size", 8)
	layer.add_child(_hint)
