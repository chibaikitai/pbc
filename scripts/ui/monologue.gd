class_name Monologue
extends CanvasLayer
## The character's hitorigoto: a small subtitle-style box at the bottom-left with a name tag
## (what the player typed, GameState.character_name) and one muttered line at a time.
## It only shows text: it never reads input, never freezes the player and never changes
## GameState. ScreenFlow decides when to speak; each key speaks once per run (reset() clears).
## Layer 3: above the HUD (1), below the overlays (5) and the full-screen mission screens (15).

## Seconds one line stays fully visible.
const HOLD_SECONDS: float = 3.8
const FADE_SECONDS: float = 0.35
## Seconds of exploring without progress in the fire phase before a next-step hint shows.
const HINT_IDLE_SECONDS: float = 40.0

## The line on screen now ("" when nothing shows). Read by tests.
var current_line: String = ""
## The tag on screen now. Read by tests.
var current_name: String = ""

## Tests hand in their own GameState here; the game finds the autoload through the tree.
var state_override: Node = null

var _panel: PanelContainer
var _name_label: Label
var _line_label: Label
var _queue: Array[String] = []
var _tween: Tween
var _once_keys: Dictionary = {}


func _ready() -> void:
	layer = 3
	_build()
	_panel.modulate.a = 0.0
	_panel.visible = false


## Lines to say, in order. A new call while talking appends them.
func say(lines: Array[String]) -> void:
	for line: String in lines:
		_queue.append(line)
	if _tween == null or not _tween.is_running():
		_next()


## Says one random line from `lines`, once per run for this `key`.
func say_once(key: StringName, lines: Array[String]) -> void:
	if lines.is_empty() or not claim(key):
		return
	var pick: String = lines[randi() % lines.size()]
	say([pick])


## True the first time a key is claimed in a run, false afterwards.
func claim(key: StringName) -> bool:
	if _once_keys.has(key):
		return false
	_once_keys[key] = true
	return true


## A new run: every key may speak again and the box is empty.
func reset() -> void:
	_once_keys.clear()
	_queue.clear()
	if _tween != null:
		_tween.kill()
	current_line = ""
	if _panel != null:
		_panel.visible = false
		_panel.modulate.a = 0.0


func is_talking() -> bool:
	return not current_line.is_empty()


func _next() -> void:
	if _queue.is_empty():
		current_line = ""
		return
	current_line = _queue.pop_front()
	# Read through the tree, not the autoload name, so unit tests can hand in their own state.
	var state: Node = state_override
	if state == null and is_inside_tree():
		state = get_node_or_null(^"/root/GameState")
	var typed: String = ""
	if state != null and state.get(&"character_name") != null:
		typed = str(state.get(&"character_name"))
	current_name = MonologueTexts.tag_name(typed)
	if _panel == null:
		return
	_name_label.text = current_name
	_line_label.text = current_line
	_panel.visible = true
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_panel, "modulate:a", 1.0, FADE_SECONDS)
	_tween.tween_interval(HOLD_SECONDS)
	_tween.tween_property(_panel, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(_on_line_finished)


func _on_line_finished() -> void:
	_panel.visible = false
	current_line = ""
	_next()


func _build() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 48)
	add_child(margin)

	var anchor: VBoxContainer = VBoxContainer.new()
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.alignment = BoxContainer.ALIGNMENT_END
	margin.add_child(anchor)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(row)

	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(420, 0)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.78)
	style.border_color = Color(0.85, 0.2, 0.2, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	row.add_child(_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	_panel.add_child(box)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 16)
	_name_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.35))
	box.add_child(_name_label)

	_line_label = Label.new()
	_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.custom_minimum_size = Vector2(388, 0)
	_line_label.add_theme_font_size_override("font_size", 20)
	box.add_child(_line_label)
