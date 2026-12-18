class_name ScreenFlow
extends Node
## Tracks which screen of the mission is active and moves to the next one.
## Screens only report "finished"; this node decides what comes next.
## Steps map onto the existing GameState phases; they never replace them.

enum Step {
	MISSION1_INTRO,
	EXPLORE_PREP,
	PREP_TIME_UP,
	QUAKE,
}

signal step_changed(step: Step)
signal prep_time_changed(seconds_left: float)
## Emitted once when the preparation time runs out. Nothing listens yet (the next screen is TBD).
signal prep_time_expired

## Message text key per step (see ScreenTexts). Steps without an entry have no message screen.
const STEP_MESSAGE_KEYS: Dictionary = {
	Step.MISSION1_INTRO: &"mission1_intro",
	Step.PREP_TIME_UP: &"prep_time_up",
}

const NEXT_STEP: Dictionary = {
	Step.MISSION1_INTRO: Step.EXPLORE_PREP,
	Step.PREP_TIME_UP: Step.QUAKE,
}

@export var player: CharacterBody3D
## Used to close an open Profile / Bag / Guide overlay when preparation is forced to end.
@export var exploration_ui: ExplorationUI
## Layer holding the bag packing UI; hidden when preparation is forced to end.
@export var bag_layer: CanvasLayer
## Node with `trigger_quake()`. Temporary hand-off until the score and bed screens exist.
@export var quake_controller: Node
## Where to begin. Change it to test later screens when running the apartment scene directly (F6).
@export var start_step: Step = Step.MISSION1_INTRO
## Length of the Mission 1 preparation countdown, in seconds.
@export_range(10.0, 3600.0, 1.0) var prep_duration_seconds: float = 300.0
## Below this many seconds left the timer turns red.
@export var prep_warning_seconds: float = 60.0

@onready var message_screen: MessageScreen = %MessageScreen
@onready var prep_timer_label: Label = %PrepTimerLabel

var current_step: Step = Step.MISSION1_INTRO
var prep_time_left: float = 0.0
var _prep_timer_started: bool = false
var _prep_timer_running: bool = false


func _ready() -> void:
	message_screen.continued.connect(_on_message_continued)
	prep_timer_label.visible = false
	go_to(start_step)


func _process(delta: float) -> void:
	if not _prep_timer_running:
		return
	# The countdown belongs to the preparation phase only.
	if GameState.current_phase != GameState.Phase.PREP:
		_stop_prep_timer()
		return
	prep_time_left = maxf(prep_time_left - delta, 0.0)
	_update_prep_timer_label()
	prep_time_changed.emit(prep_time_left)
	if prep_time_left <= 0.0:
		_stop_prep_timer()
		prep_time_expired.emit()
		_force_end_preparation()


func go_to(step: Step) -> void:
	current_step = step
	step_changed.emit(step)
	var key: StringName = STEP_MESSAGE_KEYS.get(step, &"")
	if key != &"" and ScreenTexts.has_message(key):
		_freeze_player(true)
		message_screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_body(key))
		return
	_enter_gameplay_step(step)


func _enter_gameplay_step(step: Step) -> void:
	if step == Step.EXPLORE_PREP:
		GameState.set_phase(GameState.Phase.PREP)
		_start_prep_timer()
	elif step == Step.QUAKE:
		# TODO: temporary hand-off. Intended flow after "time up" + Continue: the view moves to the bed
		# automatically, fades to black (sleep), and the earthquake hits while the player sleeps
		# (Screen 07 score -> Screen 08 bed cutscene -> Screen 09 quake).
		if is_instance_valid(quake_controller) and quake_controller.has_method("trigger_quake"):
			quake_controller.trigger_quake()
	_resume_player()


## Time is up: close anything the player has open and show the "time is up" screen.
## Items not packed yet stay unpacked (bag_packed is not changed here).
func _force_end_preparation() -> void:
	if is_instance_valid(exploration_ui):
		exploration_ui.close_active_overlay()
	if is_instance_valid(bag_layer):
		bag_layer.visible = false
	go_to(Step.PREP_TIME_UP)


## Starts the countdown once per run, the first time exploration begins.
func _start_prep_timer() -> void:
	if _prep_timer_started:
		return
	_prep_timer_started = true
	_prep_timer_running = true
	prep_time_left = prep_duration_seconds
	prep_timer_label.visible = true
	_update_prep_timer_label()
	prep_time_changed.emit(prep_time_left)


func _stop_prep_timer() -> void:
	_prep_timer_running = false
	prep_timer_label.visible = false


func _update_prep_timer_label() -> void:
	var total: int = ceili(prep_time_left)
	var minutes: int = floori(total / 60.0)
	prep_timer_label.text = "Time %02d:%02d" % [minutes, total - minutes * 60]
	var color: Color = Color(1.0, 0.4, 0.4) if prep_time_left <= prep_warning_seconds else Color.WHITE
	prep_timer_label.add_theme_color_override("font_color", color)


func _on_message_continued() -> void:
	if NEXT_STEP.has(current_step):
		go_to(NEXT_STEP[current_step])
	else:
		_resume_player()


func _freeze_player(frozen: bool) -> void:
	if is_instance_valid(player):
		player.can_move = not frozen


func _resume_player() -> void:
	# Wait one frame so the key that closed the message is not also handled by the player.
	await get_tree().process_frame
	_freeze_player(false)
