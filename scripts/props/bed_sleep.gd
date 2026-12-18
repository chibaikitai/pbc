class_name BedProp
extends Interactable
## Bed the player can lie down on.
##
## Flow: [E] Sleep -> fade out -> camera moves to the pillow, looking at the ceiling -> fade in
## -> limited free look -> [E] Get Up -> fade out -> player stands beside the bed -> fade in.
## Sleeping is only offered in the PREP phase, and an incoming earthquake wakes the player up.
## Nothing here touches GameState fields; other systems can listen to `sleep_started` / `woke_up`.

signal sleep_started
signal woke_up

@export var sleep_prompt: String = "[E] Sleep"
@export var wake_prompt: String = "[E] Get Up"
@export var fade_time: float = 0.6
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
	_build_overlay()
	GameState.phase_changed.connect(_on_phase_changed)


func get_prompt() -> String:
	if _sleeping or _busy:
		return ""
	if GameState.current_phase != GameState.Phase.PREP:
		return ""
	return sleep_prompt


func interact(interactor: Node) -> void:
	if _sleeping or _busy or GameState.current_phase != GameState.Phase.PREP:
		return
	var player := interactor as CharacterBody3D
	if player == null:
		return
	_player = player
	_start_sleep()
	super.interact(interactor)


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
	_hint_label.text = wake_prompt
	_hint_label.visible = true
	sleep_started.emit()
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


func _leave_bed() -> void:
	var head := _player.get_node("Head") as Node3D
	var spot: Node3D = _find_free_wake_point()
	_player.global_position = spot.global_position
	var to_bed: Vector3 = global_position - spot.global_position
	to_bed.y = 0.0
	if to_bed.length() > 0.01:
		_player.global_transform.basis = Basis.looking_at(to_bed.normalized(), Vector3.UP)
	head.position.y = _saved_head_y
	head.rotation = Vector3(_saved_head_pitch, 0.0, 0.0)
	_player.velocity = Vector3.ZERO
	_player.set("can_move", true)
	_sleeping = false
	woke_up.emit()


func _end_busy() -> void:
	_busy = false


func _on_phase_changed(new_phase: GameState.Phase) -> void:
	if _sleeping and new_phase != GameState.Phase.PREP and not _busy:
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
