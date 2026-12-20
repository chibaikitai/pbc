class_name KeywordEffect
extends RichTextEffect
## The [kw] BBCode tag (KeywordText): colours the glyphs and notes where each one was drawn,
## so KeywordLabel can put a dotted underline under them in its _draw() (which runs right
## after the label has drawn its text). Only glyphs that are really drawn are noted, so a
## visible_characters typewriter shows the dots together with the letters.

var bbcode: String = KeywordText.TAG
var color: Color = KeywordText.KEYWORD_COLOR
## Character index (in the parsed text) -> glyph origin (left end of the baseline).
var drawn: Dictionary[int, Vector2] = {}


func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	if char_fx.outline:
		return true
	char_fx.color = Color(color, char_fx.color.a)
	# Glyph 0 is the paragraph end, not a letter.
	if char_fx.visible and char_fx.glyph_index != 0:
		drawn[char_fx.range.x] = char_fx.transform.origin + char_fx.offset
	return true
