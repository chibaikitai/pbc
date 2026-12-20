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
## details (#188) as a list of cards, Preparation first, then Response (built from the Scoring
## lines; never from UI text). Choosing a card shows what to remember about it on the right.

signal play_again_requested
signal return_to_title_requested

## Colours of the score detail points: gained, lost, none.
const POINTS_PLUS_COLOR: String = "#7dff8c"
const POINTS_MINUS_COLOR: String = "#ff7d7d"
const POINTS_ZERO_COLOR: String = "#a0a8b4"

enum Section { PREPARATION, RESPONSE }


## One card of the score details: what it is, its points and what to remember about it.
class DetailCard:
	extends RefCounted
	var section: Section = Section.PREPARATION
	var title: String = ""
	## Points shown on the card; `has_points` false hides them (the bag summary card).
	var points: int = 0
	var has_points: bool = true
	var explanation: String = ""
	## A useful item the player left out: shown dimmed, without points.
	var left_out: bool = false
	## The heading over the explanation (the title, or "Left out: <item>").
	var heading: String = ""

	func _init(p_section: Section, p_title: String, p_points: int, p_explanation: String, p_has_points: bool = true) -> void:
		section = p_section
		title = p_title
		heading = p_title
		points = p_points
		explanation = p_explanation
		has_points = p_has_points

var _card_group: ButtonGroup = ButtonGroup.new()

@onready var title_label: Label = %TitleLabel
@onready var time_label: Label = %TimeLabel
@onready var details_heading: Label = %ScoreDetailsHeading
@onready var card_list: VBoxContainer = %CardList
@onready var details_scroll: ScrollContainer = %DetailsScroll
@onready var preparation_heading: Label = %PreparationHeading
@onready var preparation_value: Label = %PreparationValue
@onready var response_heading: Label = %ResponseHeading
@onready var response_value: Label = %ResponseValue
@onready var overall_heading: Label = %OverallHeading
@onready var overall_value: Label = %OverallValue
@onready var rank_label: Label = %RankLabel
@onready var review_heading: Label = %ReviewHeading
@onready var review_text: KeywordLabel = %ReviewText
@onready var review_scroll: ScrollContainer = %ReviewScroll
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
	details_heading.text = ScoreTexts.text("SCORE_DETAILS_HEADING")
	time_label.text = ""
	play_again_button.text = ScoreTexts.get_review("review_play_again")
	return_title_button.text = ScoreTexts.get_review("review_return_title")
	details_button.text = ScoreTexts.text("DETAILS_BUTTON")
	learn_more_panel.visible = false
	review_text.set_font_size(20)

	play_again_button.pressed.connect(_on_play_again_pressed)
	return_title_button.pressed.connect(_on_return_title_pressed)
	details_button.pressed.connect(_on_details_pressed)
	learn_more_panel.closed.connect(_on_learn_more_closed)


## `run_seconds` is how long the run took; a negative value hides the time.
func show_result(result: Scoring.FinalResult, outcome: ResponseRecord.Outcome,
		run_seconds: float = -1.0) -> void:
	title_label.text = ScoreTexts.get_review(title_key(outcome))
	time_label.text = format_time(run_seconds) if run_seconds >= 0.0 else ""
	_build_cards(build_cards(result))
	preparation_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.preparation.score, Scoring.PREPARATION_MAX]
	response_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.response.score, Scoring.RESPONSE_MAX]
	# The total stands out in the middle (bold, large, gold); the rank sits under it.
	overall_value.text = ScoreTexts.RESULT_SCORE_FORMAT % [result.total,
			Scoring.PREPARATION_MAX + Scoring.RESPONSE_MAX]
	rank_label.text = ScoreTexts.text("RANK_FORMAT") % result.rank
	rank_label.add_theme_color_override("font_color", rank_color(result.rank))
	_show_note(ScoreTexts.get_review("review_learn"), ScoreTexts.text("DETAIL_PICK_HINT"))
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
	return ScoreTexts.text("TIME_FORMAT") % [total / 60, total % 60]


## "+10", "-5" or "0".
static func format_points(points: int) -> String:
	return "+%d" % points if points > 0 else str(points)


## The DETAIL_LABELS key part for a Response Score line: urgent, done or missed.
static func detail_state(line: Scoring.ScoreLine) -> String:
	if line.reason_key == "review_urgent":
		return "urgent"
	# Done, but with 0 points: the coat, and what was done only after a time slip.
	if line.subject == "coat" or line.subject == "time" or line.reason_key == Scoring.REASON_LATE_GAS_BREAKER \
			or line.reason_key == Scoring.REASON_LATE_STAIRS:
		return "done"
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


## The cards of the score details, Preparation first: the bag summary, the packed items that
## changed the score (gains, then losses), the useful items left out; then the Response lines
## that have a label. Pure (from the Scoring lines), so tests can call it.
static func build_cards(result: Scoring.FinalResult) -> Array[DetailCard]:
	var cards: Array[DetailCard] = []
	cards.append(DetailCard.new(Section.PREPARATION, ScoreTexts.text("BAG_HEADING"), 0, _bag_summary(result), false))
	for line: Scoring.ScoreLine in build_preparation_details(result):
		cards.append(DetailCard.new(Section.PREPARATION, _item_name(line.subject), line.points, _item_note(line.subject)))
	for line: Scoring.ScoreLine in result.preparation.lines:
		if line.reason_key == Scoring.REASON_MISSED_USEFUL and ScoreTexts.get_item_feedback(line.subject) != "":
			var left: DetailCard = DetailCard.new(Section.PREPARATION, _item_name(line.subject), 0,
					_item_note(line.subject), false)
			left.left_out = true
			left.heading = ScoreTexts.text("DETAIL_LEFT_OUT_FORMAT") % left.title
			cards.append(left)
	for line: Scoring.ScoreLine in result.response.lines:
		var label: String = ScoreTexts.get_detail_label("%s.%s" % [line.subject, detail_state(line)])
		if label == "":
			continue
		var note: String = ScoreTexts.get_review(line.reason_key)
		# "Do not rush outside" belongs right after taking cover.
		if line.subject == "took_cover":
			note += "\n\n" + ScoreTexts.get_review("review_no_rush")
		cards.append(DetailCard.new(Section.RESPONSE, label, line.points, note if note != "" else ScoreTexts.text("DETAIL_NO_NOTE")))
	return cards


static func _item_name(item_id: String) -> String:
	return ItemCatalog.get_item(item_id).display_name if ItemCatalog.has_item(item_id) else item_id


static func _item_note(item_id: String) -> String:
	var note: String = ScoreTexts.get_item_feedback(item_id)
	return note if note != "" else ScoreTexts.text("DETAIL_NO_NOTE")


## The text of the bag summary card: nothing packed, or the Screen 07 summary line.
static func _bag_summary(result: Scoring.FinalResult) -> String:
	var packed: bool = false
	var trap_packed: bool = false
	for line: Scoring.ScoreLine in result.preparation.lines:
		if line.reason_key == Scoring.REASON_PACKED_USEFUL or line.reason_key == Scoring.REASON_PACKED_TRAP:
			packed = true
		if line.reason_key == Scoring.REASON_PACKED_TRAP:
			trap_packed = true
	var parts: PackedStringArray = []
	if not packed:
		parts.append(ScoreTexts.text("DETAIL_NO_ITEMS"))
	if result.preparation.score >= PrepResultScreen.GOOD_SCORE:
		parts.append(ScoreTexts.get_summary("item_feedback.all_useful"))
	parts.append(ScoreTexts.get_summary("item_feedback.space_tip" if trap_packed else "item_feedback.no_traps"))
	return "\n\n".join(parts)


## Where the ScoreTexts.KEY_PHRASES are in `text`: (start, end) pairs, end exclusive, sorted.
## Found without regard to case; the longest phrase wins where two overlap.
static func keyword_ranges(text: String) -> Array[Vector2i]:
	var lower: String = text.to_lower()
	var marks: Array[Vector2i] = []
	var phrases: Array[String] = ScoreTexts.key_phrases().duplicate()
	phrases.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for phrase: String in phrases:
		var from: int = 0
		while true:
			var at: int = lower.find(phrase.to_lower(), from)
			if at < 0:
				break
			var end: int = at + phrase.length()
			var taken: bool = false
			for mark: Vector2i in marks:
				if at < mark.y and end > mark.x:
					taken = true
					break
			if not taken:
				marks.append(Vector2i(at, end))
			from = end
	marks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	return marks


## The explanation with the ScoreTexts.KEY_PHRASES wrapped in [kw]...[/kw] (KeywordText, shown
## in light yellow with a dotted underline by KeywordLabel, as in the subtitles and missions).
static func mark_keywords(text: String) -> String:
	var out: String = ""
	var pos: int = 0
	for mark: Vector2i in keyword_ranges(text):
		out += text.substr(pos, mark.x - pos) + KeywordText.OPEN + text.substr(mark.x, mark.y - mark.x) + KeywordText.CLOSE
		pos = mark.y
	return out + text.substr(pos)


static func points_color(points: int) -> String:
	if points > 0:
		return POINTS_PLUS_COLOR
	return POINTS_MINUS_COLOR if points < 0 else POINTS_ZERO_COLOR


static func build_review_bbcode(result: Scoring.FinalResult) -> String:
	var parts: PackedStringArray = build_review_paragraphs(result)
	parts.append("[b]%s[/b]\n%s" % [
		ScoreTexts.text("BAG_HEADING"),
		"\n".join(PrepResultScreen.build_feedback_lines(result.preparation, false)),
	])
	return "\n\n".join(parts)


# --- The card list ----------------------------------------------------------------------

func _build_cards(cards: Array[DetailCard]) -> void:
	for child: Node in card_list.get_children():
		card_list.remove_child(child)
		child.queue_free()
	_card_group = ButtonGroup.new()
	var section: int = -1
	# The many item cards sit two to a row, so the Response part is not far below.
	var grid: GridContainer = null
	for card: DetailCard in cards:
		if int(card.section) != section:
			section = int(card.section)
			card_list.add_child(_make_section_label(section))
			grid = null
		if card.section == Section.PREPARATION and card.has_points:
			if grid == null:
				grid = GridContainer.new()
				grid.columns = 2
				grid.add_theme_constant_override("h_separation", 6)
				grid.add_theme_constant_override("v_separation", 6)
				grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				card_list.add_child(grid)
			grid.add_child(_make_card_button(card))
		else:
			card_list.add_child(_make_card_button(card))
	details_scroll.scroll_vertical = 0


func _make_section_label(section: int) -> Label:
	var label: Label = Label.new()
	label.text = ScoreTexts.get_review("review_preparation" if section == Section.PREPARATION else "review_response")
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.3))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_card_button(card: DetailCard) -> Button:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.button_group = _card_group
	button.custom_minimum_size = Vector2(0, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_stylebox_override("normal", _card_style(Color(0.13, 0.19, 0.29), Color(0.28, 0.36, 0.5), 1))
	button.add_theme_stylebox_override("hover", _card_style(Color(0.17, 0.25, 0.38), Color(0.4, 0.5, 0.68), 1))
	button.add_theme_stylebox_override("pressed", _card_style(Color(0.2, 0.33, 0.5), Color(1.0, 0.82, 0.3), 2))
	button.add_theme_stylebox_override("hover_pressed", _card_style(Color(0.22, 0.36, 0.54), Color(1.0, 0.82, 0.3), 2))
	button.add_theme_stylebox_override("focus", _card_style(Color(0, 0, 0, 0), Color(1, 1, 1), 2))
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -12
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	var title: Label = Label.new()
	title.text = card.title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	if card.left_out:
		# Dimmed and without points, so the whole name fits and it is clear it was not packed.
		button.modulate = Color(1, 1, 1, 0.55)
		button.add_theme_stylebox_override("normal", _card_style(Color(0.1, 0.13, 0.19), Color(0.22, 0.27, 0.36), 1))
	button.tooltip_text = card.title
	if card.has_points:
		var points: Label = Label.new()
		points.text = format_points(card.points)
		points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		points.add_theme_font_size_override("font_size", 18)
		points.add_theme_color_override("font_color", Color(points_color(card.points)))
		points.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(points)
	button.add_child(row)
	button.pressed.connect(_on_card_pressed.bind(card))
	return button


static func _card_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(6)
	return style


func _on_card_pressed(card: DetailCard) -> void:
	_show_note(card.heading, mark_keywords(card.explanation))


func _show_note(title: String, marked_text: String) -> void:
	review_heading.text = title
	review_text.set_marked_text(marked_text)
	review_scroll.scroll_vertical = 0


func _on_play_again_pressed() -> void:
	play_again_requested.emit()


func _on_return_title_pressed() -> void:
	return_to_title_requested.emit()


func _on_details_pressed() -> void:
	learn_more_panel.open()


func _on_learn_more_closed() -> void:
	details_button.grab_focus()
