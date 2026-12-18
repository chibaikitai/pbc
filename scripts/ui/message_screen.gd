class_name MessageScreen
extends CanvasLayer
## Reusable full-screen "title + text + [E] Continue" screen.
## It only reports that the player continued; the screen flow decides what happens next.

signal continued

@onready var title_label: Label = %TitleLabel
@onready var body_label: Label = %BodyLabel
@onready var prompt_label: Label = %PromptLabel


func _ready() -> void:
	visible = false
	prompt_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])


## prompt_key: GameText key of the prompt line; it takes the interact key name as %s.
func show_message(title: String, body: String, prompt_key: String = "screen.continue_prompt") -> void:
	prompt_label.text = GameText.format(prompt_key, [InputLabels.for_action(&"interact")])
	title_label.text = title
	body_label.text = body
	visible = true


func close() -> void:
	visible = false


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	# Consume the key so the player does not also interact with whatever it faces.
	get_viewport().set_input_as_handled()
	close()
	continued.emit()
