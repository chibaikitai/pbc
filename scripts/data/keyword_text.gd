class_name KeywordText
extends RefCounted
## Key-word markup for subtitles and mission text (#185). A word or short phrase that says why
## something happened or what to do next is wrapped in [kw]...[/kw] in the text tables
## (GameText, ScreenTexts):
##
##     "It seems an [kw]electrical leak[/kw] started the fire."
##
## KeywordLabel shows it in KEYWORD_COLOR with a dotted underline. Everything else gets the
## plain text from strip() (GameText.get_text() already strips), so a plain Label never shows
## the tags. Keep it to a few words per line, and never nest the tags.

const OPEN: String = "[kw]"
const CLOSE: String = "[/kw]"
## The BBCode tag name of KeywordEffect.
const TAG: String = "kw"
## Light yellow: stands out from the white text and from the amber UI accent.
const KEYWORD_COLOR: Color = Color(1.0, 0.86, 0.3)


## The text without the key-word tags (what the player reads).
static func strip(text: String) -> String:
	return text.replace(OPEN, "").replace(CLOSE, "")


static func has_markup(text: String) -> bool:
	return text.contains(OPEN)


## The marked words and phrases, in order.
static func keywords(text: String) -> Array[String]:
	var found: Array[String] = []
	var from: int = 0
	while true:
		var start: int = text.find(OPEN, from)
		if start < 0:
			break
		var end: int = text.find(CLOSE, start + OPEN.length())
		if end < 0:
			break
		found.append(text.substr(start + OPEN.length(), end - start - OPEN.length()))
		from = end + CLOSE.length()
	return found


## True when every [kw] is closed by a [/kw] before the next one opens (no nesting, no
## stray or empty tags).
static func is_well_formed(text: String) -> bool:
	var open: bool = false
	var i: int = 0
	var last_open: int = -1
	while i < text.length():
		if text.substr(i, OPEN.length()) == OPEN:
			if open:
				return false
			open = true
			last_open = i
			i += OPEN.length()
		elif text.substr(i, CLOSE.length()) == CLOSE:
			if not open or i == last_open + OPEN.length():
				return false
			open = false
			i += CLOSE.length()
		else:
			i += 1
	return not open


## BBCode for a RichTextLabel: every other "[" (key hints such as "[E]") is escaped, so only
## the key-word tags are markup.
static func to_bbcode(text: String) -> String:
	return text.replace("[", "[lb]") \
			.replace("[lb]" + OPEN.substr(1), OPEN) \
			.replace("[lb]" + CLOSE.substr(1), CLOSE)
