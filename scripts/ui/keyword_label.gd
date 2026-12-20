class_name KeywordLabel
extends RichTextLabel
## A text label that shows key words (KeywordText markup, [kw]...[/kw]) in a highlight colour
## with a dotted underline (#185). Use it like a Label: set_marked_text() takes the marked text
## (GameText.get_marked(), ScreenTexts bodies and goals), set_font_size() the size. It sizes
## itself to its text (fit_content), ignores the mouse and works with visible_characters.
## The dots are small squares drawn in _draw() (no shader), so they look the same in WebGL.

## Dot length and gap as a share of the font size.
const DOT_SCALE: float = 0.13
const DOT_MIN: float = 2.0
## A dark edge round each dot so it reads over the live 3D view.
const DOT_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.55)

var _effect: KeywordEffect = KeywordEffect.new()
var _marked: String = ""


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	install_effect(_effect)


## Shows `marked` (text with [kw] tags; any other "[" is shown as it is).
func set_marked_text(marked: String) -> void:
	_marked = marked
	text = KeywordText.to_bbcode(marked)


## The text as written, tags included.
func get_marked_text() -> String:
	return _marked


## The text the player reads (no tags).
func get_plain_text() -> String:
	return KeywordText.strip(_marked)


## The marked words, in order (for tests).
func get_keywords() -> Array[String]:
	return KeywordText.keywords(_marked)


## Like a Label's font_size theme override.
func set_font_size(size_px: int) -> void:
	add_theme_font_size_override(&"normal_font_size", size_px)


func set_font_color(color: Color) -> void:
	add_theme_color_override(&"default_color", color)


func _draw() -> void:
	if _effect.drawn.is_empty():
		return
	var font: Font = get_theme_font(&"normal_font")
	var font_size: int = get_theme_font_size(&"normal_font_size")
	var parsed: String = get_parsed_text()
	var dot: float = maxf(DOT_MIN, roundf(font_size * DOT_SCALE))
	var thickness: float = maxf(DOT_MIN, roundf(font_size * 0.09))
	var drop: float = maxf(2.0, roundf(font_size * 0.16))
	var indices: Array[int] = _effect.drawn.keys()
	indices.sort()
	# Runs of neighbouring characters on the same line become one dotted line.
	var run_start: int = 0
	for i: int in indices.size():
		var last: bool = i == indices.size() - 1
		if not last:
			var here: Vector2 = _effect.drawn[indices[i]]
			var next: Vector2 = _effect.drawn[indices[i + 1]]
			if indices[i + 1] == indices[i] + 1 and is_equal_approx(here.y, next.y):
				continue
		_draw_dots(indices.slice(run_start, i + 1), parsed, font, font_size, dot, thickness, drop)
		run_start = i + 1
	_effect.drawn.clear()


func _draw_dots(run: Array[int], parsed: String, font: Font, font_size: int, dot: float,
		thickness: float, drop: float) -> void:
	# A space at either end (a phrase broken over two lines) gets no dots.
	while not run.is_empty() and parsed.substr(run[-1], 1) == " ":
		run.pop_back()
	while not run.is_empty() and parsed.substr(run[0], 1) == " ":
		run.pop_front()
	if run.is_empty():
		return
	var first: Vector2 = _effect.drawn[run[0]]
	var last_index: int = run[-1]
	var end_x: float = _effect.drawn[last_index].x + font.get_char_size(parsed.unicode_at(last_index), font_size).x
	var y: float = first.y + drop
	var x: float = first.x
	while x + dot * 0.5 < end_x:
		var w: float = minf(dot, end_x - x)
		draw_rect(Rect2(x - 1.0, y - 1.0, w + 2.0, thickness + 2.0), DOT_SHADOW)
		draw_rect(Rect2(x, y, w, thickness), _effect.color)
		x += dot * 2.0
