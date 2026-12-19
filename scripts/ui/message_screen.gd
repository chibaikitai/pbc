class_name MessageScreen
extends CanvasLayer
## Reusable full-screen message card: an optional label ("MISSION 2"), a title, an optional
## heading, the body as a list of short key points (one row per line), an optional highlighted
## goal, and a prompt. It only reports that the player continued; the screen flow decides
## what happens next.

signal continued

const ACCENT: Color = Color(1.0, 0.72, 0.2)
const POINT_FONT_SIZE: int = 22
const MARKER_SIZE: float = 10.0
const DEFAULT_TITLE_SIZE: int = 38

## The input action that closes the screen. Normally interact ([E]); the crouch tutorial sets
## crouch, so the player has to press the crouch key once to go on.
var continue_action: StringName = &"interact"

@onready var label_chip: Label = %LabelChip
@onready var title_label: Label = %TitleLabel
@onready var heading_label: Label = %HeadingLabel
@onready var points_box: VBoxContainer = %PointsBox
@onready var goal_panel: PanelContainer = %GoalPanel
@onready var goal_heading: Label = %GoalHeading
@onready var goal_label: Label = %GoalLabel
@onready var prompt_label: Label = %PromptLabel


func _ready() -> void:
	visible = false
	prompt_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])


## body: one key point per line. prompt_key: GameText key of the prompt line; it takes the
## continue_action key name as %s. continue_action: the action that closes the screen
## (interact unless a screen needs another key, e.g. crouch for the crouch tutorial). style (optional, see ScreenTexts.get_style):
##   "label"  small heading above the title ("MISSION 2")
##   "goal"   the one thing to do, shown in a highlighted box
##   "heading" a second line under the title
##   "title_color" / "title_size" / "title_outline" make the title stand out (e.g. GAME OVER)
func show_message(title: String, body: String, prompt_key: String = "screen.continue_prompt",
		style: Dictionary = {}, continue_with: StringName = &"interact") -> void:
	continue_action = continue_with
	prompt_label.text = GameText.format(prompt_key, [InputLabels.for_action(continue_action)])
	var label: String = str(style.get("label", ""))
	label_chip.text = label
	label_chip.visible = label != ""
	title_label.text = title
	title_label.add_theme_color_override("font_color", style.get("title_color", Color.WHITE) as Color)
	title_label.add_theme_font_size_override("font_size", int(style.get("title_size", DEFAULT_TITLE_SIZE)))
	title_label.add_theme_constant_override("outline_size", int(style.get("title_outline", 0)))
	title_label.add_theme_color_override("font_outline_color", Color.BLACK)
	heading_label.text = str(style.get("heading", ""))
	heading_label.visible = heading_label.text != ""
	_set_points(body)
	var goal: String = str(style.get("goal", ""))
	goal_panel.visible = goal != ""
	goal_heading.text = GameText.get_text("screen.goal_heading")
	goal_label.text = goal
	visible = true


## Number of key point rows on screen (for tests).
func point_count() -> int:
	return points_box.get_child_count()


func close() -> void:
	visible = false


func _set_points(body: String) -> void:
	for child: Node in points_box.get_children():
		points_box.remove_child(child)
		child.queue_free()
	for line: String in body.split("\n", false):
		points_box.add_child(_make_point(line.strip_edges()))


## One row: a small accent square and the sentence.
func _make_point(text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	var marker_holder: Control = Control.new()
	marker_holder.custom_minimum_size = Vector2(MARKER_SIZE, POINT_FONT_SIZE * 1.4)
	marker_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker: ColorRect = ColorRect.new()
	marker.color = ACCENT
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.size = Vector2(MARKER_SIZE, MARKER_SIZE)
	marker.position = Vector2(0.0, POINT_FONT_SIZE * 0.7 - MARKER_SIZE * 0.5)
	marker_holder.add_child(marker)
	row.add_child(marker_holder)
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", POINT_FONT_SIZE)
	row.add_child(label)
	return row


func _input(event: InputEvent) -> void:
	if handle_event(event):
		# Consume the key so the player does not also interact with whatever it faces.
		get_viewport().set_input_as_handled()


## Closes the screen and emits `continued` when the event presses continue_action. Returns true
## when it did (the caller marks the event handled). Any other key does nothing.
func handle_event(event: InputEvent) -> bool:
	if not visible or not event.is_action_pressed(continue_action):
		return false
	if event is InputEventKey and event.echo:
		return false
	close()
	continued.emit()
	return true
