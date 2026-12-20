class_name GasValveIntro
extends Control
## The overview shown before the gas valve mini-game (Screen 15) starts: three illustrated steps
## (grab, turn clockwise, close at 100%) and a looping demo of the valve being closed. Everything is drawn in
## code with the minigame's own look, so it needs no image files. It only reports `start_pressed`
## or `cancelled`; GasValvePuzzle decides what happens next. Pure helpers are static and tested.

signal start_pressed
signal cancelled

const CREAM: Color = Color("fff0d0")
const GREEN: Color = Color("68e6a4")
const BRASS: Color = Color("b89a75")
const PANEL: Color = Color("1a3238")
## Seconds one run of the demo takes before it starts over.
const DEMO_SECONDS: float = 9.0
## The demo shows two full clockwise turns.
const DEMO_FROM: float = -2.2
const DEMO_TRAVEL: float = TAU * 2.0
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
	return DEMO_FROM + DEMO_TRAVEL * spin_amount(t)


## True from the moment the demo dial locks until the loop restarts.
static func demo_locked(t: float) -> bool:
	return fposmod(t, DEMO_SECONDS) >= DEMO_LOCK_AT


## True while the demo's mouse button is held down (from the press until the lock).
static func demo_pressed(t: float) -> bool:
	var m: float = fposmod(t, DEMO_SECONDS)
	return m >= DEMO_PRESS_AT and m < DEMO_LOCK_AT


## The percent the demo dial shows at `t` (the real minigame's formula; 100 once locked).
static func demo_percent(t: float) -> int:
	return GasValveRules.percent(spin_amount(t))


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
			draw_wheel(self, center, radius, 0.5, false, true)
			_draw_cursor(center + Vector2.from_angle(0.5) * radius * 0.8 + Vector2(0.0, -4.0 * s * wave), s, true)
		1:
			var angle: float = elapsed * 2.5
			draw_wheel(self, center, radius, angle, false, true)
			draw_clockwise_arrow(self, center, radius * 1.13, CREAM)
			_draw_cursor(center + Vector2.from_angle(angle) * radius * 0.8, s, true)
		_:
			draw_wheel(self, center, radius, 0.5, true, false)
			_text(font, "100%", Vector2(card.position.x + card.size.x * 0.72, center.y + 10.0 * s), 28.0 * s, GREEN)
	var key: String = "screen.gas.intro.step_%d" % (index + 1)
	_text(font, GameText.get_text(key + "_title"), card.position + Vector2(card.size.x * 0.06, card.size.y * 0.76), 24.0 * s, GREEN if index == 2 else Color("f6c99e"))
	draw_multiline_string(font, card.position + Vector2(card.size.x * 0.06, card.size.y * 0.86), GameText.get_text(key + "_body"), HORIZONTAL_ALIGNMENT_LEFT, card.size.x * 0.88, maxi(9, int(13.0 * s)), 2, CREAM)


## Shared wheel art keeps the tutorial illustrations consistent with the playable valve.
static func draw_wheel(canvas: CanvasItem, center: Vector2, radius: float, angle: float, closed: bool, highlighted: bool) -> void:
	var metal: Color = GREEN if closed else Color("c9a575")
	canvas.draw_circle(center, radius, Color("17272e"), true, -1.0, true)
	if highlighted or closed:
		canvas.draw_arc(center, radius * 0.93, 0.0, TAU, 96, Color(metal, 0.38), radius * 0.13, true)
	for spoke: int in 5:
		var direction: Vector2 = Vector2.from_angle(angle + TAU * float(spoke) / 5.0)
		canvas.draw_line(center, center + direction * radius * 0.81, metal.darkened(0.33), radius * 0.14, true)
		canvas.draw_line(center, center + direction * radius * 0.81, metal, radius * 0.045, true)
	canvas.draw_arc(center, radius * 0.80, 0.0, TAU, 96, metal.darkened(0.30), radius * 0.18, true)
	canvas.draw_arc(center, radius * 0.84, 0.0, TAU, 96, metal, radius * 0.07, true)
	var mark: Vector2 = Vector2.from_angle(angle)
	canvas.draw_line(center + mark * radius * 0.71, center + mark * radius * 0.89, CREAM, radius * 0.07, true)
	canvas.draw_circle(center, radius * 0.19, Color("253b3e"), true, -1.0, true)
	canvas.draw_circle(center, radius * 0.11, metal, true, -1.0, true)


static func draw_clockwise_arrow(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var end_angle: float = 0.35
	var tip: Vector2 = center + Vector2.from_angle(end_angle) * radius
	var forward: Vector2 = Vector2.from_angle(end_angle + PI * 0.5)
	var side: Vector2 = Vector2.from_angle(end_angle) * radius * 0.105
	var base: Vector2 = tip - forward * radius * 0.20
	canvas.draw_arc(center, radius, -1.25, end_angle - 0.10, 48, color, radius * 0.055, true)
	canvas.draw_colored_polygon(PackedVector2Array([tip, base - side, base + side]), color)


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
	draw_wheel(self, center, radius, angle, locked, demo_pressed(t))
	if not locked:
		draw_clockwise_arrow(self, center, radius * 1.12, CREAM)
	# The cursor: glides to the wheel rim, presses, follows the dial, lets go at the lock.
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
	# Gas flow fades as the valve closes.
	var gauge: Rect2 = Rect2(panel.position + Vector2(panel.size.x * 0.80, panel.size.y * 0.2), Vector2(panel.size.x * 0.07, panel.size.y * 0.62))
	var gas: float = 1.0 - spin_amount(t)
	draw_rect(gauge.grow(3.0 * s), Color("b88158"))
	draw_rect(gauge, Color("122429"))
	draw_rect(Rect2(gauge.position + Vector2(0.0, gauge.size.y * (1.0 - gas)), Vector2(gauge.size.x, gauge.size.y * gas)), Color("c7b88c"))
	_text(font, GameText.get_text("screen.gas.flow_label"), Vector2(gauge.position.x - 8.0 * s, gauge.position.y - 8.0 * s), 12.0 * s, CREAM)
