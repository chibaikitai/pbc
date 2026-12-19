class_name FireAnnouncementScreen
extends CanvasLayer
## Screen 12 (#13): the building's nearby-fire announcement, shown as subtitles at the bottom
## of the screen. The 3D view stays visible so the player sees the window glow red.
## It only reports that the announcement ended; ScreenFlow decides what comes next.
## Audio (#96): line 1 is the fire bell, lines 2-6 are the spoken Japanese announcement
## (docs/content/fire_announcement.md, made by docs/tools/gen_fire_announcement.py). Each
## subtitle stays up while its clip plays. ScreenFlow starts the screen right after the player
## closes the phone alert with a key (Screen 11), or with F10, so the web build's audio is
## already unlocked by a user gesture. A missing clip only leaves that line silent.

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
## Audio clip of each line, same order as LINE_KEYS: the alarm, then the Japanese voice.
const CLIP_PATHS: Array[String] = [
	"res://assets/audio/fire/alarm.wav",
	"res://assets/audio/fire/line_2.wav",
	"res://assets/audio/fire/line_3.wav",
	"res://assets/audio/fire/line_4.wav",
	"res://assets/audio/fire/line_5.wav",
	"res://assets/audio/fire/line_6.wav",
]
## Shortest time a subtitle stays on screen (long enough to read), also used for a line whose
## clip is missing.
const LINE_SECONDS: float = 3.0
## Pause after a clip ends before the next line starts.
const LINE_GAP: float = 0.4

@onready var subtitle_label: Label = %SubtitleLabel
@onready var line_player: AudioStreamPlayer = %LinePlayer

## Loaded clip of each line (null when the file is missing). Public so a test can swap one.
var clips: Array[AudioStream] = []

var _line_index: int = -1
var _time_left: float = 0.0
var _playing: bool = false


func _ready() -> void:
	visible = false
	set_process(false)
	clips.clear()
	for path: String in CLIP_PATHS:
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		clips.append(stream)


## Seconds line `index` stays on screen: its clip's length plus LINE_GAP, at least LINE_SECONDS.
func line_seconds(index: int) -> float:
	var stream: AudioStream = clips[index] if index >= 0 and index < clips.size() else null
	if stream == null:
		return LINE_SECONDS
	return maxf(LINE_SECONDS, stream.get_length() + LINE_GAP)


func is_playing() -> bool:
	return _playing


## Index of the subtitle on screen, or -1 when nothing is playing.
func current_line() -> int:
	return _line_index


func start() -> void:
	# Shown again (new run): the old announcement and its audio stop first.
	line_player.stop()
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


## Ends the announcement at once without `finished` (new run, scene change). Stops the audio.
func stop() -> void:
	if not _playing:
		return
	_close()


func _show_line(index: int) -> void:
	_line_index = index
	_time_left = line_seconds(index)
	subtitle_label.text = GameText.get_text(LINE_KEYS[index])
	line_player.stop()
	line_player.stream = clips[index] if index < clips.size() else null
	if line_player.stream != null and line_player.is_inside_tree():
		line_player.play()


func _end() -> void:
	_close()
	finished.emit()


func _close() -> void:
	_playing = false
	_line_index = -1
	visible = false
	set_process(false)
	line_player.stop()
	line_player.stream = null
