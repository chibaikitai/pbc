class_name ScreenFlow
extends Node
## Tracks which screen of the mission is active and moves to the next one.
## Screens only report "finished"; this node decides what comes next.
## Steps map onto the existing GameState phases; they never replace them.

enum Step {
	MISSION1_INTRO,
	EXPLORE_PREP,
}

signal step_changed(step: Step)

## Message text key per step (see ScreenTexts). Steps without an entry have no message screen.
const STEP_MESSAGE_KEYS: Dictionary = {
	Step.MISSION1_INTRO: &"mission1_intro",
}

const NEXT_STEP: Dictionary = {
	Step.MISSION1_INTRO: Step.EXPLORE_PREP,
}

@export var player: CharacterBody3D
## Where to begin. Change it to test later screens when running the apartment scene directly (F6).
@export var start_step: Step = Step.MISSION1_INTRO

@onready var message_screen: MessageScreen = %MessageScreen

var current_step: Step = Step.MISSION1_INTRO


func _ready() -> void:
	message_screen.continued.connect(_on_message_continued)
	go_to(start_step)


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
	_resume_player()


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
