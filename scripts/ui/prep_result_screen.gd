class_name PrepResultScreen
extends CanvasLayer
## Screen 07 (#8): shows the Preparation Score and short feedback on the packed items.
## It only shows a Scoring.PreparationResult and reports Next; ScreenFlow computes the
## result from GameState.packed_items and decides what comes next.
## It never reads GameState and never shows priority names.

signal next_pressed

## At most this many item lines, so the screen stays short.
const MAX_ITEM_LINES: int = 4
## Of those, at most this many lines about useful items left out, so trap lines still fit.
const MAX_LEFT_OUT_LINES: int = 2
## Score at or above which the "many useful items" summary is shown.
const GOOD_SCORE: int = 80

@onready var title_label: Label = %TitleLabel
@onready var score_label: Label = %ScoreLabel
@onready var feedback_heading: Label = %FeedbackHeading
@onready var feedback_label: Label = %FeedbackLabel
@onready var next_button: Button = %NextButton


func _ready() -> void:
	visible = false
	title_label.text = ScoreTexts.text("PREP_RESULT_TITLE")
	feedback_heading.text = ScoreTexts.text("FEEDBACK_HEADING")
	next_button.text = "%s [%s]" % [ScoreTexts.text("NEXT_BUTTON"), InputLabels.for_action(&"interact")]
	next_button.pressed.connect(_on_next_button_pressed)


func show_result(result: Scoring.PreparationResult) -> void:
	score_label.text = ScoreTexts.SCORE_FORMAT % [result.score, Scoring.PREPARATION_MAX]
	feedback_label.text = "\n".join(build_feedback_lines(result))
	visible = true
	next_button.grab_focus()


func close() -> void:
	visible = false


## The feedback text for a result: summary lines first, then items the player left out
## (most important first), then trap items the player packed. Pure, so tests can call it.
## With capped = false every item line is returned (Screen 20, which scrolls).
static func build_feedback_lines(result: Scoring.PreparationResult, capped: bool = true) -> PackedStringArray:
	var left_out: PackedStringArray = []
	var traps: PackedStringArray = []
	for line: Scoring.ScoreLine in result.lines:
		var text: String = ScoreTexts.get_item_feedback(line.subject)
		if text == "":
			continue
		if line.reason_key == Scoring.REASON_MISSED_USEFUL:
			left_out.append(ScoreTexts.text("LEFT_OUT_PREFIX") + text)
		elif line.reason_key == Scoring.REASON_PACKED_TRAP:
			traps.append(ScoreTexts.text("PACKED_PREFIX") + text)

	var lines: PackedStringArray = []
	if result.score >= GOOD_SCORE:
		lines.append(ScoreTexts.get_summary("item_feedback.all_useful"))
	if traps.is_empty():
		lines.append(ScoreTexts.get_summary("item_feedback.no_traps"))
	else:
		lines.append(ScoreTexts.get_summary("item_feedback.space_tip"))

	if not capped:
		lines.append_array(left_out)
		lines.append_array(traps)
		return lines

	var left_out_count: int = mini(left_out.size(), MAX_LEFT_OUT_LINES)
	var trap_count: int = mini(traps.size(), MAX_ITEM_LINES - left_out_count)
	# Give unused trap room back to left-out lines.
	left_out_count = mini(left_out.size(), MAX_ITEM_LINES - trap_count)
	lines.append_array(left_out.slice(0, left_out_count))
	lines.append_array(traps.slice(0, trap_count))
	return lines


func _on_next_button_pressed() -> void:
	_finish()


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	# Consume the key so the player does not also interact with whatever it faces.
	get_viewport().set_input_as_handled()
	_finish()


func _finish() -> void:
	if not visible:
		return
	close()
	next_pressed.emit()
