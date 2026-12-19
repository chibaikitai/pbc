class_name TimeRewindScreen
extends CanvasLayer
## The time slip: the screen fades to black, a clock appears and its hands run backwards, then
## the screen fades back in on the room after the quake. ScreenFlow moves the player while the
## screen is black (black_reached) and goes on when it is over (finished).
## The clock is drawn in code (no image), so it needs no import and no font.

## The screen is fully black: move the player now.
signal black_reached
signal finished

const FADE_IN_SECONDS: float = 0.6
const REWIND_SECONDS: float = 3.2
const FADE_OUT_SECONDS: float = 0.8
## The clock starts at 1:00 and runs back to 0:00 (12 o'clock): one hour, one full turn of
## the minute hand.
const START_HOURS: float = 1.0
## How many hours the clock runs back.
const REWIND_HOURS: float = 1.0

class Clock extends Control:
	## Time shown, in hours (0..12 around the dial).
	var hours: float = START_HOURS:
		set(value):
			hours = value
			queue_redraw()

	func _draw() -> void:
		var unit: float = minf(size.x, size.y) * 0.5
		var center: Vector2 = size * 0.5
		var face: Color = Color("f2e6c8")
		draw_circle(center, unit, Color(0.08, 0.08, 0.1))
		draw_arc(center, unit, 0.0, TAU, 64, face, unit * 0.04, true)
		for i: int in 12:
			var angle: float = TAU * float(i) / 12.0
			var dir: Vector2 = Vector2(sin(angle), -cos(angle))
			var inner: float = 0.82 if i % 3 == 0 else 0.9
			draw_line(center + dir * unit * inner, center + dir * unit * 0.96, face, unit * (0.035 if i % 3 == 0 else 0.02), true)
		var hour_dir: Vector2 = _dir(hours / 12.0)
		var minute_dir: Vector2 = _dir(fposmod(hours, 1.0))
		draw_line(center, center + hour_dir * unit * 0.5, face, unit * 0.06, true)
		draw_line(center, center + minute_dir * unit * 0.78, face, unit * 0.04, true)
		draw_circle(center, unit * 0.05, Color("e0554a"))

	func _dir(turns: float) -> Vector2:
		var angle: float = TAU * turns
		return Vector2(sin(angle), -cos(angle))

var _root: Control
var _black: ColorRect
var _clock: Clock
var _elapsed: float = 0.0
var _playing: bool = false
var _black_sent: bool = false


func _ready() -> void:
	layer = 15
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_black = ColorRect.new()
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.color = Color(0.0, 0.0, 0.0, 0.0)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_black)
	_clock = Clock.new()
	_clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_clock.custom_minimum_size = Vector2(300, 300)
	_clock.size = Vector2(300, 300)
	_clock.position = -_clock.size * 0.5
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock.modulate.a = 0.0
	_root.add_child(_clock)
	visible = false
	set_process(false)


func is_playing() -> bool:
	return _playing


func start() -> void:
	_elapsed = 0.0
	_black_sent = false
	_playing = true
	visible = true
	set_process(true)
	_apply()


## A new run: stop at once and show nothing.
func stop() -> void:
	_playing = false
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	advance(delta)


## Moves the animation on by `delta` seconds (public so a test can drive it without frames).
func advance(delta: float) -> void:
	if not _playing:
		return
	_elapsed += delta
	_apply()
	if not _black_sent and _elapsed >= FADE_IN_SECONDS + REWIND_SECONDS:
		_black_sent = true
		black_reached.emit()
	if _elapsed >= total_seconds():
		_playing = false
		visible = false
		set_process(false)
		finished.emit()


static func total_seconds() -> float:
	return FADE_IN_SECONDS + REWIND_SECONDS + FADE_OUT_SECONDS


## The clock's time (in hours) at `seconds` into the animation: it only runs backwards.
static func hours_at(seconds: float) -> float:
	var t: float = clampf((seconds - FADE_IN_SECONDS) / REWIND_SECONDS, 0.0, 1.0)
	# Slow at first, then faster, like a clock being wound back.
	var eased: float = t * t * (3.0 - 2.0 * t)
	return START_HOURS - REWIND_HOURS * eased


## Black opacity at `seconds`: in, hold, out.
static func black_alpha_at(seconds: float) -> float:
	if seconds < FADE_IN_SECONDS:
		return seconds / FADE_IN_SECONDS
	if seconds < FADE_IN_SECONDS + REWIND_SECONDS:
		return 1.0
	return clampf(1.0 - (seconds - FADE_IN_SECONDS - REWIND_SECONDS) / FADE_OUT_SECONDS, 0.0, 1.0)


func _apply() -> void:
	if _black == null:
		return
	var alpha: float = black_alpha_at(_elapsed)
	_black.color.a = alpha
	_clock.modulate.a = alpha
	_clock.hours = hours_at(_elapsed)
