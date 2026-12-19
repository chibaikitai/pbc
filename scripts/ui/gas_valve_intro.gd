class_name GasValveIntro
extends Control
## The overview shown before the gas valve mini-game (Screen 15) starts: three illustrated steps
## (grab, spin, lock at 100%) and a looping demo of the valve being closed. Everything is drawn in
## code with the minigame's own look, so it needs no image files. It only reports `start_pressed`
## or `cancelled`; GasValvePuzzle decides what happens next. Pure helpers are static and tested.

signal start_pressed
signal cancelled

const CREAM: Color = Color("fff0d0")
const GREEN: Color = Color("68e6a4")
const BRASS: Color = Color("b89a75")
const PANEL: Color = Color("1a3238")
const RING_COLORS: Array[Color] = [Color("c0a47b"), Color("a8a9a1"), Color("ba9575")]
## Seconds one run of the demo takes before it starts over.
const DEMO_SECONDS: float = 9.0
## The demo spins the outer ring from this angle to this angle (radians).
const DEMO_FROM: float = -2.2
const DEMO_TO: float = 0.6
## Seconds into the demo: cursor arrives, presses, spins until DEMO_SPIN_END, then the dial locks.
const DEMO_PRESS_AT: float = 1.6
const DEMO_SPIN_START: float = 2.0
const DEMO_SPIN_END: float = 5.0
const DEMO_LOCK_AT: float = 5.3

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
			if key.keycode == KEY_ESCAPE:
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


# --- Demo timeline (pure) --------------------------------------------------------------------


## 0 .. 1 progress of the demo spin at `t` seconds into the loop (eased), 0 before and 1 after.
static func spin_amount(t: float) -> float:
	var x: float = clampf((fposmod(t, DEMO_SECONDS) - DEMO_SPIN_START) / (DEMO_SPIN_END - DEMO_SPIN_START), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## The demo dial's angle at `t`.
static func demo_angle(t: float) -> float:
	return lerpf(DEMO_FROM, DEMO_TO, spin_amount(t))


## True from the moment the demo dial locks until the loop restarts.
static func demo_locked(t: float) -> bool:
	return fposmod(t, DEMO_SECONDS) >= DEMO_LOCK_AT


## True while the demo's mouse button is held down (from the press until the lock).
static func demo_pressed(t: float) -> bool:
	var m: float = fposmod(t, DEMO_SECONDS)
	return m >= DEMO_PRESS_AT and m < DEMO_LOCK_AT


## The percent the demo dial shows at `t` (the real minigame's formula; 100 once locked).
static func demo_percent(t: float) -> int:
	if demo_locked(t):
		return 100
	return GasValveRules.percent(demo_angle(t), DEMO_TO)


# --- Drawing ---------------------------------------------------------------------------------


func _draw() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font
	var s: float = minf(size.x / 1152.0, size.y / 648.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.075, 0.10, 1.0))
	draw_rect(Rect2(size.x * 0.035, size.y * 0.045, size.x * 0.62, size.y * 0.075), BRASS)
	_text(font, GameText.get_text("screen.gas.intro.title"), Vector2(size.x * 0.052, size.y * 0.098), 30.0 * s, Color("202b32"))
	_text(font, GameText.get_text("screen.gas.intro.goal"), Vector2(size.x * 0.05, size.y * 0.165), 18.0 * s, CREAM)
	# Three step cards.
	var card_w: float = size.x * 0.285
	for i: int in 3:
		var card: Rect2 = Rect2(size.x * (0.05 + float(i) * 0.3), size.y * 0.21, card_w, size.y * 0.33)
		_draw_step_card(font, s, card, i)
	# Demo panel.
	_draw_demo(font, s, Rect2(size.x * 0.05, size.y * 0.58, size.x * 0.62, size.y * 0.36))
	# Start button (pulses) and back hint.
	_start_rect = Rect2(size.x * 0.72, size.y * 0.70, size.x * 0.23, size.y * 0.14)
	var pulse: float = 0.5 + 0.5 * sin(elapsed * 4.0)
	draw_rect(_start_rect.grow(4.0 * s + pulse * 3.0 * s), Color(GREEN, 0.25))
	draw_rect(_start_rect, Color("2f9d6e"))
	draw_rect(_start_rect, GREEN, false, 3.0 * s)
	_text(font, GameText.get_text("screen.gas.intro.start"), Vector2(_start_rect.position.x, _start_rect.position.y + _start_rect.size.y * 0.62), 38.0 * s, Color("0d2a22"), _start_rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(font, GameText.get_text("screen.gas.intro.start_hint"), Vector2(_start_rect.position.x, _start_rect.end.y + 26.0 * s), 15.0 * s, CREAM, _start_rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	_text(font, GameText.get_text("screen.gas.back"), Vector2(size.x * 0.04, size.y * 0.975), 15.0 * s, CREAM)


func _text(font: Font, text: String, pos: Vector2, font_size: float, color: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, pos, text, align, width, maxi(9, int(font_size)), color)


func _draw_step_card(font: Font, s: float, card: Rect2, index: int) -> void:
	draw_rect(card, PANEL)
	draw_rect(card, BRASS.darkened(0.2), false, 2.0 * s)
	var center: Vector2 = card.position + Vector2(card.size.x * 0.5, card.size.y * 0.40)
	var radius: float = card.size.y * 0.27
	# Each card loops its own little picture.
	var wave: float = 0.5 + 0.5 * sin(elapsed * 2.6 + float(index))
	match index:
		0:
			_draw_dial(center, radius, [0.5, 1.2, 2.3], [false, false, false], 0, s)
			_draw_cursor(center + Vector2.from_angle(0.5) * radius * 0.8 + Vector2(0.0, -4.0 * s * wave), s, true)
			draw_arc(center, radius * 0.8, 0.0, TAU, 48, Color(1.0, 0.95, 0.7, 0.2 + 0.3 * wave), 5.0 * s, true)
		1:
			var a: float = -1.4 + 2.2 * (0.5 + 0.5 * sin(elapsed * 1.6))
			_draw_dial(center, radius, [a, 1.2, 2.3], [false, false, false], 0, s)
			draw_arc(center, radius * 0.8 + 14.0 * s, -1.6, 1.0, 32, Color(1.0, 0.95, 0.7, 0.9), 3.0 * s, true)
			var tip: Vector2 = center + Vector2.from_angle(1.0) * (radius * 0.8 + 14.0 * s)
			var dir: Vector2 = Vector2.from_angle(1.0 + PI / 2.0)
			draw_colored_polygon(PackedVector2Array([tip + dir * 9.0 * s, tip + dir.rotated(2.6) * 9.0 * s, tip + dir.rotated(-2.6) * 9.0 * s]), Color(1.0, 0.95, 0.7))
			_draw_cursor(center + Vector2.from_angle(a) * radius * 0.8, s, true)
			_text(font, "%d%%" % int(lerpf(20.0, 92.0, 0.5 + 0.5 * sin(elapsed * 1.6))), Vector2(card.position.x + card.size.x * 0.72, center.y + 10.0 * s), 28.0 * s, CREAM)
		_:
			_draw_dial(center, radius, [0.9, 1.2, 2.3], [true, false, false], 0, s)
			draw_circle(center + Vector2(radius * 0.95, -radius * 0.85), radius * 0.2 + 2.0 * s * wave, GREEN)
			draw_line(center + Vector2(radius * 0.86, -radius * 0.85), center + Vector2(radius * 0.94, -radius * 0.77), Color("0d2a22"), 3.0 * s)
			draw_line(center + Vector2(radius * 0.94, -radius * 0.77), center + Vector2(radius * 1.06, -radius * 0.95), Color("0d2a22"), 3.0 * s)
			_text(font, "100%", Vector2(card.position.x + card.size.x * 0.72, center.y + 10.0 * s), 28.0 * s, GREEN)
	var key: String = "screen.gas.intro.step_%d" % (index + 1)
	_text(font, GameText.get_text(key + "_title"), card.position + Vector2(card.size.x * 0.06, card.size.y * 0.76), 24.0 * s, GREEN if index == 2 else Color("f6c99e"))
	draw_multiline_string(font, card.position + Vector2(card.size.x * 0.06, card.size.y * 0.86), GameText.get_text(key + "_body"), HORIZONTAL_ALIGNMENT_LEFT, card.size.x * 0.88, maxi(9, int(13.0 * s)), 2, CREAM)


## Three rings with a mark each (`angles`); `locked` rings are green. `grabbed` rings glow.
func _draw_dial(center: Vector2, radius: float, angles: Array, locked: Array, grabbed: int, s: float) -> void:
	draw_circle(center, radius * 1.08, Color("17272e"))
	draw_arc(center, radius * 1.03, 0.0, TAU, 64, Color("d59f69"), radius * 0.07, true)
	for i: int in 3:
		var r: float = radius * GasValveRules.RING_RADIUS_FRACTIONS[i]
		var color: Color = GREEN if locked[i] else RING_COLORS[i]
		draw_arc(center, r, 0.0, TAU, 64, Color("14262b"), radius * 0.2, true)
		draw_arc(center, r, 0.0, TAU, 64, color.darkened(0.3), radius * 0.15, true)
		draw_arc(center, r, 0.0, TAU, 64, color, radius * 0.05, true)
		var mark: Vector2 = Vector2.from_angle(float(angles[i]))
		draw_line(center + mark * (r - radius * 0.1), center + mark * (r + radius * 0.1), Color("fff1c7"), radius * 0.06, true)
	draw_circle(center, radius * 0.1, Color("dfbe86"))


func _draw_cursor(tip: Vector2, s: float, pressed: bool) -> void:
	var k: float = 1.0 * s
	var pts: PackedVector2Array = PackedVector2Array([
		tip, tip + Vector2(0.0, 22.0) * k, tip + Vector2(5.0, 17.0) * k, tip + Vector2(9.0, 26.0) * k,
		tip + Vector2(13.0, 24.5) * k, tip + Vector2(9.0, 16.0) * k, tip + Vector2(16.0, 16.0) * k])
	draw_colored_polygon(pts, Color.WHITE if not pressed else Color("ffe9a8"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("19353c"), 2.0 * s)
	if pressed:
		draw_arc(tip, 11.0 * k, 0.0, TAU, 20, Color(1.0, 0.9, 0.5, 0.8), 2.0 * s, true)


func _draw_demo(font: Font, s: float, panel: Rect2) -> void:
	draw_rect(panel, PANEL)
	draw_rect(panel, BRASS.darkened(0.2), false, 2.0 * s)
	_text(font, GameText.get_text("screen.gas.intro.demo_label"), panel.position + Vector2(panel.size.x * 0.03, panel.size.y * 0.14), 16.0 * s, Color("f6c99e"))
	var t: float = elapsed
	var center: Vector2 = panel.position + Vector2(panel.size.x * 0.2, panel.size.y * 0.55)
	var radius: float = panel.size.y * 0.36
	var locked: bool = demo_locked(t)
	var angle: float = demo_angle(t)
	_draw_dial(center, radius, [angle, 1.3, 2.4], [locked, false, false], 0, s)
	# The cursor: glides to the outer ring, presses, follows the dial, lets go at the lock.
	var m: float = fposmod(t, DEMO_SECONDS)
	var ring: float = radius * 0.8
	var rest: Vector2 = center + Vector2(radius * 1.9, radius * 0.7)
	var arrive: float = clampf(m / DEMO_PRESS_AT, 0.0, 1.0)
	var on_dial: Vector2 = center + Vector2.from_angle(angle) * ring
	var cursor: Vector2 = rest.lerp(on_dial, arrive * arrive * (3.0 - 2.0 * arrive))
	if locked:
		var leave: float = clampf((m - DEMO_LOCK_AT) / 0.8, 0.0, 1.0)
		cursor = on_dial.lerp(rest, leave)
	_draw_cursor(cursor, s, demo_pressed(t))
	# Percent and bar.
	var percent: int = demo_percent(t)
	var color: Color = GREEN if locked else Color("f6c99e")
	var bx: float = panel.position.x + panel.size.x * 0.43
	_text(font, "%d%%" % percent, Vector2(bx, panel.position.y + panel.size.y * 0.5), 44.0 * s, color)
	var bar: Rect2 = Rect2(bx, panel.position.y + panel.size.y * 0.62, panel.size.x * 0.22, panel.size.y * 0.08)
	draw_rect(bar, Color("10272c"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(percent) / 100.0, bar.size.y)), color)
	_text(font, GameText.get_text("screen.gas.closed_state" if locked else "screen.gas.drag_hint"), Vector2(bx, panel.position.y + panel.size.y * 0.86), 15.0 * s, Color("b6c9be"))
	# Gas gauge: the flow drops by a third when the dial locks.
	var gauge: Rect2 = Rect2(panel.position + Vector2(panel.size.x * 0.80, panel.size.y * 0.2), Vector2(panel.size.x * 0.07, panel.size.y * 0.62))
	var gas: float = GasValveRules.gas_fraction(1 if locked else 0)
	draw_rect(gauge.grow(3.0 * s), Color("b88158"))
	draw_rect(gauge, Color("122429"))
	draw_rect(Rect2(gauge.position + Vector2(0.0, gauge.size.y * (1.0 - gas)), Vector2(gauge.size.x, gauge.size.y * gas)), Color("c7b88c"))
	_text(font, GameText.get_text("screen.gas.flow_label"), Vector2(gauge.position.x - 8.0 * s, gauge.position.y - 8.0 * s), 12.0 * s, CREAM)
