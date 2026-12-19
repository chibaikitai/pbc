class_name EmergencyStairs
extends Node3D
## Screen 19 (#20): the emergency stairs, the safe way down after the earthquake.
##
## Before the simulation (PREP) going down is plain: no posture, nothing recorded, the run goes on.
## Behind the stairwell door at the end of the corridor the player stands on the landing (the
## StairsTop trigger). After the quake the instruction asks them to stay low: crouching for a
## moment starts the descent, standing up keeps the hint on screen. The descent is a short scene
## (fade, floor numbers 5F..1F, the line below them held long enough to read) that ends on the ground floor right next to the elevator, with
## control back. The route is recorded as Route.STAIRS (phase EVACUATION) so the scoring and the
## final review can see it. The run does not end here: reaching the evacuation shelter does
## (ShelterGoal). The elevator is never involved.

## ScreenFlow resets the stairs through this group after a time slip.
const GROUP: StringName = &"emergency_stairs"

signal descent_started
## The player stands on the ground floor next to the elevator, with control back.
signal descent_finished

## Seconds the player must stay crouched on the landing before going down.
@export var crouch_hold_seconds: float = 0.8
## Floors passed on the way down (the apartment is on the 6th floor).
@export var floors: Array[int] = [5, 4, 3, 2, 1]
@export var floor_seconds: float = 0.5
## Fade to black at the top of the stairs, and back from black on the ground floor (#157).
@export var fade_out_seconds: float = 0.5
@export var fade_in_seconds: float = 0.5
## Where the player stands, and which way they look, after reaching the ground floor.
@export var ground_position: Vector3 = Vector3(4.0, -14.85, -4.7)
@export var ground_yaw_deg: float = 0.0

## Reading speed for the lines shown on the way down (#158): seconds per character, and the
## shortest time any line stays on screen.
const READ_SECONDS_PER_CHAR: float = 0.06
const READ_MIN_SECONDS: float = 2.5

var is_descending: bool = false
var is_finished: bool = false

var _player: CharacterBody3D = null
var _crouch_time: float = 0.0
var _hint: Label = null
var _fade: ColorRect = null
## Big floor number (5F..1F) in the middle of the black screen, so the line below it can stay.
var _floor_label: Label = null
## Counts the lines shown; a delayed hide only hides the line it was started for.
var _hint_serial: int = 0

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
	if bool(_player.get("is_crouching")):
		_crouch_time += delta
		_show_hint(GameText.get_text("prompt.stairs.keep_low"))
		if _crouch_time >= crouch_hold_seconds:
			_descend()
	else:
		_crouch_time = 0.0
		_show_hint(GameText.format("prompt.stairs.hint_crouch", [InputLabels.for_action(&"crouch")]))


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
	_hint_serial += 1
	if _hint != null:
		_hint.visible = false
	if _floor_label != null:
		_floor_label.visible = false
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
		GameState.set_phase(GameState.Phase.EVACUATION)
	var player: CharacterBody3D = _player
	player.set("can_move", false)
	# The line stays up through the fade and the floor count, at least as long as it takes to
	# read it (#158); the floor numbers have their own label above it.
	var line: String = GameText.get_text("prompt.stairs.descending")
	_show_hint(line)
	var line_shown_at: int = Time.get_ticks_msec()
	await _fade_to(1.0, fade_out_seconds)
	for floor_num: int in floors:
		_show_floor(GameText.format("prompt.stairs.floor", [floor_num]))
		await get_tree().create_timer(floor_seconds).timeout
	var still_to_read: float = reading_seconds(line) - float(Time.get_ticks_msec() - line_shown_at) / 1000.0
	if still_to_read > 0.0:
		await get_tree().create_timer(still_to_read).timeout
	_floor_label.visible = false
	player.global_position = ground_position
	player.velocity = Vector3.ZERO
	player.rotation.y = deg_to_rad(ground_yaw_deg)
	# Before the simulation (PREP) nothing is shown; after the quake the arrival is said. The
	# line stays on screen for its reading time while the player can already walk (#157).
	if evacuating:
		var arrived: String = GameText.get_text("prompt.stairs.arrived")
		_show_hint(arrived)
		_hide_hint_later(reading_seconds(arrived))
	else:
		_hint.visible = false
	await _fade_to(0.0, fade_in_seconds)
	descent_finished.emit()
	# The player stands on the ground floor next to the elevator with control back. The run
	# is not cleared here: reaching the evacuation shelter ends it (ShelterGoal).
	player.set("can_move", true)
	is_descending = false
	_player = null
	set_process(false)
	is_finished = evacuating


## How long a line must stay on screen to be read (#158).
static func reading_seconds(text: String) -> float:
	return maxf(READ_MIN_SECONDS, float(text.length()) * READ_SECONDS_PER_CHAR)


## Seconds the "going down" line is on screen before the ground floor: the fade, the floor
## count, and any extra wait so it can be read.
func descending_line_seconds() -> float:
	var planned: float = fade_out_seconds + float(floors.size()) * floor_seconds
	return maxf(planned, reading_seconds(GameText.get_text("prompt.stairs.descending")))


## Seconds on the ground floor before the player can move again (#157).
func ground_floor_wait_seconds() -> float:
	return fade_in_seconds


func _hide_hint_later(seconds: float) -> void:
	var serial: int = _hint_serial
	await get_tree().create_timer(seconds).timeout
	if serial == _hint_serial and _hint != null:
		_hint.visible = false


func _fade_to(alpha: float, seconds: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_property(_fade, "color:a", alpha, seconds)
	await tween.finished


func _show_hint(text: String) -> void:
	_hint_serial += 1
	_hint.text = text
	_hint.visible = true


func _show_floor(text: String) -> void:
	_floor_label.text = text
	_floor_label.visible = true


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
	_floor_label = Label.new()
	_floor_label.visible = false
	_floor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_floor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_floor_label.add_theme_font_size_override("font_size", 72)
	_floor_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_floor_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_floor_label.add_theme_constant_override("outline_size", 10)
	layer.add_child(_floor_label)
