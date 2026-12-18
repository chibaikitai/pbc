class_name FireAnnouncementScreen
extends CanvasLayer
## Screen 12 (#13): the building's nearby-fire announcement, shown as subtitles at the bottom
## of the screen. The 3D view stays visible so the player sees the window glow red.
## It only reports that the announcement ended; ScreenFlow decides what comes next.
## The recorded Japanese audio is not added yet (TODO: AudioStreamPlayer started from the
## Continue key of the previous screen, a user gesture, for WebGL).

signal finished

## Text keys of the subtitles, in the order they are shown (docs/content/fire_announcement.md).
const LINE_KEYS: Array[String] = [
	"screen.fire_announcement.1",
	"screen.fire_announcement.2",
	"screen.fire_announcement.3",
	"screen.fire_announcement.4",
	"screen.fire_announcement.5",
	"screen.fire_announcement.6",
]
## Seconds each subtitle stays on screen (about 3 s per line, long enough to read).
const LINE_SECONDS: float = 3.0

@onready var subtitle_label: Label = %SubtitleLabel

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


func start() -> void:
	_playing = true
	visible = true
	set_process(true)
	_show_line(0)


func _process(delta: float) -> void:
	advance(delta)


## Moves the announcement on by `delta` seconds. Public so a test can drive it without frames.
func advance(delta: float) -> void:
	if not _playing:
		return
	_time_left -= delta
	if _time_left > 0.0:
		return
	if _line_index + 1 < LINE_KEYS.size():
		_show_line(_line_index + 1)
	else:
		_end()


func _show_line(index: int) -> void:
	_line_index = index
	_time_left = LINE_SECONDS
	subtitle_label.text = GameText.get_text(LINE_KEYS[index])


func _end() -> void:
	_playing = false
	_line_index = -1
	visible = false
	set_process(false)
	finished.emit()
