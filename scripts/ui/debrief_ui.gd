class_name DebriefUI
extends Control
## Screen 20 (#21): Final Result and Education Review.
## Shows a Scoring.FinalResult (computed by the room from GameState) and explains the
## player's choices. A small Details button opens optional "Learn More" reading
## (LearnMorePanel: safety topics and past earthquakes).
## It never reads GameState and never loads scenes: it only reports button presses.
## Game Over runs use the same screen with a GAME OVER title and still show both scores
## (team decision, 18 Dec 2026).
## It also shows how long the run took (#187, measured by ScreenFlow's RunClock) and the score
## details line by line (#188, from the Scoring lines; never from UI text).

signal play_again_requested
signal return_to_title_requested

## Colours of the score detail points: gained, lost, none.
const POINTS_PLUS_COLOR: String = "#7dff8c"
const POINTS_MINUS_COLOR: String = "#ff7d7d"
const POINTS_ZERO_COLOR: String = "#a0a8b4"

@onready var title_label: Label = %TitleLabel
@onready var time_label: Label = %TimeLabel
@onready var details_heading: Label = %ScoreDetailsHeading
@onready var details_text: RichTextLabel = %ScoreDetailsText
@onready var preparation_heading: Label = %PreparationHeading
@onready var preparation_value: Label = %PreparationValue
@onready var response_heading: Label = %ResponseHeading
@onready var response_value: Label = %ResponseValue
@onready var overall_heading: Label = %OverallHeading
@onready var overall_value: Label = %OverallValue
@onready var rank_label: Label = %RankLabel
@onready var review_heading: Label = %ReviewHeading
@onready var review_text: RichTextLabel = %ReviewText
@onready var play_again_button: Button = %PlayAgainButton
@onready var return_title_button: Button = %ReturnTitleButton
@onready var details_button: Button = %DetailsButton
@onready var learn_more_panel: LearnMorePanel = %LearnMorePanel


func _ready() -> void:
	title_label.text = ScoreTexts.get_review("review_title_clear")
	preparation_heading.text = ScoreTexts.get_review("review_preparation")
	response_heading.text = ScoreTexts.get_review("review_response")
	overall_heading.text = ScoreTexts.get_review("review_overall")
	review_heading.text = ScoreTexts.get_review("review_learn")
	details_heading.text = ScoreTexts.SCORE_DETAILS_HEADING
	time_label.text = ""
	play_again_button.text = ScoreTexts.get_review("review_play_again")
	return_title_button.text = ScoreTexts.get_review("review_return_title")
	details_button.text = ScoreTexts.DETAILS_BUTTON
	learn_more_panel.visible = false

	play_again_button.pressed.connect(_on_play_again_pressed)
	return_title_button.pressed.connect(_on_return_title_pressed)
	details_button.pressed.connect(_on_details_pressed)
	learn_more_panel.closed.connect(_on_learn_more_closed)


## `run_seconds` is how long the run took; a negative value hides the time.
func show_result(result: Scoring.FinalResult, outcome: ResponseRecord.Outcome,
		run_seconds: float = -1.0) -> void:
	title_label.text = ScoreTexts.get_review(title_key(outcome))
	time_label.text = format_time(run_seconds) if run_seconds >= 0.0 else ""
	details_text.text = build_details_bbcode(result)
	details_text.scroll_to_line(0)
	preparation_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.preparation.score, Scoring.PREPARATION_MAX]
	response_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.response.score, Scoring.RESPONSE_MAX]
	# The total stands out in the middle (bold, large, gold); the rank sits under it.
	overall_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.total,
			Scoring.PREPARATION_MAX + Scoring.RESPONSE_MAX]
	rank_label.text = ScoreTexts.RANK_FORMAT % result.rank
	rank_label.add_theme_color_override("font_color", rank_color(result.rank))
	review_text.text = build_review_bbcode(result)
	review_text.scroll_to_line(0)
	learn_more_panel.visible = false
	play_again_button.grab_focus()


## The colour of the rank letter: a different colour for each rank, none of them the gold of
## the total, so the rank stands out.
static func rank_color(rank: String) -> Color:
	match rank:
		"S":
			return Color(1.0, 0.35, 0.5)
		"A":
			return Color(0.45, 1.0, 0.55)
		"B":
			return Color(0.45, 0.8, 1.0)
	return Color(0.78, 0.66, 1.0)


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


## "Time: 4:32" (minutes can pass 59: "Time: 75:03"). Seconds are rounded down.
static func format_time(seconds: float) -> String:
	var total: int = maxi(floori(seconds), 0)
	return ScoreTexts.TIME_FORMAT % [total / 60, total % 60]


## "+10", "-5" or "0".
static func format_points(points: int) -> String:
	return "+%d" % points if points > 0 else str(points)


## The DETAIL_LABELS key part for a Response Score line: urgent, done or missed.
static func detail_state(line: Scoring.ScoreLine) -> String:
	if line.reason_key == "review_urgent":
		return "urgent"
	return "done" if line.points > 0 else "missed"


## The packed items that changed the Preparation Score: gains first, then losses.
static func build_preparation_details(result: Scoring.FinalResult) -> Array[Scoring.ScoreLine]:
	var gains: Array[Scoring.ScoreLine] = []
	var losses: Array[Scoring.ScoreLine] = []
	for line: Scoring.ScoreLine in result.preparation.lines:
		if line.points > 0:
			gains.append(line)
		elif line.points < 0:
			losses.append(line)
	gains.append_array(losses)
	return gains


static func preparation_detail_text(line: Scoring.ScoreLine) -> String:
	var name: String = line.subject
	if ItemCatalog.has_item(line.subject):
		name = ItemCatalog.get_item(line.subject).display_name
	return ScoreTexts.DETAIL_LINE_FORMAT % [format_points(line.points), name]


## "" when the line is not listed (no label, e.g. the coat).
static func response_detail_text(line: Scoring.ScoreLine) -> String:
	var label: String = ScoreTexts.get_detail_label("%s.%s" % [line.subject, detail_state(line)])
	if label == "":
		return ""
	return ScoreTexts.DETAIL_LINE_FORMAT % [format_points(line.points), label]


## One detail line per scored point, e.g. "+30: Took cover", "-5: Guitar". The Response lines
## that have a label come first (always a few lines, so they stay in view), then the packed items
## that changed the Preparation Score (gains, then losses; this list can be long and scrolls). Built from the Scoring lines only. Pure, so tests can call it.
static func build_detail_lines(result: Scoring.FinalResult) -> PackedStringArray:
	var lines: PackedStringArray = []
	for line: Scoring.ScoreLine in result.response.lines:
		var text: String = response_detail_text(line)
		if text != "":
			lines.append(text)
	for line: Scoring.ScoreLine in build_preparation_details(result):
		lines.append(preparation_detail_text(line))
	return lines


static func _colored(line: Scoring.ScoreLine, text: String) -> String:
	var color: String = POINTS_ZERO_COLOR
	if line.points > 0:
		color = POINTS_PLUS_COLOR
	elif line.points < 0:
		color = POINTS_MINUS_COLOR
	return "[color=%s]%s[/color]" % [color, text]


## The details column: the Response part, then the Preparation part (it may scroll), points coloured.
static func build_details_bbcode(result: Scoring.FinalResult) -> String:
	var prep: PackedStringArray = []
	for line: Scoring.ScoreLine in build_preparation_details(result):
		prep.append(_colored(line, preparation_detail_text(line)))
	if prep.is_empty():
		prep.append(ScoreTexts.DETAIL_NO_ITEMS)
	var response: PackedStringArray = []
	for line: Scoring.ScoreLine in result.response.lines:
		var text: String = response_detail_text(line)
		if text != "":
			response.append(_colored(line, text))
	return "[b]%s[/b]\n%s\n\n[b]%s[/b]\n%s" % [
		ScoreTexts.get_review("review_response"), "\n".join(response),
		ScoreTexts.get_review("review_preparation"), "\n".join(prep),
	]


static func build_review_bbcode(result: Scoring.FinalResult) -> String:
	var parts: PackedStringArray = build_review_paragraphs(result)
	parts.append("[b]%s[/b]\n%s" % [
		ScoreTexts.BAG_HEADING,
		"\n".join(PrepResultScreen.build_feedback_lines(result.preparation, false)),
	])
	return "\n\n".join(parts)


func _on_play_again_pressed() -> void:
	play_again_requested.emit()


func _on_return_title_pressed() -> void:
	return_to_title_requested.emit()


func _on_details_pressed() -> void:
	learn_more_panel.open()


func _on_learn_more_closed() -> void:
	details_button.grab_focus()
