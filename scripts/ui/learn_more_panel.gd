class_name LearnMorePanel
extends Control
## The "Learn More" panel opened by Details on Screen 20 (#21).
## Two tabs: "Staying Safe" (short safety topics, ScoreTexts.LEARN_MORE) and
## "Past Earthquakes" (a card per earthquake from PastEarthquakes). A card opens that
## earthquake's page: photos with credits, key facts, what happened, lessons, and a
## button that opens an official archive in the browser.
## Pure presentation: it reads only text tables, never GameState.

signal closed

const COLOR_BG: Color = Color("0f1b2d")
const COLOR_CARD: Color = Color("17263d")
const COLOR_CARD_HOVER: Color = Color("1f3350")
const COLOR_TEXT: Color = Color("e8eef7")
const COLOR_MUTED: Color = Color("9fb0c8")
const COLOR_SAFETY: Color = Color("2bb3a3")

enum Page { TOPICS, QUAKES, DETAIL }

@onready var title_label: Label = %PanelTitle
@onready var back_button: Button = %BackButton
@onready var close_button: Button = %CloseButton
@onready var topics_tab: Button = %TopicsTab
@onready var quakes_tab: Button = %QuakesTab
@onready var topics_scroll: ScrollContainer = %TopicsScroll
@onready var topics_list: VBoxContainer = %TopicsList
@onready var quakes_scroll: ScrollContainer = %QuakesScroll
@onready var quakes_grid: GridContainer = %QuakesGrid
@onready var detail_scroll: ScrollContainer = %DetailScroll
@onready var detail_box: VBoxContainer = %DetailBox

var _page: Page = Page.TOPICS
var _quake: Dictionary = {}
var _photo_index: int = 0
var _photo_rect: TextureRect
var _photo_caption: Label
var _photo_credit: Label
var _photo_counter: Label


func _ready() -> void:
	title_label.text = ScoreTexts.text("LEARN_MORE_TITLE")
	back_button.text = PastEarthquakes.UI["back"]
	close_button.text = ScoreTexts.text("CLOSE_BUTTON")
	topics_tab.text = PastEarthquakes.UI["tab_topics"]
	quakes_tab.text = PastEarthquakes.UI["tab_quakes"]
	var group: ButtonGroup = ButtonGroup.new()
	topics_tab.button_group = group
	quakes_tab.button_group = group
	topics_tab.pressed.connect(_on_topics_tab_pressed)
	quakes_tab.pressed.connect(_on_quakes_tab_pressed)
	back_button.pressed.connect(_on_back_pressed)
	close_button.pressed.connect(_on_close_pressed)
	for tab: Button in [topics_tab, quakes_tab]:
		tab.add_theme_stylebox_override(&"normal", _style(COLOR_CARD, COLOR_CARD, 0))
		tab.add_theme_stylebox_override(&"hover", _style(COLOR_CARD_HOVER, COLOR_CARD_HOVER, 0))
		tab.add_theme_stylebox_override(&"pressed", _style(COLOR_SAFETY.darkened(0.45), COLOR_SAFETY, 0, 2))
		tab.add_theme_stylebox_override(&"hover_pressed", _style(COLOR_SAFETY.darkened(0.35), COLOR_SAFETY, 0, 2))
		tab.add_theme_color_override(&"font_color", COLOR_MUTED)
		tab.add_theme_color_override(&"font_pressed_color", COLOR_TEXT)
		tab.add_theme_color_override(&"font_hover_pressed_color", COLOR_TEXT)
	for button: Button in [back_button, close_button]:
		button.add_theme_stylebox_override(&"normal", _style(COLOR_CARD, COLOR_MUTED, 0, 1))
		button.add_theme_stylebox_override(&"hover", _style(COLOR_CARD_HOVER, COLOR_TEXT, 0, 1))
		button.add_theme_stylebox_override(&"pressed", _style(COLOR_CARD_HOVER, COLOR_TEXT, 0, 1))
	_build_topics()
	_build_quake_cards()
	_show_page(Page.TOPICS)


## Opens the panel on the first tab.
func open() -> void:
	visible = true
	topics_tab.button_pressed = true
	_show_page(Page.TOPICS)
	close_button.grab_focus()


## Opens one earthquake's page directly (used by tests and screenshots).
func open_quake(quake_id: String) -> void:
	var quake: Dictionary = PastEarthquakes.get_quake(quake_id)
	if quake.is_empty():
		return
	visible = true
	quakes_tab.button_pressed = true
	_open_detail(quake)


func _show_page(page: Page) -> void:
	_page = page
	topics_scroll.visible = page == Page.TOPICS
	quakes_scroll.visible = page == Page.QUAKES
	detail_scroll.visible = page == Page.DETAIL
	back_button.visible = page == Page.DETAIL
	var scroll: ScrollContainer = [topics_scroll, quakes_scroll, detail_scroll][page]
	scroll.scroll_vertical = 0


# --- Staying Safe -------------------------------------------------------------

func _build_topics() -> void:
	for section: Array in ScoreTexts.learn_more():
		var card: PanelContainer = _card(COLOR_SAFETY)
		var box: VBoxContainer = _vbox(card, 6)
		box.add_child(_label(section[1], 21, COLOR_SAFETY))
		box.add_child(_label(section[2], 17, COLOR_TEXT, true))
		topics_list.add_child(card)


# --- Past Earthquakes list ------------------------------------------------------

func _build_quake_cards() -> void:
	for quake: Dictionary in PastEarthquakes.QUAKES:
		var accent: Color = quake["accent"]
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(300, 310)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override(&"normal", _style(COLOR_CARD, accent, 6))
		button.add_theme_stylebox_override(&"hover", _style(COLOR_CARD_HOVER, accent, 6))
		button.add_theme_stylebox_override(&"pressed", _style(COLOR_CARD_HOVER, accent, 6))
		button.add_theme_stylebox_override(&"focus", _style(Color(0, 0, 0, 0), COLOR_TEXT, 0, 2))
		button.pressed.connect(_open_detail.bind(quake))
		var margin: MarginContainer = MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side: String in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 16)
		var box: VBoxContainer = _vbox(margin, 4)
		var photos: Array = quake["photos"]
		if not photos.is_empty():
			var thumb: TextureRect = TextureRect.new()
			thumb.texture = load(photos[0]["path"]) as Texture2D
			thumb.custom_minimum_size = Vector2(0, 120)
			thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			thumb.clip_contents = true
			thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(thumb)
		box.add_child(_label(str(quake["year"]), 30, accent))
		box.add_child(_label(quake["name"], 19, COLOR_TEXT, true))
		box.add_child(_label(quake["tagline"], 15, COLOR_MUTED, true))
		button.add_child(margin)
		quakes_grid.add_child(button)


# --- One earthquake ---------------------------------------------------------------

func _open_detail(quake: Dictionary) -> void:
	_quake = quake
	_photo_index = 0
	for child: Node in detail_box.get_children():
		detail_box.remove_child(child)
		child.queue_free()
	var accent: Color = quake["accent"]

	detail_box.add_child(_label(quake["name"], 32, accent))
	detail_box.add_child(_label(quake["subtitle"], 18, COLOR_MUTED, true))
	detail_box.add_child(_build_stats(quake["stats"], accent))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var photos: Array = quake["photos"]
	if not photos.is_empty():
		var viewer: Control = _build_photo_viewer(accent)
		viewer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		viewer.size_flags_stretch_ratio = 1.4
		row.add_child(viewer)
		_show_photo()
	var facts_card: PanelContainer = _card(accent)
	facts_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var facts_box: VBoxContainer = _vbox(facts_card, 10)
	facts_box.add_child(_label(PastEarthquakes.UI["facts"], 21, accent))
	for fact: Array in quake["facts"]:
		var fact_box: VBoxContainer = _vbox(facts_box, 0)
		fact_box.add_child(_label(fact[0], 14, COLOR_MUTED))
		fact_box.add_child(_label(fact[1], 16, COLOR_TEXT, true))
	row.add_child(facts_card)
	detail_box.add_child(row)

	for section: Array in [["what_happened", quake["story"]], ["lessons", quake["lessons"]]]:
		var card: PanelContainer = _card(accent)
		var box: VBoxContainer = _vbox(card, 6)
		box.add_child(_label(PastEarthquakes.UI[section[0]], 21, accent))
		box.add_child(_label(section[1], 17, COLOR_TEXT, true))
		detail_box.add_child(card)

	var archive: Button = Button.new()
	archive.text = PastEarthquakes.UI["archive"] % quake["archive_name"]
	archive.add_theme_font_size_override(&"font_size", 18)
	archive.add_theme_stylebox_override(&"normal", _style(accent.darkened(0.35), accent, 0))
	archive.add_theme_stylebox_override(&"hover", _style(accent.darkened(0.15), accent, 0))
	archive.add_theme_stylebox_override(&"pressed", _style(accent.darkened(0.15), accent, 0))
	archive.custom_minimum_size = Vector2(0, 48)
	archive.pressed.connect(_on_archive_pressed)
	detail_box.add_child(archive)
	detail_box.add_child(_label(PastEarthquakes.UI["archive_note"], 14, COLOR_MUTED, true))
	detail_box.add_child(_label(PastEarthquakes.UI["sources"] % quake["sources"], 13, COLOR_MUTED, true))

	_show_page(Page.DETAIL)
	back_button.grab_focus()


func _build_stats(stats: Array, accent: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stat: Array in stats:
		var tile: PanelContainer = PanelContainer.new()
		tile.add_theme_stylebox_override(&"panel", _style(accent.darkened(0.7), accent, 0, 2))
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box: VBoxContainer = _vbox(tile, 2)
		var value: Label = _label(stat[1], 30, COLOR_TEXT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var stat_name: Label = _label(stat[0], 15, accent.lightened(0.25))
		stat_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(value)
		box.add_child(stat_name)
		row.add_child(tile)
	return row


func _build_photo_viewer(accent: Color) -> Control:
	var card: PanelContainer = _card(accent)
	var box: VBoxContainer = _vbox(card, 6)
	_photo_rect = TextureRect.new()
	_photo_rect.custom_minimum_size = Vector2(0, 300)
	_photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_photo_rect)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prev: Button = Button.new()
	prev.text = PastEarthquakes.UI["prev"]
	prev.pressed.connect(_on_photo_step.bind(-1))
	var next: Button = Button.new()
	next.text = PastEarthquakes.UI["next"]
	next.pressed.connect(_on_photo_step.bind(1))
	_photo_counter = _label("", 15, COLOR_MUTED)
	_photo_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var single: bool = (_quake["photos"] as Array).size() < 2
	prev.visible = not single
	next.visible = not single
	row.add_child(prev)
	row.add_child(_photo_counter)
	row.add_child(next)
	box.add_child(row)
	_photo_caption = _label("", 16, COLOR_TEXT, true)
	box.add_child(_photo_caption)
	_photo_credit = _label("", 13, COLOR_MUTED, true)
	box.add_child(_photo_credit)
	return card


func _show_photo() -> void:
	var photos: Array = _quake["photos"]
	var photo: Dictionary = photos[_photo_index]
	_photo_rect.texture = load(photo["path"]) as Texture2D
	_photo_caption.text = photo["caption"]
	_photo_credit.text = photo["credit"]
	_photo_counter.text = PastEarthquakes.UI["photo_counter"] % [_photo_index + 1, photos.size()]


func _on_photo_step(step: int) -> void:
	var count: int = (_quake["photos"] as Array).size()
	_photo_index = posmod(_photo_index + step, count)
	_show_photo()


func _on_archive_pressed() -> void:
	# A direct click, so browsers allow the new tab in the web build.
	OS.shell_open(_quake["archive_url"])


# --- Navigation ------------------------------------------------------------------

func _on_topics_tab_pressed() -> void:
	_show_page(Page.TOPICS)


func _on_quakes_tab_pressed() -> void:
	_show_page(Page.QUAKES)


func _on_back_pressed() -> void:
	_show_page(Page.QUAKES)
	quakes_tab.grab_focus()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()


# --- Small builders --------------------------------------------------------------

func _style(bg: Color, accent: Color, accent_width: int, border: int = 0) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = accent
	style.border_width_left = accent_width if border == 0 else border
	style.border_width_top = border
	style.border_width_right = border
	style.border_width_bottom = border
	style.set_corner_radius_all(8)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func _card(accent: Color) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", _style(COLOR_CARD, accent, 6))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _vbox(parent: Control, separation: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box


func _label(text: String, size: int, color: Color, wrap: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
