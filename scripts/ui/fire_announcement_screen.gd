class_name FireAnnouncementScreen
extends CanvasLayer
## Screen 12 (#13): "It looks like there is a fire nearby..." shown at the bottom of the screen
## after the view has turned to the window and the red glow has started. The 3D view stays
## visible so the player sees the glow. There is no building announcement (team decision:
## "follow instructions" contradicts the player's own choices, and a nearby fire would not
## trigger one). It only reports that the text is done; ScreenFlow decides what comes next.

signal finished

## Text keys shown in order. One line now; the list keeps the screen easy to extend.
const LINE_KEYS: Array[String] = [
	"screen.fire_notice",
]
## Seconds each line stays on screen.
const LINE_SECONDS: float = 3.5

@onready var subtitle_label: KeywordLabel = %SubtitleLabel

var _keys: Array[String] = LINE_KEYS
var _line_index: int = -1
var _time_left: float = 0.0
var _playing: bool = false


func _ready() -> void:
	visible = false
	set_process(false)


func is_playing() -> bool:
	return _playing


## Index of the subtitle on screen, or -1 when nothing is playing.
func current_line() -> int:
	return _line_index


## Shows `keys` one after another (the Screen 12 line by default).
func start(keys: Array[String] = LINE_KEYS) -> void:
	_keys = keys
	_playing = true
	visible = true
	set_process(true)
	_show_line(0)


## Hides the subtitle at once without `finished` (the sleepy line when the quake starts).
func stop() -> void:
	_playing = false
	_line_index = -1
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Moves the announcement on by `delta` seconds. Public so a test can drive it without frames.
func advance(delta: float) -> void:
	if not _playing:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	if _line_index + 1 < _keys.size():
		_show_line(_line_index + 1)
	else:
		_end()


func _show_line(index: int) -> void:
	_line_index = index
	_time_left = LINE_SECONDS
	subtitle_label.set_marked_text(GameText.get_marked(_keys[index]))


func _end() -> void:
	_playing = false
	_line_index = -1
	visible = false
	set_process(false)
	finished.emit()
