extends Control
## Decoration for the title screen (#2): a seismograph trace that scrolls slowly.
## Drawn with draw_polyline in the Control's own size (no textures, no shaders: WebGL-safe).
## Purely visual: it ignores the mouse and reads no game state.

@export var line_color: Color = Color(1.0, 0.72, 0.2, 0.85)
@export var baseline_color: Color = Color(1.0, 1.0, 1.0, 0.12)
@export var line_width: float = 2.0
## Horizontal scroll speed of the trace (trace widths per second).
@export var scroll_speed: float = 0.04
## Number of line segments across the width.
@export var segments: int = 360

var _offset: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_offset = fposmod(_offset + delta * scroll_speed, 1.0)
	queue_redraw()


func _draw() -> void:
	var mid: float = size.y * 0.5
	draw_line(Vector2(0.0, mid), Vector2(size.x, mid), baseline_color, 1.0)
	var points: PackedVector2Array = []
	for i: int in segments + 1:
		var t: float = float(i) / float(segments)
		points.append(Vector2(t * size.x, mid - amplitude_at(fposmod(t + _offset, 1.0)) * mid * 0.9))
	draw_polyline(points, line_color, line_width, true)


## The trace height (-1..1) at position t (0..1) of one repeating cycle:
## a quiet line, a sudden burst, then shaking that dies away.
static func amplitude_at(t: float) -> float:
	const BURST_START: float = 0.3
	var noise: float = sin(t * 170.0) * 0.04 + sin(t * 410.0) * 0.03
	if t < BURST_START:
		return noise
	var since: float = (t - BURST_START) / (1.0 - BURST_START)
	var envelope: float = minf(since * 18.0, 1.0) * exp(-since * 3.5)
	var wave: float = sin(t * 230.0) * 0.65 + sin(t * 520.0 + 1.3) * 0.35
	return clampf(noise + wave * envelope, -1.0, 1.0)
