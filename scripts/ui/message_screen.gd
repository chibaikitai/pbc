class_name MessageScreen
extends CanvasLayer
## Reusable full-screen "title + text + [E] Continue" screen.
## It only reports that the player continued; the screen flow decides what happens next.

signal continued

const DEFAULT_TITLE_SIZE: int = 36

@onready var title_label: Label = %TitleLabel
@onready var heading_label: Label = %HeadingLabel
@onready var body_label: Label = %BodyLabel
@onready var prompt_label: Label = %PromptLabel


func _ready() -> void:
	visible = false
	prompt_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])


## prompt_key: GameText key of the prompt line; it takes the interact key name as %s.
## style (optional, see ScreenTexts): "heading" is a second line under the title,
## "title_color" and "title_size" make the title stand out (e.g. GAME OVER).
func show_message(title: String, body: String, prompt_key: String = "screen.continue_prompt",
		style: Dictionary = {}) -> void:
	prompt_label.text = GameText.format(prompt_key, [InputLabels.for_action(&"interact")])
	title_label.text = title
	title_label.add_theme_color_override("font_color", style.get("title_color", Color.WHITE) as Color)
	title_label.add_theme_font_size_override("font_size", int(style.get("title_size", DEFAULT_TITLE_SIZE)))
	title_label.add_theme_constant_override("outline_size", int(style.get("title_outline", 0)))
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	heading_label.text = str(style.get("heading", ""))
	heading_label.visible = heading_label.text != ""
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
