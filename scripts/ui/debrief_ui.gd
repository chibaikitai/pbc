class_name DebriefUI
extends Control
## Screen 20 (#21): Final Result and Education Review.
## Shows a Scoring.FinalResult (computed by the room from GameState) and explains the
## player's choices. A small Details button opens optional "Learn More" reading.
## It never reads GameState and never loads scenes: it only reports button presses.
## Game Over runs use the same screen with a GAME OVER title and still show both scores
## (team decision, 18 Dec 2026).

signal play_again_requested
signal return_to_title_requested

@onready var title_label: Label = %TitleLabel
@onready var preparation_heading: Label = %PreparationHeading
@onready var preparation_value: Label = %PreparationValue
@onready var response_heading: Label = %ResponseHeading
@onready var response_value: Label = %ResponseValue
@onready var overall_heading: Label = %OverallHeading
@onready var overall_value: Label = %OverallValue
@onready var review_heading: Label = %ReviewHeading
@onready var review_text: RichTextLabel = %ReviewText
@onready var play_again_button: Button = %PlayAgainButton
@onready var return_title_button: Button = %ReturnTitleButton
@onready var details_button: Button = %DetailsButton
@onready var details_panel: Control = %DetailsPanel
@onready var details_title: Label = %DetailsTitle
@onready var details_text: RichTextLabel = %DetailsText
@onready var close_details_button: Button = %CloseDetailsButton


func _ready() -> void:
	title_label.text = ScoreTexts.get_review("review_title_clear")
	preparation_heading.text = ScoreTexts.get_review("review_preparation")
	response_heading.text = ScoreTexts.get_review("review_response")
	overall_heading.text = ScoreTexts.get_review("review_overall")
	review_heading.text = ScoreTexts.get_review("review_learn")
	play_again_button.text = ScoreTexts.get_review("review_play_again")
	return_title_button.text = ScoreTexts.get_review("review_return_title")
	details_button.text = ScoreTexts.DETAILS_BUTTON
	details_title.text = ScoreTexts.LEARN_MORE_TITLE
	close_details_button.text = ScoreTexts.CLOSE_BUTTON
	details_text.text = build_details_bbcode()
	details_panel.visible = false

	play_again_button.pressed.connect(_on_play_again_pressed)
	return_title_button.pressed.connect(_on_return_title_pressed)
	details_button.pressed.connect(_on_details_pressed)
	close_details_button.pressed.connect(_on_close_details_pressed)


func show_result(result: Scoring.FinalResult, outcome: ResponseRecord.Outcome) -> void:
	title_label.text = ScoreTexts.get_review(title_key(outcome))
	preparation_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.preparation.score, Scoring.PREPARATION_MAX]
	response_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.response.score, Scoring.RESPONSE_MAX]
	overall_value.text = "%s\n%s" % [
		ScoreTexts.RESULT_SCORE_FORMAT % [result.total, Scoring.PREPARATION_MAX + Scoring.RESPONSE_MAX],
		ScoreTexts.RANK_FORMAT % result.rank,
	]
	review_text.text = build_review_bbcode(result)
	review_text.scroll_to_line(0)
	details_panel.visible = false
	play_again_button.grab_focus()


## The title text key for how the run ended.
static func title_key(outcome: ResponseRecord.Outcome) -> String:
	match outcome:
		ResponseRecord.Outcome.GAME_OVER_HAZARD, ResponseRecord.Outcome.GAME_OVER_ELEVATOR:
			return "review_title_game_over"
		_:
			return "review_title_clear"


## The review paragraphs for the player's own actions, in the order of
## docs/content/education_review.md, then the bag feedback from Screen 07.
static func build_review_paragraphs(result: Scoring.FinalResult) -> PackedStringArray:
	var paragraphs: PackedStringArray = []
	var seen: Dictionary[String, bool] = {}
	for line: Scoring.ScoreLine in result.response.lines:
		var text: String = ScoreTexts.get_review(line.reason_key)
		if text == "" or seen.has(line.reason_key):
			continue
		seen[line.reason_key] = true
		paragraphs.append(text)
		# "Do not rush outside" belongs right after taking cover.
		if line.subject == "took_cover":
			paragraphs.append(ScoreTexts.get_review("review_no_rush"))
	return paragraphs


static func build_review_bbcode(result: Scoring.FinalResult) -> String:
	var parts: PackedStringArray = build_review_paragraphs(result)
	parts.append("[b]%s[/b]\n%s" % [
		ScoreTexts.BAG_HEADING,
		"\n".join(PrepResultScreen.build_feedback_lines(result.preparation, false)),
	])
	return "\n\n".join(parts)


static func build_details_bbcode() -> String:
	var parts: PackedStringArray = []
	for section: Array in ScoreTexts.LEARN_MORE:
		parts.append("[b]%s[/b]\n%s" % [section[1], section[2]])
	return "\n\n".join(parts)


func _on_play_again_pressed() -> void:
	play_again_requested.emit()


func _on_return_title_pressed() -> void:
	return_to_title_requested.emit()


func _on_details_pressed() -> void:
	details_text.scroll_to_line(0)
	details_panel.visible = true
	close_details_button.grab_focus()


func _on_close_details_pressed() -> void:
	details_panel.visible = false
	details_button.grab_focus()
