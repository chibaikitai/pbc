class_name DialogueBox
extends CanvasLayer
## A talking box at the bottom of the screen over the live 3D view (no dim): the speaker's name
## tag, one line of speech at a time and "[E] Continue". The player presses interact (E) for
## the next line; after the last one the box closes and reports `finished`. It never reads
## GameState or freezes the player; ScreenFlow decides when to open it and what follows.
## Layer 15, with the other ScreenFlow screens (never open together with them).

signal finished

## A key press counts only this long after a line appears, so the key that ended the walk-in or
## the previous box cannot also skip the line.
const ACCEPT_DELAY_MSEC: int = 250

@onready var name_label: Label = %NameLabel
@onready var line_label: KeywordLabel = %LineLabel
@onready var prompt_label: Label = %PromptLabel

var _line_keys: Array[String] = []
var _index: int = -1
var _shown_at_msec: int = 0


func _ready() -> void:
	visible = false
	prompt_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])


## Opens the box with the speaker's name (a GameText key) and the lines (GameText keys).
func show_lines(name_key: String, line_keys: Array[String]) -> void:
	if line_keys.is_empty():
		return
	_line_keys = line_keys.duplicate()
	_index = -1
	name_label.text = GameText.get_text(name_key)
	visible = true
	advance()


## Next line, or close and report `finished` after the last one.
func advance() -> void:
	if not visible:
		return
	if _index + 1 >= _line_keys.size():
		close()
		finished.emit()
		return
	_index += 1
	line_label.set_marked_text(GameText.get_marked(_line_keys[_index]))
	_shown_at_msec = Time.get_ticks_msec()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## Index of the line on screen, or -1 when none.
func current_index() -> int:
	return _index if visible else -1


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	# Consume the key so nothing behind the box reacts to it.
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _shown_at_msec >= ACCEPT_DELAY_MSEC:
		advance()
