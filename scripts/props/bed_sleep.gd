class_name BedProp
extends Interactable
## Bed the player can lie down on.
##
## The player cannot get into the bed by hand (aiming at it shows nothing). After the preparation
## ScreenFlow calls `sleep_automatically()`:
## the player is put in front of the bed, looking at it -> fade out -> camera moves to the pillow,
## looking at the ceiling -> the screen stays black for `black_hold_time` seconds ->
## `sleep_finished` (QuakeController starts the earthquake) -> fade in, still lying down and
## looking at the ceiling -> limited free look -> [E] Get Up -> fade out -> player stands beside
## the bed -> fade in.
## If the player is still in bed when the shaking stops, they are put beside the bed at once.
## Every door in the "room_door" group closes while the screen is black.
## Nothing here touches GameState fields; other systems can listen to the signals.

signal sleep_started
## The screen has been black for `black_hold_time` seconds: the player is asleep.
signal sleep_finished
signal woke_up

@export var wake_prompt_key: String = "prompt.bed.wake"
@export var fade_time: float = 0.6
## Seconds the screen stays black after lying down, before `sleep_finished`.
@export var black_hold_time: float = 3.0
@export var look_yaw_limit_deg: float = 70.0
@export var look_pitch_min_deg: float = -15.0
@export var look_pitch_max_deg: float = 85.0
@export var start_pitch_deg: float = 45.0
@export var sleep_point_path: NodePath = ^"SleepPoint"
@export var wake_point_paths: Array[NodePath] = [^"WakePointA", ^"WakePointB"]

const FADE_LAYER: int = 5  # between HUD (1/2) and the bag UI (10)

var _player: CharacterBody3D = null
var _sleeping: bool = false
var _busy: bool = false
var _tween: Tween = null
var _saved_head_y: float = 0.0
var _saved_head_pitch: float = 0.0
var _base_yaw: float = 0.0
var _fade_rect: ColorRect = null
var _hint_label: Label = null


func _ready() -> void:
	add_to_group(&"bed")
	_build_overlay()
	GameState.phase_changed.connect(_on_phase_changed)


## Seconds the player sees the bed from in front before the screen fades out.
@export var look_at_bed_time: float = 1.2

## True while the player is lying in the bed (including while getting up).
func is_in_bed() -> bool:
	return _sleeping


## Aiming at the bed shows nothing, in every phase: the player goes to bed by themselves
## (sleep_automatically), so the bed is never an [E] target (#159).
func get_prompt() -> String:
	return ""


## [E] on the bed does nothing (it never becomes the player's target, see get_prompt()).
func interact(_interactor: Node) -> void:
	pass


## The player goes to bed by themselves: they are put in front of the bed looking at it, then
## the screen fades to black and they fall asleep (sleep_finished follows).
func sleep_automatically(player: CharacterBody3D) -> void:
	if _sleeping or _busy or GameState.current_phase != GameState.Phase.PREP:
		return
	_player = player
	_busy = true
	player.set("can_move", false)
	player.set("is_crouching", false)
	var spot: Node3D = _find_free_wake_point()
	if spot != null:
		player.global_position = spot.global_position
		var to_bed: Vector3 = global_position - spot.global_position
		to_bed.y = 0.0
		if to_bed.length() > 0.01:
			player.global_transform.basis = Basis.looking_at(to_bed.normalized(), Vector3.UP)
		player.velocity = Vector3.ZERO
	var head := player.get_node("Head") as Node3D
	head.rotation.x = deg_to_rad(-25.0)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(look_at_bed_time)
	_tween.tween_callback(_start_sleep)


func _unhandled_input(event: InputEvent) -> void:
	if not _sleeping or _busy or _player == null:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_start_wake(false)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_around((event as InputEventMouseMotion).relative)


# ---------------------------------------------------------------- sleep / wake

func _start_sleep() -> void:
	_busy = true
	_player.set("can_move", false)
	# Lying down is not crouching: a crouch held before sleeping must not count as cover (#90).
	_player.set("is_crouching", false)
	var head := _player.get_node("Head") as Node3D
	_saved_head_y = head.position.y
	_saved_head_pitch = head.rotation.x
	_fade_to(1.0, fade_time, _enter_sleep_pose)


func _enter_sleep_pose() -> void:
	var sleep_point := get_node(sleep_point_path) as Node3D
	var head := _player.get_node("Head") as Node3D
	# Face the foot of the bed (the headboard is at local +x) while lying on the back.
	var toward_foot: Vector3 = (global_transform.basis * Vector3(-1.0, 0.0, 0.0)).normalized()
	_player.global_position = sleep_point.global_position
	_player.global_transform.basis = Basis.looking_at(toward_foot, Vector3.UP)
	_base_yaw = _player.rotation.y
	head.position.y = 0.0
	head.rotation = Vector3(deg_to_rad(start_pitch_deg), 0.0, 0.0)
	_sleeping = true
	# While the screen is black, every room door (hinged and sliding) swings shut.
	get_tree().call_group(&"room_door", &"set_open", false)
	sleep_started.emit()
	# Stay black for a few seconds; the screen fades back in only when the player wakes up.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(black_hold_time)
	_tween.tween_callback(_on_slept)


func _on_slept() -> void:
	_busy = false
	# A listener (the quake) starts here. The player wakes up lying down, looking at the ceiling.
	sleep_finished.emit()
	if not _sleeping:
		return
	_busy = true
	_hint_label.text = GameText.get_text(wake_prompt_key)
	# During the quake the red instruction already says how to get out of bed.
	_hint_label.visible = GameState.current_phase != GameState.Phase.QUAKE
	_fade_to(0.0, fade_time, _end_busy)


func _start_wake(instant: bool) -> void:
	_busy = true
	_hint_label.visible = false
	if instant:
		_leave_bed()
		_fade_to(0.0, 0.25, _end_busy)
	else:
		_fade_to(1.0, fade_time, _leave_bed_and_fade_in)


func _leave_bed_and_fade_in() -> void:
	_leave_bed()
	_fade_to(0.0, fade_time, _end_busy)


## Puts the player beside the bed with the back to it, looking away from it (getting up).
func place_player_beside_bed(player: CharacterBody3D) -> void:
	_player = player
	var spot: Node3D = _find_free_wake_point()
	if spot == null:
		return
	player.global_position = spot.global_position
	var away_from_bed: Vector3 = spot.global_position - global_position
	away_from_bed.y = 0.0
	if away_from_bed.length() > 0.01:
		player.global_transform.basis = Basis.looking_at(away_from_bed.normalized(), Vector3.UP)
	player.velocity = Vector3.ZERO


func _leave_bed() -> void:
	var head := _player.get_node("Head") as Node3D
	place_player_beside_bed(_player)
	head.position.y = _saved_head_y
	head.rotation = Vector3(_saved_head_pitch, 0.0, 0.0)
	_player.velocity = Vector3.ZERO
	# Give control back only while the quake is still going on or has not started. Once the
	# quake has ended, ScreenFlow owns the freeze (Screen 10 follows) and resumes the player
	# itself; a get-up fade that was already running must not unfreeze the player behind it (#90).
	if GameState.current_phase == GameState.Phase.PREP or GameState.current_phase == GameState.Phase.QUAKE:
		_player.set("can_move", true)
	_sleeping = false
	woke_up.emit()


func _end_busy() -> void:
	_busy = false


func _on_phase_changed(new_phase: GameState.Phase) -> void:
	# The quake itself does not move the player: they wake up lying down (see _on_slept).
	# When the shaking ends and they are still in bed, they are put beside the bed.
	if _sleeping and new_phase != GameState.Phase.PREP and new_phase != GameState.Phase.QUAKE and not _busy:
		_start_wake(true)


# ---------------------------------------------------------------- helpers

func _look_around(relative: Vector2) -> void:
	var sens: float = _player.get("mouse_sensitivity")
	var head := _player.get_node("Head") as Node3D
	var yaw: float = _player.rotation.y - relative.x * sens
	var limit: float = deg_to_rad(look_yaw_limit_deg)
	_player.rotation.y = _base_yaw + clampf(wrapf(yaw - _base_yaw, -PI, PI), -limit, limit)
	head.rotation.x = clampf(
		head.rotation.x - relative.y * sens,
		deg_to_rad(look_pitch_min_deg),
		deg_to_rad(look_pitch_max_deg))


func _find_free_wake_point() -> Node3D:
	var first: Node3D = null
	for path in wake_point_paths:
		var point := get_node_or_null(path) as Node3D
		if point == null:
			continue
		if first == null:
			first = point
		if _is_spot_free(point.global_position):
			return point
	return first


func _is_spot_free(pos: Vector3) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.6
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = capsule
	params.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0.0, 0.95, 0.0))
	params.collision_mask = 1
	params.exclude = [_player.get_rid(), get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func _fade_to(alpha: float, time: float, done: Callable) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_fade_rect, "color:a", alpha, time)
	_tween.tween_callback(done)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = FADE_LAYER
	add_child(layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade_rect)
	_hint_label = Label.new()
	_hint_label.visible = false
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint_label.offset_bottom = -48.0
	_hint_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	layer.add_child(_hint_label)
