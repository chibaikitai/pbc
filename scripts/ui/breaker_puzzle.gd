class_name BreakerPuzzle
extends Control
## Screen 16 (#17): turn off the breaker. A 4x4 switchboard between the power FEED and the
## APARTMENT; the player flips switches OFF until no glowing line reaches the apartment.
## The rules (routes, faulty switches, the flip budget, trips) live in BreakerGrid
## (scripts/data/breaker_grid.gd); this script only draws them and reads input.
## It never reads or writes GameState and never freezes the player: it reports the result
## with `finished`, and the flow controller (test_room.gd) updates GameState.
##
## Interface: start_puzzle() opens a fresh board (also the retry after a cancel),
## cancel_puzzle() closes it without success, finished(success) reports the end.

signal finished(success: bool)

## Seconds the success feedback stays up before the puzzle closes by itself.
const SUCCESS_SECONDS: float = 3.5
## The interact key closes the success feedback early, but not in the same instant.
const SUCCESS_SKIP_AFTER: float = 0.4
const SPARK_SECONDS: float = 0.8
const TRIP_SECONDS: float = 0.9
const START_CURSOR: Vector2i = Vector2i(0, 0)

const ACCENT: Color = Color(1.0, 0.72, 0.2)
const SUCCESS_COLOR: Color = Color(0.45, 0.9, 0.5)
const WARN_COLOR: Color = Color(1.0, 0.5, 0.3)
const TRIP_COLOR: Color = Color(1.0, 0.32, 0.25)
const PANEL_BG: Color = Color(0.085, 0.09, 0.11)
const PANEL_EDGE: Color = Color(0.3, 0.32, 0.36)
const WIRE_DEAD: Color = Color(0.25, 0.27, 0.31)
const WIRE_LIVE: Color = Color(1.0, 0.6, 0.16)
const WIRE_GLOW: Color = Color(1.0, 0.55, 0.1)
const PLATE: Color = Color(0.93, 0.93, 0.9)
const PLATE_OFF: Color = Color(0.7, 0.71, 0.7)
const PLATE_BURNT: Color = Color(0.2, 0.16, 0.14)
const LAMP_OFF: Color = Color(0.2, 0.2, 0.22)

## Grid units: switches sit at 0..3; the terminals sit just outside the corners.
const TERMINAL_OFFSET: float = 0.6
const PLATE_SIZE: float = 0.6
## The whole drawing (budget bar, grid, terminals and their labels) in grid units: it is
## scaled to fill the board, so the switchboard is the main thing on screen.
const DRAW_BOUNDS: Rect2 = Rect2(-2.0, -1.2, 7.35, 5.15)

var grid: BreakerGrid = BreakerGrid.new()
## Picks the layout each time the puzzle opens. Tests and tools can seed it.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## A layout index to use instead of a random one (-1 = random). For tests and tools.
var forced_layout: int = -1
## Column (x) and row (y) of the selected switch.
var cursor: Vector2i = START_CURSOR
var _time: float = 0.0
var _success_time: float = 0.0
var _spark_cell: int = -1
var _spark_start: float = -100.0
var _trip_start: float = -100.0
var _hint_style: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _plate_style: StyleBoxFlat

@onready var title_label: Label = %TitleLabel
@onready var instruction_label: Label = %InstructionLabel
@onready var board: Control = %Board
@onready var hint_panel: PanelContainer = %HintPanel
@onready var hint_label: Label = %HintLabel
@onready var keys_label: Label = %KeysLabel


func _ready() -> void:
	visible = false
	set_process(false)
	rng.randomize()
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_gui_input)
	board.resized.connect(board.queue_redraw)
	# A copy, so the hint colour never changes the style saved in the scene.
	_hint_style = (hint_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	hint_panel.add_theme_stylebox_override(&"panel", _hint_style)
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PANEL_BG
	_panel_style.border_color = PANEL_EDGE
	_panel_style.set_border_width_all(3)
	_panel_style.set_corner_radius_all(10)
	_plate_style = StyleBoxFlat.new()
	_plate_style.set_corner_radius_all(4)
	_plate_style.set_border_width_all(2)


func is_open() -> bool:
	return visible


func start_puzzle() -> void:
	if forced_layout >= 0:
		grid.load_layout(forced_layout)
	else:
		grid.pick_layout(rng)
	cursor = START_CURSOR
	_time = 0.0
	_success_time = 0.0
	_spark_cell = -1
	_spark_start = -100.0
	_trip_start = -100.0
	title_label.text = GameText.get_text("screen.breaker.title")
	title_label.add_theme_color_override(&"font_color", ACCENT)
	instruction_label.text = GameText.get_text("screen.breaker.instruction")
	keys_label.text = GameText.format("screen.breaker.keys", [InputLabels.for_action(&"interact")])
	_set_hint(GameText.get_text("screen.breaker.hint_start"), ACCENT)
	visible = true
	set_process(true)
	board.queue_redraw()


func cancel_puzzle() -> void:
	if not visible or grid.is_solved():
		return
	_close(false)


## The player flipped the switch at `cell` (key or click). Returns the rule result.
func flip_switch(cell: int) -> BreakerGrid.FlipResult:
	var was_burnt: bool = grid.is_burnt(cell)
	var result: BreakerGrid.FlipResult = grid.flip(cell)
	if result != BreakerGrid.FlipResult.IGNORED and grid.last_action == BreakerGrid.FlipResult.ARCED:
		_spark_cell = cell
		_spark_start = _time
	match result:
		BreakerGrid.FlipResult.SOLVED:
			_show_success()
		BreakerGrid.FlipResult.CUT:
			_set_hint(GameText.get_text("screen.breaker.hint_cut"), ACCENT)
		BreakerGrid.FlipResult.RESTORED:
			_set_hint(GameText.get_text("screen.breaker.hint_restored"), ACCENT)
		BreakerGrid.FlipResult.ARCED:
			_set_hint(GameText.get_text("screen.breaker.hint_arced"), WARN_COLOR)
		BreakerGrid.FlipResult.TRIPPED:
			_trip_start = _time
			_set_hint(GameText.get_text("screen.breaker.hint_tripped"), TRIP_COLOR)
		BreakerGrid.FlipResult.IGNORED:
			if was_burnt and not grid.is_solved():
				_set_hint(GameText.get_text("screen.breaker.hint_burnt"), WARN_COLOR)
	board.queue_redraw()
	return result


func move_cursor(step: Vector2i) -> void:
	cursor = Vector2i(clampi(cursor.x + step.x, 0, BreakerGrid.SIZE - 1),
			clampi(cursor.y + step.y, 0, BreakerGrid.SIZE - 1))
	board.queue_redraw()


func cursor_cell() -> int:
	return cursor.y * BreakerGrid.SIZE + cursor.x


func _show_success() -> void:
	title_label.text = GameText.get_text("screen.breaker.success_title")
	title_label.add_theme_color_override(&"font_color", SUCCESS_COLOR)
	_set_hint(GameText.get_text("screen.breaker.success_body"), SUCCESS_COLOR)
	keys_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])
	_success_time = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	board.queue_redraw()	# the live wires flicker
	if not grid.is_solved():
		return
	_success_time += delta
	if _success_time >= SUCCESS_SECONDS:
		_close(true)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		return	# The board handles clicks in _on_board_gui_input.
	if grid.is_solved():
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			if _success_time >= SUCCESS_SKIP_AFTER:
				_close(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or _is_backspace(event):
		cancel_puzzle()
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		move_cursor(Vector2i.LEFT)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		move_cursor(Vector2i.RIGHT)
	elif event.is_action_pressed(&"move_forward") or event.is_action_pressed(&"ui_up"):
		move_cursor(Vector2i.UP)
	elif event.is_action_pressed(&"move_back") or event.is_action_pressed(&"ui_down"):
		move_cursor(Vector2i.DOWN)
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		flip_switch(cursor_cell())
	# While the puzzle is open no key reaches the player or the HUD.
	get_viewport().set_input_as_handled()


func _is_backspace(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var key_event: InputEventKey = event as InputEventKey
	return key_event.pressed and (key_event.keycode == KEY_BACKSPACE or key_event.physical_keycode == KEY_BACKSPACE)


func _on_board_gui_input(event: InputEvent) -> void:
	if not visible or grid.is_solved() or not event is InputEventMouse:
		return
	var cell: int = _cell_at((event as InputEventMouse).position)
	if cell < 0:
		return
	var at: Vector2i = Vector2i(_grid_pos(cell))
	if event is InputEventMouseMotion and at != cursor:
		cursor = at
		board.queue_redraw()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			cursor = at
			flip_switch(cell)
			board.accept_event()


func _close(success: bool) -> void:
	visible = false
	set_process(false)
	finished.emit(success)


func _set_hint(text: String, border: Color) -> void:
	hint_label.text = text
	_hint_style.border_color = border


# --- Layout (presentation only; everything is sized from the board) -------------------------


## Pixels per grid unit: DRAW_BOUNDS scaled to fit the board.
func _unit() -> float:
	return minf(board.size.x / DRAW_BOUNDS.size.x, board.size.y / DRAW_BOUNDS.size.y)


## The drawing area in board pixels, centred.
func _panel_rect() -> Rect2:
	var size: Vector2 = DRAW_BOUNDS.size * _unit()
	return Rect2((board.size - size) * 0.5, size)


## Pixel position of grid point (0, 0) - the centre of the first switch.
func _origin() -> Vector2:
	return _panel_rect().position - DRAW_BOUNDS.position * _unit()


## Pixel position of grid point (x = column, y = row).
func _point(grid_pos: Vector2) -> Vector2:
	return _origin() + grid_pos * _unit()


## Grid position of a switch: x = column, y = row.
@warning_ignore("integer_division")
func _grid_pos(cell: int) -> Vector2:
	return Vector2(cell % BreakerGrid.SIZE, cell / BreakerGrid.SIZE)


func _cell_center(cell: int) -> Vector2:
	return _point(_grid_pos(cell))


func _plate_rect(cell: int) -> Rect2:
	var half: float = _unit() * PLATE_SIZE * 0.5
	return Rect2(_cell_center(cell) - Vector2(half, half), Vector2(half, half) * 2.0)


func _cell_at(point: Vector2) -> int:
	for cell: int in range(BreakerGrid.CELL_COUNT):
		if _plate_rect(cell).grow(_unit() * 0.12).has_point(point):
			return cell
	return -1


## The wire as a polyline in grid units. Terminal wires run along the outside of the grid.
func _wire_points(wire: Vector2i) -> PackedVector2Array:
	var feed: Vector2 = Vector2(-TERMINAL_OFFSET, -TERMINAL_OFFSET)
	var home: Vector2 = Vector2(3.0 + TERMINAL_OFFSET, 3.0 + TERMINAL_OFFSET)
	if wire.x == BreakerGrid.FEED:
		var cell: Vector2 = _grid_pos(wire.y)
		if cell.x == 0.0:
			return PackedVector2Array([feed, Vector2(feed.x, cell.y), cell])
		return PackedVector2Array([feed, Vector2(cell.x, feed.y), cell])
	if wire.y == BreakerGrid.APARTMENT:
		var cell: Vector2 = _grid_pos(wire.x)
		if cell.x == 3.0:
			return PackedVector2Array([cell, Vector2(home.x, cell.y), home])
		return PackedVector2Array([cell, Vector2(cell.x, home.y), home])
	return PackedVector2Array([_grid_pos(wire.x), _grid_pos(wire.y)])


# --- Drawing --------------------------------------------------------------------------------


func _draw_board() -> void:
	if not visible:
		return
	var unit: float = _unit()
	var font: Font = ThemeDB.fallback_font
	var text_size: int = maxi(12, int(unit * 0.22))
	var panel: Rect2 = _panel_rect()
	board.draw_style_box(_panel_style, panel)
	_draw_bar(font, text_size)
	_draw_wires(unit)
	_draw_terminals(font, text_size, unit)
	for cell: int in range(BreakerGrid.CELL_COUNT):
		_draw_switch(font, cell, unit)
	_draw_spark(unit)
	_draw_trip(panel)


func _draw_wires(unit: float) -> void:
	var dead_width: float = maxf(2.0, unit * 0.05)
	var core_width: float = maxf(3.0, unit * 0.075)
	var glow_width: float = maxf(7.0, unit * 0.17)
	# Once solved every trace is drawn dark: the power is off.
	var live: Array[int] = []
	if not grid.is_solved():
		live = grid.live_wires()
	# Dead wires first, live ones on top (terminal wires share their outer runs).
	for i: int in range(grid.wires.size()):
		if not live.has(i):
			board.draw_polyline(_pixel_points(grid.wires[i]), WIRE_DEAD, dead_width)
	for i: int in live:
		var points: PackedVector2Array = _pixel_points(grid.wires[i])
		var flicker: float = 0.82 + 0.1 * sin(_time * 21.0 + i * 1.7) + 0.08 * sin(_time * 53.0 + i * 3.1)
		board.draw_polyline(points, Color(WIRE_GLOW, 0.3 * flicker), glow_width)
		board.draw_polyline(points, Color(WIRE_LIVE, flicker), core_width)


func _pixel_points(wire: Vector2i) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for grid_pos: Vector2 in _wire_points(wire):
		result.append(_point(grid_pos))
	return result


func _draw_terminals(font: Font, text_size: int, unit: float) -> void:
	var half: float = unit * 0.18
	var edge: float = maxf(2.0, unit * 0.03)
	# FEED: live until the puzzle is solved. Its label sits above it.
	var feed: Vector2 = _point(Vector2(-TERMINAL_OFFSET, -TERMINAL_OFFSET))
	var feed_rect: Rect2 = Rect2(feed - Vector2(half, half), Vector2(half, half) * 2.0)
	board.draw_rect(feed_rect, LAMP_OFF if grid.is_solved() else WIRE_LIVE)
	board.draw_rect(feed_rect, Color(0.1, 0.1, 0.1), false, edge)
	board.draw_string(font, Vector2(feed_rect.position.x, feed_rect.position.y - unit * 0.1),
			GameText.get_text("screen.breaker.feed_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, ACCENT)
	# APARTMENT with its voltage meter to the right of it.
	var home: Vector2 = _point(Vector2(3.0 + TERMINAL_OFFSET, 3.0 + TERMINAL_OFFSET))
	var powered: bool = grid.apartment_has_power()
	var home_rect: Rect2 = Rect2(home - Vector2(half, half), Vector2(half, half) * 2.0)
	board.draw_rect(home_rect, WIRE_LIVE if powered else LAMP_OFF)
	board.draw_rect(home_rect, Color(0.1, 0.1, 0.1), false, edge)
	var text_x: float = home_rect.end.x + unit * 0.15
	board.draw_string(font, Vector2(text_x, home.y - unit * 0.04),
			GameText.get_text("screen.breaker.apartment_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(0.85, 0.86, 0.88))
	var volts_color: Color = Color(0.4, 1.0, 0.45) if powered else Color(1.0, 0.4, 0.3)
	board.draw_string(font, Vector2(text_x, home.y + text_size * 1.05),
			GameText.format("screen.breaker.meter_value", [grid.meter_volts()]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(text_size * 1.15), volts_color)


func _draw_switch(font: Font, cell: int, unit: float) -> void:
	var rect: Rect2 = _plate_rect(cell)
	var switch_state: BreakerGrid.SwitchState = grid.state(cell)
	var closed: bool = switch_state != BreakerGrid.SwitchState.OPEN
	var burnt: bool = switch_state == BreakerGrid.SwitchState.BURNT
	var selected: bool = cell == cursor_cell() and not grid.is_solved()
	if selected:
		var pulse: float = 0.75 + 0.25 * sin(_time * 6.0)
		board.draw_rect(rect.grow(unit * 0.07), Color(ACCENT, pulse), false, maxf(2.0, unit * 0.045))
	_plate_style.bg_color = PLATE_BURNT if burnt else (PLATE if closed else PLATE_OFF)
	_plate_style.border_color = WARN_COLOR if burnt else Color(0.12, 0.12, 0.13)
	board.draw_style_box(_plate_style, rect)
	# Lever slot: the knob is up while the switch is ON, down while it is OFF.
	var slot: Rect2 = Rect2(rect.position.x + rect.size.x * 0.36, rect.position.y + rect.size.y * 0.16,
			rect.size.x * 0.28, rect.size.y * 0.68)
	board.draw_rect(slot, Color(0.07, 0.07, 0.08))
	var knob_height: float = slot.size.y * 0.48
	var knob_y: float = slot.position.y if closed else slot.end.y - knob_height
	var knob: Rect2 = Rect2(slot.position.x - slot.size.x * 0.25, knob_y, slot.size.x * 1.5, knob_height)
	var knob_color: Color = Color(0.35, 0.3, 0.28) if burnt else (Color(0.96, 0.96, 0.94) if closed else Color(0.55, 0.56, 0.58))
	board.draw_rect(knob, knob_color)
	board.draw_rect(knob, Color(0.1, 0.1, 0.1), false, 1.5)
	# Lamp in the corner: lit while power reaches this switch.
	var lamp_center: Vector2 = rect.position + Vector2(rect.size.x * 0.17, rect.size.y * 0.17)
	var lamp_radius: float = rect.size.x * 0.08
	if grid.is_live(cell) and not grid.is_solved():
		board.draw_circle(lamp_center, lamp_radius * 1.9, Color(WIRE_GLOW, 0.3))
		board.draw_circle(lamp_center, lamp_radius, WIRE_LIVE)
	else:
		board.draw_circle(lamp_center, lamp_radius, LAMP_OFF)
	if burnt:
		# Scorch cross over the plate: this one cannot be cut.
		var inset: float = rect.size.x * 0.12
		var cross: Color = Color(WARN_COLOR, 0.9)
		board.draw_line(rect.position + Vector2(inset, inset), rect.end - Vector2(inset, inset), cross, maxf(2.0, unit * 0.04))
		board.draw_line(Vector2(rect.end.x - inset, rect.position.y + inset), Vector2(rect.position.x + inset, rect.end.y - inset), cross, maxf(2.0, unit * 0.04))
	# ON / OFF under the plate when there is room for it.
	var small: int = int(unit * 0.16)
	if small >= 9:
		var label: String = GameText.get_text("screen.breaker.on" if closed else "screen.breaker.off")
		var label_color: Color = Color(0.75, 0.77, 0.8) if closed else WARN_COLOR
		# A small dark tag under the plate, so the wire below does not run through the text.
		var text_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var tag: Rect2 = Rect2(rect.get_center().x - text_width * 0.5 - small * 0.3, rect.end.y + unit * 0.02,
				text_width + small * 0.6, small * 1.15)
		board.draw_rect(tag, PANEL_BG)
		board.draw_string(font, Vector2(tag.position.x, tag.position.y + small * 0.92),
				label, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, small, label_color)


## The flip budget: a vertical segmented bar on the left, filled from the bottom.
func _draw_bar(font: Font, text_size: int) -> void:
	var unit: float = _unit()
	var top: Vector2 = _point(Vector2(-1.75, -0.3))
	var height: float = unit * 3.6
	var width: float = unit * 0.55
	var count: int = maxi(grid.budget, 1)
	var gap: float = maxf(2.0, unit * 0.06)
	var segment: float = (height - gap * (count - 1)) / count
	var left: int = grid.flips_left
	var trip_age: float = _time - _trip_start
	if trip_age < TRIP_SECONDS:
		left = int(ceil(count * trip_age / TRIP_SECONDS))	# refills after a trip
	board.draw_string(font, Vector2(top.x - unit * 0.4, top.y - unit * 0.12),
			GameText.get_text("screen.breaker.bar_label"), HORIZONTAL_ALIGNMENT_CENTER, width + unit * 0.8, text_size, ACCENT)
	board.draw_rect(Rect2(top - Vector2(gap, gap) * 1.5, Vector2(width, height) + Vector2(gap, gap) * 3.0), Color(0.04, 0.04, 0.05))
	for i: int in range(count):
		# i = 0 is the bottom segment.
		var y: float = top.y + height - (i + 1) * segment - i * gap
		var rect: Rect2 = Rect2(top.x, y, width, segment)
		var color: Color = Color(0.16, 0.17, 0.19)
		if i < left:
			color = ACCENT
			if left == 1 and not grid.is_solved():
				color = TRIP_COLOR.lerp(ACCENT, 0.5 + 0.5 * sin(_time * 8.0))
		board.draw_rect(rect, color)


func _draw_spark(unit: float) -> void:
	var age: float = _time - _spark_start
	if _spark_cell < 0 or age > SPARK_SECONDS:
		return
	var t: float = age / SPARK_SECONDS
	var center: Vector2 = _cell_center(_spark_cell)
	board.draw_circle(center, unit * (0.3 + 0.5 * t), Color(1.0, 0.95, 0.7, 0.45 * (1.0 - t)))
	# Jagged sparks that change every few frames.
	var seed_step: int = int(_time * 24.0)
	for i: int in range(10):
		var angle: float = TAU * i / 10.0 + float((seed_step * 7 + i * 13) % 17) * 0.11
		var length: float = unit * (0.35 + 0.45 * float((seed_step * 5 + i * 11) % 9) / 8.0) * (1.0 - t * 0.5)
		var direction: Vector2 = Vector2.from_angle(angle)
		var start: Vector2 = center + direction * unit * 0.2
		var kink: Vector2 = start + direction.rotated(0.4) * length * 0.5
		var tip: Vector2 = start + direction * length
		var color: Color = Color(1.0, 0.9 - 0.3 * (i % 2), 0.4, 1.0 - t)
		board.draw_polyline(PackedVector2Array([start, kink, tip]), color, maxf(1.5, unit * 0.03))


func _draw_trip(panel: Rect2) -> void:
	var age: float = _time - _trip_start
	if age > TRIP_SECONDS:
		return
	var t: float = age / TRIP_SECONDS
	board.draw_rect(panel, Color(1.0, 0.35, 0.25, 0.35 * (1.0 - t)))
