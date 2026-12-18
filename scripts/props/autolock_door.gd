class_name AutolockDoor
extends Node3D

signal lock_state_changed(is_unlocked: bool)

@export var left_panel: Node3D
@export var right_panel: Node3D
@export var status_led: MeshInstance3D
@export var status_label: Label3D
@export var slide_distance: float = 0.78
@export var slide_duration: float = 0.65
@export var auto_close_delay: float = 4.5

## Seconds between the door starting to open and Game Clear, so the player sees it open.
const GAME_CLEAR_DELAY: float = 1.0

var is_open: bool = false
var is_unlocked: bool = false

var _left_closed_x: float = 0.0
var _right_closed_x: float = 0.0
var _tween: Tween = null
var _close_timer: SceneTreeTimer = null
var _game_clear_pending: bool = false


func _ready() -> void:
	if is_instance_valid(left_panel):
		_left_closed_x = left_panel.position.x
	if is_instance_valid(right_panel):
		_right_closed_x = right_panel.position.x
	_update_status_visuals()


func unlock_and_open() -> void:
	is_unlocked = true
	lock_state_changed.emit(true)
	_set_open(true)
	_schedule_auto_close()


## The player opens the door from inside to leave. This is the outermost door of the
## building entrance, so opening it while evacuating ends the run as a Game Clear.
func open_for_exit() -> void:
	is_unlocked = true
	lock_state_changed.emit(true)
	_set_open(true)
	_schedule_auto_close()
	if can_trigger_game_clear():
		_game_clear_pending = true
		get_tree().create_timer(GAME_CLEAR_DELAY).timeout.connect(_on_game_clear_delay_finished)


## True when leaving through this door should end the run: the player is evacuating
## (MITIGATION or EVACUATION), the run is still going and Game Clear is not already on its way.
func can_trigger_game_clear() -> bool:
	if _game_clear_pending or GameState.run_outcome != ResponseRecord.Outcome.IN_PROGRESS:
		return false
	var phase: GameState.Phase = GameState.current_phase
	return phase == GameState.Phase.MITIGATION or phase == GameState.Phase.EVACUATION


func _on_game_clear_delay_finished() -> void:
	_game_clear_pending = false
	if GameState.run_outcome != ResponseRecord.Outcome.IN_PROGRESS:
		return
	GameState.set_phase(GameState.Phase.EVACUATION)
	# The room listens to evacuation_completed: it records GAME_CLEAR and opens Screen 20.
	GameState.complete_evacuation()


func _schedule_auto_close() -> void:
	_close_timer = get_tree().create_timer(auto_close_delay)
	var current_timer := _close_timer
	current_timer.timeout.connect(_on_auto_close_timeout.bind(current_timer))


func _on_auto_close_timeout(timer: SceneTreeTimer) -> void:
	if timer != _close_timer:
		return
	_set_open(false)
	is_unlocked = false
	lock_state_changed.emit(false)


func _set_open(open: bool) -> void:
	is_open = open
	_update_status_visuals()

	if _tween and _tween.is_running():
		_tween.kill()

	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(left_panel):
		var target_l := _left_closed_x - slide_distance if is_open else _left_closed_x
		_tween.tween_property(left_panel, "position:x", target_l, slide_duration)
	if is_instance_valid(right_panel):
		var target_r := _right_closed_x + slide_distance if is_open else _right_closed_x
		_tween.tween_property(right_panel, "position:x", target_r, slide_duration)


func _update_status_visuals() -> void:
	if is_instance_valid(status_led):
		var mat := status_led.get_surface_override_material(0) as StandardMaterial3D
		if mat:
			var col := Color(0.18, 0.92, 0.35, 1.0) if is_unlocked else Color(0.95, 0.2, 0.15, 1.0)
			mat.albedo_color = col
			mat.emission = col
	if is_instance_valid(status_label):
		status_label.text = GameText.get_text("sign.autolock.status_unlocked" if is_unlocked else "sign.autolock.status_locked")
		status_label.modulate = Color(0.45, 1.0, 0.55, 1.0) if is_unlocked else Color(1.0, 0.55, 0.45, 1.0)
