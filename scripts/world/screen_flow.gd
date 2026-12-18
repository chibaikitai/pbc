class_name ScreenFlow
extends Node
## Tracks which screen of the mission is active and moves to the next one.
## Screens only report "finished"; this node decides what comes next.
## Steps map onto the existing GameState phases; they never replace them.

enum Step {
	MISSION1_INTRO,
	EXPLORE_PREP,
	## Screen 07 (#8): Preparation Score after the bag is packed. Not tied to a phase:
	## the bag can be packed in PREP or MITIGATION, and the phase stays as it was.
	PREP_RESULT,
	## Screen 10 (#11): shown once after the earthquake stops (QUAKE -> MITIGATION).
	SAFETY_CHECK,
}

signal step_changed(step: Step)
## The player pressed Next on the Preparation Score screen.
signal preparation_result_finished
## The player pressed Continue on the Safety Check screen. Screen 11 (smartphone alert) hooks in here.
signal safety_check_finished

## Message text key per step (see ScreenTexts). Steps without an entry have no message screen.
const STEP_MESSAGE_KEYS: Dictionary = {
	Step.MISSION1_INTRO: &"mission1_intro",
	# SAFETY_CHECK has no fixed key: it shows the "well done" or the "hurt" text (see _message_key).
}

const NEXT_STEP: Dictionary = {
	Step.MISSION1_INTRO: Step.EXPLORE_PREP,
}

@export var player: CharacterBody3D
## Where to begin. Change it to test later screens when running the apartment scene directly (F6).
@export var start_step: Step = Step.MISSION1_INTRO

@onready var message_screen: MessageScreen = %MessageScreen
@onready var prep_result_screen: PrepResultScreen = %PrepResultScreen

var current_step: Step = Step.MISSION1_INTRO
var _last_phase: int = 0
var _safety_check_shown: bool = false


func _ready() -> void:
	message_screen.continued.connect(_on_message_continued)
	prep_result_screen.next_pressed.connect(_on_prep_result_next)
	_last_phase = GameState.current_phase
	GameState.phase_changed.connect(_on_phase_changed)
	go_to(start_step)


func go_to(step: Step) -> void:
	current_step = step
	step_changed.emit(step)
	if step == Step.PREP_RESULT:
		_show_prep_result()
		return
	var key: StringName = _message_key(step)
	if key != &"" and ScreenTexts.has_message(key):
		_freeze_player(true)
		message_screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_body(key))
		return
	_enter_gameplay_step(step)


## Screen 10 depends on how the quake went: avoided (took cover) or not.
## Until the desk exists, "took cover" means the player crouched in the cover zone.
func _message_key(step: Step) -> StringName:
	if step == Step.SAFETY_CHECK:
		return &"quake_avoided" if GameState.took_cover_in_quake else &"quake_hit"
	return STEP_MESSAGE_KEYS.get(step, &"")


func _enter_gameplay_step(step: Step) -> void:
	if step == Step.EXPLORE_PREP:
		GameState.set_phase(GameState.Phase.PREP)
	_resume_player()


## Call when the bag packing screen closes (Screen 06 -> Screen 07).
func show_preparation_result() -> void:
	go_to(Step.PREP_RESULT)


func _show_prep_result() -> void:
	_freeze_player(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The score is computed from the recorded item IDs, never from UI text.
	var packed: Array[String] = GameState.packed_items
	prep_result_screen.show_result(Scoring.calculate_preparation(packed))


func _on_prep_result_next() -> void:
	# packed_items already holds the result; Screen 20 recomputes the same score from it.
	# TODO(#9): open Screen 08 here once it exists. Until then, return to the room.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	preparation_result_finished.emit()
	_resume_player()


## Screen 10 appears only once, right after the quake ends (QUAKE -> MITIGATION).
func _on_phase_changed(new_phase: int) -> void:
	var previous_phase: int = _last_phase
	_last_phase = new_phase
	if previous_phase == GameState.Phase.QUAKE \
			and new_phase == GameState.Phase.MITIGATION \
			and not _safety_check_shown:
		_safety_check_shown = true
		go_to(Step.SAFETY_CHECK)


func _on_message_continued() -> void:
	if current_step == Step.SAFETY_CHECK:
		# TODO(#12): open Screen 11 (smartphone alert) here once it exists.
		safety_check_finished.emit()
		_resume_player()
		return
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
