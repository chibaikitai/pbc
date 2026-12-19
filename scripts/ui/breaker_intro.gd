class_name BreakerIntro
extends Control
## The overview shown before the breaker mini-game (Screen 16) starts: three illustrated steps
## (follow the power, flip a switch, cut every route) and a looping demo on a small board with two
## routes between the FEED and the APARTMENT. Drawn in code with the minigame's own colours, so no
## image files are needed. It only reports `start_pressed` or `cancelled`; BreakerPuzzle decides what
## happens next. The demo timeline is pure static functions (tested in tests/test_breaker_intro.gd).

signal start_pressed
signal cancelled

const CREAM: Color = Color("fff0d0")
const BRASS: Color = Color(0.3, 0.32, 0.36)
const PANEL: Color = Color(0.085, 0.09, 0.11)
const ACCENT: Color = Color(1.0, 0.72, 0.2)
const GREEN: Color = Color(0.45, 0.9, 0.5)
const DEMO_SECONDS: float = 11.0
## The demo flips switch 0 (top route) and then switch 3 (bottom route): [time, cell].
const DEMO_FLIPS: Array[Vector2] = [Vector2(2.4, 0.0), Vector2(5.2, 3.0)]
## Seconds the cursor takes to glide to a switch before each flip, and to leave afterwards.
const GLIDE_SECONDS: float = 1.1
const LEAVE_AT: float = 7.2
const CLICK_SECONDS: float = 0.3
## Segments of the demo's POWER bar.
const BAR_SEGMENTS: int = 6

var elapsed: float = 0.0
var _start_rect: Rect2 = Rect2()


func _ready() -> void:
	visible = false
	set_process(false)


func open() -> void:
	elapsed = 0.0
	visible = true
	set_process(true)
	queue_redraw()


func close() -> void:
	visible = false
	set_process(false)


func start() -> void:
	close()
	start_pressed.emit()


func cancel() -> void:
	close()
	cancelled.emit()


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE or key.keycode == KEY_BACKSPACE:
				cancel()
			elif key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER or key.keycode == KEY_SPACE:
				start()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT \
				and _start_rect.has_point(button.position - global_position):
			start()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()


# --- Demo timeline (pure) --------------------------------------------------------------------


## True if demo switch `cell` (0 top-left, 1 top-right, 2 bottom-left, 3 bottom-right) is flipped OFF at `t`.
static func switch_off(t: float, cell: int) -> bool:
	var m: float = fposmod(t, DEMO_SECONDS)
	for flip: Vector2 in DEMO_FLIPS:
		if int(flip.y) == cell and m >= flip.x:
			return true
	return false


## The top (switches 0 and 1) or bottom (2 and 3) route carries power while both its switches are on.
static func route_live(t: float, top: bool) -> bool:
	return not switch_off(t, 0 if top else 2) and not switch_off(t, 1 if top else 3)


static func house_powered(t: float) -> bool:
	return route_live(t, true) or route_live(t, false)


## How many flips have been made at `t` (the demo's POWER bar drains one segment per flip).
static func flips_made(t: float) -> int:
	var m: float = fposmod(t, DEMO_SECONDS)
	var count: int = 0
	for flip: Vector2 in DEMO_FLIPS:
		if m >= flip.x:
			count += 1
	return count


## True for CLICK_SECONDS after each flip (the cursor's click ripple).
static func clicking(t: float) -> bool:
	var m: float = fposmod(t, DEMO_SECONDS)
	for flip: Vector2 in DEMO_FLIPS:
		if m >= flip.x and m < flip.x + CLICK_SECONDS:
			return true
	return false


## Where the demo cursor is at `t`: a switch cell (0..3) while at one, -1 while resting or gliding
## to one. `glide` is 0..1 along the way from the previous spot to the next switch.
static func cursor_target(t: float) -> int:
	var m: float = fposmod(t, DEMO_SECONDS)
	for flip: Vector2 in DEMO_FLIPS:
		if m >= flip.x - GLIDE_SECONDS and m < flip.x + 0.8:
			return int(flip.y)
	return -1


# --- Drawing ---------------------------------------------------------------------------------


func _draw() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font
	var s: float = minf(size.x / 1152.0, size.y / 648.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.05, 0.065, 1.0))
	draw_rect(Rect2(size.x * 0.035, size.y * 0.045, size.x * 0.66, size.y * 0.075), Color(1.0, 0.72, 0.2, 0.9))
	_text(font, GameText.get_text("screen.breaker.intro.title"), Vector2(size.x * 0.052, size.y * 0.098), 30.0 * s, Color("202b32"))
	_text(font, GameText.get_text("screen.breaker.intro.goal"), Vector2(size.x * 0.05, size.y * 0.165), 18.0 * s, CREAM)
	var card_w: float = size.x * 0.285
	for i: int in 3:
		_draw_step_card(font, s, Rect2(size.x * (0.05 + float(i) * 0.3), size.y * 0.21, card_w, size.y * 0.33), i)
	_draw_demo(font, s, Rect2(size.x * 0.05, size.y * 0.58, size.x * 0.62, size.y * 0.36))
	_start_rect = Rect2(size.x * 0.72, size.y * 0.70, size.x * 0.23, size.y * 0.14)
	var pulse: float = 0.5 + 0.5 * sin(elapsed * 4.0)
	draw_rect(_start_rect.grow(4.0 * s + pulse * 3.0 * s), Color(ACCENT, 0.25))
	draw_rect(_start_rect, Color(0.85, 0.55, 0.1))
	draw_rect(_start_rect, ACCENT, false, 3.0 * s)
	_text(font, GameText.get_text("screen.breaker.intro.start"), Vector2(_start_rect.position.x, _start_rect.position.y + _start_rect.size.y * 0.62), 38.0 * s, Color("2a1a05"), _start_rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(font, GameText.get_text("screen.breaker.intro.start_hint"), Vector2(_start_rect.position.x, _start_rect.end.y + 26.0 * s), 15.0 * s, CREAM, _start_rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(font, GameText.get_text("screen.gas.back"), Vector2(size.x * 0.04, size.y * 0.975), 15.0 * s, CREAM)


func _text(font: Font, text: String, pos: Vector2, font_size: float, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, text, align, width, maxi(9, int(font_size)), color)


func _draw_step_card(font: Font, s: float, card: Rect2, index: int) -> void:
	draw_rect(card, PANEL)
	draw_rect(card, BRASS, false, 2.0 * s)
	var mid: Vector2 = card.position + Vector2(card.size.x * 0.5, card.size.y * 0.38)
	var unit: float = card.size.y * 0.14
	var wave: float = 0.5 + 0.5 * sin(elapsed * 2.4)
	match index:
		0:
			# FEED -> wire with moving pulses -> lit apartment.
			var a: Vector2 = mid + Vector2(-unit * 3.0, 0.0)
			var b: Vector2 = mid + Vector2(unit * 2.2, 0.0)
			_draw_feed(a, unit, s)
			draw_line(a + Vector2(unit * 0.9, 0.0), b, BreakerPuzzle.WIRE_LIVE, 5.0 * s, true)
			for n: int in 5:
				var f: float = fposmod(float(n) / 5.0 + elapsed * 0.6, 1.0)
				draw_circle((a + Vector2(unit * 0.9, 0.0)).lerp(b, f), 3.5 * s, BreakerPuzzle.PULSE)
			_draw_house(b + Vector2(unit * 0.2, -unit * 1.0), unit * 2.0, true)
		1:
			# A switch plate flipping ON -> OFF with a click, and the bar losing a segment.
			var off: bool = fposmod(elapsed, 3.0) > 1.5
			var plate: Rect2 = Rect2(mid + Vector2(-unit * 1.0, -unit * 1.2), Vector2(unit * 2.0, unit * 2.0))
			draw_rect(plate, BreakerPuzzle.PLATE_OFF if off else BreakerPuzzle.PLATE_LIVE)
			draw_rect(plate, BreakerPuzzle.CURSOR_COLOR, false, 3.0 * s)
			_text(font, GameText.get_text("screen.breaker.off" if off else "screen.breaker.on"), plate.position + Vector2(0.0, plate.size.y * 0.62), 20.0 * s, CREAM if off else Color("202b32"), plate.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			_draw_cursor(plate.get_center() + Vector2(unit * 0.5, unit * 0.4), s, absf(fposmod(elapsed, 3.0) - 1.5) < 0.25 or fposmod(elapsed, 3.0) < 0.2)
			_draw_bar(Vector2(plate.end.x + unit * 1.0, plate.position.y + unit * 0.2), unit * 1.9, 5 if off else 6, 6, s)
		_:
			# Both routes cut: the apartment goes dark and the tick shows.
			var lit: bool = fposmod(elapsed, 3.0) < 1.2
			_draw_house(mid + Vector2(-unit * 1.0, -unit * 1.3), unit * 2.2, lit)
			if not lit:
				draw_circle(mid + Vector2(unit * 2.0, -unit * 1.1), unit * 0.7 + 2.0 * s * wave, GREEN)
				draw_line(mid + Vector2(unit * 1.65, -unit * 1.1), mid + Vector2(unit * 1.95, -unit * 0.8), Color("0d2a22"), 3.0 * s)
				draw_line(mid + Vector2(unit * 1.95, -unit * 0.8), mid + Vector2(unit * 2.4, -unit * 1.4), Color("0d2a22"), 3.0 * s)
			_text(font, GameText.get_text("screen.breaker.success_title"), mid + Vector2(-unit * 3.0, unit * 1.45), 20.0 * s, GREEN if not lit else CREAM, unit * 6.0, HORIZONTAL_ALIGNMENT_CENTER)
	var key: String = "screen.breaker.intro.step_%d" % (index + 1)
	_text(font, GameText.get_text(key + "_title"), card.position + Vector2(card.size.x * 0.06, card.size.y * 0.76), 24.0 * s, GREEN if index == 2 else Color("f6c99e"))
	draw_multiline_string(font, card.position + Vector2(card.size.x * 0.06, card.size.y * 0.86), GameText.get_text(key + "_body"), HORIZONTAL_ALIGNMENT_LEFT, card.size.x * 0.88, maxi(9, int(13.0 * s)), 2, CREAM)


func _draw_feed(at: Vector2, unit: float, s: float) -> void:
	var box: Rect2 = Rect2(at + Vector2(-unit * 0.9, -unit * 0.9), Vector2(unit * 1.8, unit * 1.8))
	draw_rect(box, Color(0.16, 0.12, 0.06))
	draw_rect(box, BreakerPuzzle.WIRE_LIVE, false, 2.0 * s)
	draw_string(ThemeDB.fallback_font, box.position + Vector2(0.0, box.size.y * 0.66), GameText.get_text("screen.breaker.feed_label"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, maxi(8, int(unit * 0.55)), BreakerPuzzle.WIRE_LIVE)


func _draw_house(at: Vector2, width: float, lit: bool) -> void:
	var body: Rect2 = Rect2(at + Vector2(0.0, width * 0.35), Vector2(width, width * 0.65))
	draw_rect(body, Color(0.2, 0.21, 0.25))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-width * 0.08, width * 0.38), at + Vector2(width * 0.5, 0.0), at + Vector2(width * 1.08, width * 0.38)]), Color(0.32, 0.2, 0.18))
	var window: Rect2 = Rect2(body.position + Vector2(width * 0.3, width * 0.14), Vector2(width * 0.4, width * 0.3))
	draw_rect(window, BreakerPuzzle.WINDOW_LIT if lit else BreakerPuzzle.WINDOW_DARK)
	if lit:
		draw_rect(window.grow(width * 0.05), Color(1.0, 0.82, 0.4, 0.2))


func _draw_bar(at: Vector2, height: float, left: int, total: int, s: float) -> void:
	var seg: float = height / float(total)
	for i: int in total:
		var rect: Rect2 = Rect2(at + Vector2(0.0, height - float(i + 1) * seg + 1.0), Vector2(seg * 1.4, seg - 2.0))
		draw_rect(rect, ACCENT if i < left else Color(0.2, 0.2, 0.24))


func _draw_cursor(tip: Vector2, s: float, pressed: bool) -> void:
	var k: float = 1.0 * s
	var pts: PackedVector2Array = PackedVector2Array([
		tip, tip + Vector2(0.0, 22.0) * k, tip + Vector2(5.0, 17.0) * k, tip + Vector2(9.0, 26.0) * k,
		tip + Vector2(13.0, 24.5) * k, tip + Vector2(9.0, 16.0) * k, tip + Vector2(16.0, 16.0) * k])
	draw_colored_polygon(pts, Color("ffe9a8") if pressed else Color.WHITE)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("19353c"), 2.0 * s)
	if pressed:
		draw_arc(tip, 12.0 * k, 0.0, TAU, 20, Color(1.0, 0.9, 0.5, 0.85), 2.0 * s, true)


## Centre of demo switch `cell` inside `panel`.
static func plate_center(panel: Rect2, cell: int) -> Vector2:
	var col: int = cell % 2
	var row: int = cell / 2
	return panel.position + Vector2(panel.size.x * (0.36 + 0.2 * float(col)), panel.size.y * (0.38 + 0.36 * float(row)))


func _draw_demo(font: Font, s: float, panel: Rect2) -> void:
	draw_rect(panel, PANEL)
	draw_rect(panel, BRASS, false, 2.0 * s)
	_text(font, GameText.get_text("screen.breaker.intro.demo_label"), panel.position + Vector2(panel.size.x * 0.03, panel.size.y * 0.13), 16.0 * s, Color("f6c99e"))
	var t: float = elapsed
	var unit: float = panel.size.y * 0.1
	var feed_at: Vector2 = panel.position + Vector2(panel.size.x * 0.1, panel.size.y * 0.56)
	var house_at: Vector2 = panel.position + Vector2(panel.size.x * 0.73, panel.size.y * 0.3)
	_draw_feed(feed_at, unit * 1.4, s)
	var house_w: float = unit * 4.2
	_draw_house(house_at, house_w, house_powered(t))
	var in_pt: Vector2 = house_at + Vector2(-unit * 0.4, house_w * 0.68)
	var split_x: float = panel.position.x + panel.size.x * 0.22
	for r: int in 2:
		var top: bool = r == 0
		var row_y: float = plate_center(panel, 0 if top else 2).y
		var pts: PackedVector2Array = PackedVector2Array([
			feed_at + Vector2(unit * 1.3, 0.0), Vector2(split_x, feed_at.y), Vector2(split_x, row_y),
			Vector2(in_pt.x - unit * 1.0, row_y), Vector2(in_pt.x - unit * 1.0, in_pt.y), in_pt])
		var live: bool = route_live(t, top)
		draw_polyline(pts, BreakerPuzzle.WIRE_LIVE if live else BreakerPuzzle.WIRE_DEAD, 5.0 * s, true)
		if live:
			_draw_pulses(pts, s)
	for cell: int in 4:
		var c: Vector2 = plate_center(panel, cell)
		var plate: Rect2 = Rect2(c - Vector2(unit * 1.0, unit * 1.0), Vector2(unit * 2.0, unit * 2.0))
		var off: bool = switch_off(t, cell)
		draw_rect(plate, BreakerPuzzle.PLATE_OFF if off else BreakerPuzzle.PLATE_LIVE)
		draw_rect(plate, BreakerPuzzle.CURSOR_COLOR if cursor_target(t) == cell else BreakerPuzzle.PANEL_EDGE, false, 2.5 * s)
		_text(font, GameText.get_text("screen.breaker.off" if off else "screen.breaker.on"), plate.position + Vector2(0.0, plate.size.y * 0.64), 14.0 * s, CREAM if off else Color("202b32"), plate.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# The POWER bar loses a segment per flip.
	_text(font, GameText.get_text("screen.breaker.bar_label"), panel.position + Vector2(panel.size.x * 0.91, panel.size.y * 0.2), 12.0 * s, CREAM)
	_draw_bar(panel.position + Vector2(panel.size.x * 0.915, panel.size.y * 0.26), panel.size.y * 0.5, BAR_SEGMENTS - flips_made(t), BAR_SEGMENTS, s)
	# Status line under the board.
	var status: String = "screen.breaker.success_title" if not house_powered(t) else ("screen.breaker.intro.demo_still" if flips_made(t) > 0 else "screen.breaker.intro.demo_live")
	_text(font, GameText.get_text(status), panel.position + Vector2(panel.size.x * 0.03, panel.size.y * 0.93), 17.0 * s, GREEN if not house_powered(t) else ACCENT)
	# The cursor glides to each switch, clicks, and leaves at the end.
	var rest: Vector2 = panel.position + Vector2(panel.size.x * 0.62, panel.size.y * 0.9)
	var m: float = fposmod(t, DEMO_SECONDS)
	var cursor: Vector2 = rest
	var target: int = cursor_target(t)
	if target >= 0:
		var flip_time: float = 0.0
		for flip: Vector2 in DEMO_FLIPS:
			if int(flip.y) == target:
				flip_time = flip.x
		var from_pos: Vector2 = rest if target == int(DEMO_FLIPS[0].y) else plate_center(panel, int(DEMO_FLIPS[0].y))
		var f: float = clampf(1.0 - (flip_time - m) / GLIDE_SECONDS, 0.0, 1.0)
		cursor = from_pos.lerp(plate_center(panel, target) + Vector2(unit * 0.4, unit * 0.3), f * f * (3.0 - 2.0 * f))
	elif m >= DEMO_FLIPS[DEMO_FLIPS.size() - 1].x + 0.8 and m < LEAVE_AT:
		cursor = plate_center(panel, int(DEMO_FLIPS[DEMO_FLIPS.size() - 1].y)) + Vector2(unit * 0.4, unit * 0.3)
	_draw_cursor(cursor, s, clicking(t))


## Pulses moving along a polyline from its first point to its last.
func _draw_pulses(pts: PackedVector2Array, s: float) -> void:
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	for n: int in 7:
		var d: float = fposmod(float(n) / 7.0 + elapsed * 0.45, 1.0) * total
		var acc: float = 0.0
		for i: int in range(pts.size() - 1):
			var seg: float = pts[i].distance_to(pts[i + 1])
			if d <= acc + seg:
				draw_circle(pts[i].lerp(pts[i + 1], (d - acc) / maxf(seg, 0.001)), 3.5 * s, BreakerPuzzle.PULSE)
				break
			acc += seg
