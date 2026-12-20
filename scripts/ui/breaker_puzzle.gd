class_name BreakerPuzzle
extends Control
## Screen 16 (#17): turn off the breaker. A 4x4 switchboard between the power FEED and the
## APARTMENT; the player flips switches OFF until no current reaches the house.
## The rules (routes, faulty switches, the flip budget, trips) live in BreakerGrid
## (scripts/data/breaker_grid.gd); this script only draws them and reads input.
## It never reads or writes GameState and never freezes the player: it reports the result
## with `finished`, and the flow controller (test_room.gd) updates GameState.
##
## Interface: start_puzzle() opens a fresh board (also the retry after a cancel),
## cancel_puzzle() closes it without success, finished(success) reports the end.
##
## The picture teaches the rules without more text:
## - current flows as moving pulses from the FEED (a power source) to the house, and fills
##   the routes when the board opens;
## - the switch under the cursor previews the wires that would go dark if it were cut;
## - the POWER bar drains a segment per flip, pulses red when nearly empty, and refills
##   after a trip while the switches snap back up one by one;
## - on success the current drains back out of the house and the meter counts down.

signal finished(success: bool)

## Seconds the success feedback stays up before the puzzle closes by itself (the drain
## animation plays during the first DRAIN_SECONDS of it).
const SUCCESS_SECONDS: float = 4.5
## The interact key closes the success feedback early, but not in the same instant.
const SUCCESS_SKIP_AFTER: float = 0.4
const SPARK_SECONDS: float = 0.8
const SMOKE_SECONDS: float = 1.8
const TRIP_SECONDS: float = 0.9
const DRAIN_SECONDS: float = 1.1
const FADE_SECONDS: float = 0.35
const TICK_DRAIN_SECONDS: float = 0.4
## How fast the current fills newly powered wires (flow units per second); the whole board
## fills in about 0.9 s.
const FILL_SPEED: float = 9.0
## Pulses on live wires: spacing and speed in flow units.
const PULSE_SPACING: float = 0.3
const PULSE_SPEED: float = 1.4
## Length of one pulse dash, in flow units.
const PULSE_LENGTH: float = 0.12
## Flow length of a terminal wire (a wire between two switches is 1).
const TERMINAL_FLOW: float = 1.2
## Delay between switches snapping back up after a trip.
const SNAP_STAGGER: float = 0.06
## The cursor starts inside the grid, so its cut preview shows a small, local effect.
const START_CURSOR: Vector2i = Vector2i(1, 1)

const ACCENT: Color = Color(1.0, 0.72, 0.2)
const SUCCESS_COLOR: Color = Color(0.45, 0.9, 0.5)
const WARN_COLOR: Color = Color(1.0, 0.5, 0.3)
const TRIP_COLOR: Color = Color(1.0, 0.28, 0.22)
const PANEL_BG: Color = Color(0.085, 0.09, 0.11)
const PANEL_EDGE: Color = Color(0.3, 0.32, 0.36)
const WIRE_DEAD: Color = Color(0.24, 0.25, 0.29)
const WIRE_LIVE: Color = Color(1.0, 0.58, 0.12)
const WIRE_GLOW: Color = Color(1.0, 0.5, 0.08)
const PULSE: Color = Color(1.0, 0.95, 0.72)
const PREVIEW: Color = Color(0.45, 0.68, 1.0)
const PLATE_LIVE: Color = Color(0.96, 0.95, 0.9)
const PLATE_UNLIT: Color = Color(0.7, 0.71, 0.72)
const PLATE_OFF: Color = Color(0.3, 0.31, 0.34)
const PLATE_BURNT: Color = Color(0.15, 0.12, 0.11)
const LAMP_OFF: Color = Color(0.2, 0.2, 0.22)
const WINDOW_LIT: Color = Color(1.0, 0.82, 0.4)
const WINDOW_DARK: Color = Color(0.1, 0.11, 0.14)
const CURSOR_COLOR: Color = Color(0.35, 0.95, 1.0)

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
## Flow range of each live wire: Vector3(start, end, reversed) in flow units from the FEED.
var _flow: Dictionary = {}
## Current filling in from `_fill_from` (the intro, a trip, a switch back ON).
var _fill_start: float = -100.0
var _fill_from: float = 0.0
var _intro: bool = false
## True while the overview is on screen (the board is not live yet).
var overview_active: bool = false
## Wires that just lost power and fade out.
var _fading: Array[int] = []
var _fade_start: float = -100.0
## Success: the wires that carried power drain back towards the FEED.
var _drain_flow: Dictionary = {}
var _drain_max: float = 0.0
var _drain_start: float = -100.0
var _spark_cell: int = -1
var _spark_start: float = -100.0
var _trip_start: float = -100.0
## Switches that snap back up after a trip, in order.
var _trip_cells: Array[int] = []
var _tick_index: int = -1
var _tick_start: float = -100.0
var _hint_style: StyleBoxFlat
var _panel_style: StyleBoxFlat
var _plate_style: StyleBoxFlat
var _feed_style: StyleBoxFlat
var _success_overlay: Control

@onready var title_label: Label = %TitleLabel
@onready var instruction_label: Label = %InstructionLabel
@onready var board: Control = %Board
@onready var hint_panel: PanelContainer = %HintPanel
@onready var hint_label: Label = %HintLabel
@onready var keys_label: Label = %KeysLabel
## The overview (BreakerIntro) comes first; Start opens the board, Esc closes the breaker.
@onready var overview: BreakerIntro = $Overview


func _ready() -> void:
	visible = false
	set_process(false)
	rng.randomize()
	overview.start_pressed.connect(_begin_board)
	overview.cancelled.connect(_on_overview_cancelled)
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_gui_input)
	board.resized.connect(board.queue_redraw)
	_success_overlay = Control.new()
	_success_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_success_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_success_overlay.visible = false
	add_child(_success_overlay)
	_success_overlay.draw.connect(_draw_success_overlay)
	_success_overlay.resized.connect(_success_overlay.queue_redraw)
	# A copy, so the hint colour never changes the style saved in the scene.
	_hint_style = (hint_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	hint_panel.add_theme_stylebox_override(&"panel", _hint_style)
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PANEL_BG
	_panel_style.border_color = PANEL_EDGE
	_panel_style.set_border_width_all(3)
	_panel_style.set_corner_radius_all(10)
	_plate_style = StyleBoxFlat.new()
	_plate_style.set_corner_radius_all(5)
	_plate_style.set_border_width_all(2)
	_feed_style = StyleBoxFlat.new()
	_feed_style.bg_color = Color(0.16, 0.12, 0.06)
	_feed_style.border_color = WIRE_LIVE


func is_open() -> bool:
	return visible


## Opens the breaker: the overview first, or straight to the board with `skip_overview`.
func start_puzzle(skip_overview: bool = false) -> void:
	if forced_layout >= 0:
		grid.load_layout(forced_layout)
	else:
		grid.pick_layout(rng)
	cursor = START_CURSOR
	_time = 0.0
	_success_time = 0.0
	_success_overlay.visible = false
	_spark_cell = -1
	_spark_start = -100.0
	_trip_start = -100.0
	_trip_cells.clear()
	_fading.clear()
	_fade_start = -100.0
	_drain_flow = {}
	_drain_start = -100.0
	_tick_index = -1
	_tick_start = -100.0
	_flow = _compute_flow()
	# Intro: the current fills the routes from the FEED outwards.
	_fill_from = 0.0
	_fill_start = 0.0
	_intro = true
	title_label.text = GameText.get_text("screen.breaker.title")
	title_label.add_theme_color_override(&"font_color", ACCENT)
	instruction_label.text = GameText.get_text("screen.breaker.instruction")
	keys_label.text = GameText.format("screen.breaker.keys", [InputLabels.for_action(&"interact")])
	_set_hint(GameText.get_text("screen.breaker.hint_start"), ACCENT)
	visible = true
	if skip_overview:
		overview_active = false
		set_process(true)
		board.queue_redraw()
		return
	overview_active = true
	set_process(false)
	overview.open()
	board.queue_redraw()


## The overview's Start: the board opens and the current fills the routes.
func _begin_board() -> void:
	overview_active = false
	GameSounds.play_once(self, &"minigame_start")
	_time = 0.0
	_fill_start = 0.0
	_intro = true
	set_process(true)
	board.queue_redraw()


func _on_overview_cancelled() -> void:
	_close(false)


func cancel_puzzle() -> void:
	if not visible or grid.is_solved():
		return
	_close(false)


## The player flipped the switch at `cell` (key or click). Returns the rule result.
func flip_switch(cell: int) -> BreakerGrid.FlipResult:
	var was_burnt: bool = grid.is_burnt(cell)
	var before_live: Array[int] = grid.live_wires()
	var before_flow: Dictionary = _flow
	var open_before: Array[int] = []
	for i: int in range(BreakerGrid.CELL_COUNT):
		if grid.state(i) == BreakerGrid.SwitchState.OPEN:
			open_before.append(i)
	var result: BreakerGrid.FlipResult = grid.flip(cell)
	if grid.is_solved() and result != BreakerGrid.FlipResult.IGNORED:
		GameSounds.play_once(self, &"minigame_complete")
	if result == BreakerGrid.FlipResult.IGNORED:
		if was_burnt and not grid.is_solved():
			_set_hint(GameText.get_text("screen.breaker.hint_burnt"), WARN_COLOR)
		board.queue_redraw()
		return result
	_end_intro()
	_flow = _compute_flow()
	# One tick of the POWER bar drains away (the segment that was on top).
	_tick_index = grid.flips_left if result != BreakerGrid.FlipResult.TRIPPED else 0
	_tick_start = _time
	if grid.last_action == BreakerGrid.FlipResult.ARCED:
		_spark_cell = cell
		_spark_start = _time
	match result:
		BreakerGrid.FlipResult.SOLVED:
			_start_drain(before_flow, cell)
			_show_success()
		BreakerGrid.FlipResult.CUT:
			_start_fade(before_live)
			_set_hint(GameText.get_text("screen.breaker.hint_cut"), ACCENT)
		BreakerGrid.FlipResult.RESTORED:
			_start_fill(before_live)
			_set_hint(GameText.get_text("screen.breaker.hint_restored"), ACCENT)
		BreakerGrid.FlipResult.ARCED:
			_set_hint(GameText.get_text("screen.breaker.hint_arced"), WARN_COLOR)
		BreakerGrid.FlipResult.TRIPPED:
			_start_trip(open_before, cell)
			_set_hint(GameText.get_text("screen.breaker.hint_tripped"), TRIP_COLOR)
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
	keys_label.text = InteractInput.screen_prompt("screen.continue_prompt")
	_success_time = 0.0
	_success_overlay.visible = true
	_success_overlay.queue_redraw()


func _draw_success_overlay() -> void:
	var area: Vector2 = _success_overlay.size
	var scale_factor: float = minf(area.x / 1152.0, area.y / 648.0)
	var banner: Rect2 = Rect2(area.x * 0.1, area.y * 0.37, area.x * 0.8, area.y * 0.23)
	var font: Font = ThemeDB.fallback_font
	_success_overlay.draw_rect(Rect2(Vector2.ZERO, area), Color(0.03, 0.09, 0.08, 0.84))
	_success_overlay.draw_rect(banner, Color("173d39"))
	_success_overlay.draw_rect(banner, Color("68e6a4"), false, 3.0 * scale_factor)
	_success_overlay.draw_string(font, Vector2(banner.position.x, area.y * 0.48), GameText.get_text("screen.minigame.completed"),
			HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(20, int(52 * scale_factor)), Color("e6ffce"))
	_success_overlay.draw_string(font, Vector2(banner.position.x, area.y * 0.55), GameText.get_text("screen.breaker.completed_sub"),
			HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(12, int(20 * scale_factor)), Color("fff0d0"))


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	board.queue_redraw()	# pulses, flicker and the short animations
	if _intro and _fill_front() >= _flow_max(_flow):
		_intro = false
	if not grid.is_solved():
		return
	_success_time += delta
	if _success_time >= SUCCESS_SECONDS:
		_close(true)


func _input(event: InputEvent) -> void:
	if not visible or overview_active:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		get_viewport().set_input_as_handled()
		return
	if grid.is_solved():
		# "[E] Continue (or click)": a left click is also interact (project.godot).
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			if _success_time >= SUCCESS_SKIP_AFTER:
				_close(true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse:
		return	# The board handles clicks in _on_board_gui_input.
	if event.is_action_pressed(&"ui_cancel") or _is_backspace(event):
		cancel_puzzle()
	elif _intro and event.is_pressed():
		_end_intro()	# any key skips the intro and does nothing else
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
	if not visible or overview_active or grid.is_solved() or not event is InputEventMouse:
		return
	var cell: int = _cell_at((event as InputEventMouse).position)
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and _intro:
		_end_intro()	# a click skips the intro
		board.accept_event()
		return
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
	overview_active = false
	overview.close()
	set_process(false)
	finished.emit(success)


func _set_hint(text: String, border: Color) -> void:
	hint_label.text = text
	_hint_style.border_color = border


# --- Animation state ------------------------------------------------------------------------


func _end_intro() -> void:
	if _intro:
		_intro = false
		_fill_start = -100.0


## How far the current has filled in, in flow units (large when nothing is filling).
func _fill_front() -> float:
	if _fill_start < -50.0:
		return 1000.0
	return _fill_from + (_time - _fill_start) * FILL_SPEED


## Flow range of every live wire, following the current from the FEED (breadth-first
## steps from BreakerGrid.power_distances). Vector3(start, end, 1 if the polyline runs
## against the current).
func _compute_flow() -> Dictionary:
	var result: Dictionary = {}
	var distance: Array[int] = grid.power_distances()
	for i: int in grid.live_wires():
		var wire: Vector2i = grid.wires[i]
		if wire.x == BreakerGrid.FEED:
			result[i] = Vector3(0.0, TERMINAL_FLOW, 0.0)
		elif wire.y == BreakerGrid.APARTMENT:
			var start: float = TERMINAL_FLOW + distance[wire.x]
			result[i] = Vector3(start, start + TERMINAL_FLOW, 0.0)
		elif distance[wire.x] <= distance[wire.y]:
			result[i] = Vector3(TERMINAL_FLOW + distance[wire.x], TERMINAL_FLOW + distance[wire.x] + 1.0, 0.0)
		else:
			result[i] = Vector3(TERMINAL_FLOW + distance[wire.y], TERMINAL_FLOW + distance[wire.y] + 1.0, 1.0)
	return result


func _flow_max(flow: Dictionary) -> float:
	var most: float = 0.0
	for range_value: Vector3 in flow.values():
		most = maxf(most, range_value.y)
	return most


func _start_fade(before_live: Array[int]) -> void:
	_fading.clear()
	for i: int in before_live:
		if not grid.is_wire_live(i):
			_fading.append(i)
	_fade_start = _time


## A switch went back ON: the current fills the wires that just got power.
func _start_fill(before_live: Array[int]) -> void:
	var lowest: float = 1000.0
	for i: int in grid.live_wires():
		if not before_live.has(i):
			lowest = minf(lowest, (_flow[i] as Vector3).x)
	if lowest < 999.0:
		_fill_from = lowest
		_fill_start = _time


func _start_trip(open_before: Array[int], cell: int) -> void:
	_trip_start = _time
	_trip_cells = open_before.duplicate()
	if grid.last_action == BreakerGrid.FlipResult.CUT and not _trip_cells.has(cell):
		_trip_cells.append(cell)
	elif grid.last_action == BreakerGrid.FlipResult.RESTORED:
		_trip_cells.erase(cell)
	_fading.clear()
	# Power comes back from the FEED once the switches are up again.
	_fill_from = 0.0
	_fill_start = _time + 0.15 + SNAP_STAGGER * _trip_cells.size()


func _start_drain(before_flow: Dictionary, cut_cell: int) -> void:
	# The wires at the switch just cut go dark at once; the rest drains away.
	_drain_flow = {}
	for i: int in before_flow:
		if grid.wires[i].x != cut_cell and grid.wires[i].y != cut_cell:
			_drain_flow[i] = before_flow[i]
	_drain_max = _flow_max(before_flow)
	_drain_start = _time
	_fading.clear()


## 0..1 progress of the success drain (1 = all dark).
func _drain_progress() -> float:
	if _drain_start < -50.0:
		return 0.0
	return clampf((_time - _drain_start) / DRAIN_SECONDS, 0.0, 1.0)


## How much power the house shows: 1 = lit, 0 = dark (animated on success).
func _house_power() -> float:
	if grid.is_solved():
		return clampf(1.0 - _drain_progress() * 3.0, 0.0, 1.0)
	if not grid.apartment_has_power():
		return 0.0
	# During the intro the windows light up when the current arrives.
	var arrive: float = 0.0
	for i: int in _flow:
		if grid.wires[i].y == BreakerGrid.APARTMENT:
			arrive = maxf(arrive, (_flow[i] as Vector3).y)
	return 1.0 if _fill_front() >= arrive else 0.0


func _meter_volts() -> int:
	if grid.is_solved():
		return int(round(BreakerGrid.SUPPLY_VOLTS * (1.0 - _drain_progress())))
	return grid.meter_volts() if _house_power() > 0.0 else 0


## Wires the cursor's switch would darken (empty during the intro or when nothing to cut).
func _preview_wires() -> Array[int]:
	if _intro or grid.is_solved() or _time - _trip_start < TRIP_SECONDS:
		return []
	return grid.edges_cut_by(cursor_cell())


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


func _pixel_points(wire_index: int) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for grid_pos: Vector2 in _wire_points(grid.wires[wire_index]):
		result.append(_point(grid_pos))
	return result


## The wire's pixel polyline in the direction the current flows.
func _flow_points(wire_index: int, flow_range: Vector3) -> PackedVector2Array:
	var points: PackedVector2Array = _pixel_points(wire_index)
	if flow_range.z > 0.5:
		points.reverse()
	return points


static func _polyline_length(points: PackedVector2Array) -> float:
	var total: float = 0.0
	for i: int in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## The point at fraction `t` (0..1) of the polyline's length.
static func _point_along(points: PackedVector2Array, t: float) -> Vector2:
	var target: float = _polyline_length(points) * clampf(t, 0.0, 1.0)
	for i: int in range(1, points.size()):
		var step: float = points[i - 1].distance_to(points[i])
		if target <= step or i == points.size() - 1:
			return points[i - 1].lerp(points[i], clampf(target / maxf(step, 0.001), 0.0, 1.0))
		target -= step
	return points[points.size() - 1]


## The part of the polyline between fractions `t0` and `t1`.
static func _sub_polyline(points: PackedVector2Array, t0: float, t1: float) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	if t1 <= t0:
		return result
	var total: float = _polyline_length(points)
	var a: float = total * clampf(t0, 0.0, 1.0)
	var b: float = total * clampf(t1, 0.0, 1.0)
	result.append(_point_along(points, t0))
	var walked: float = 0.0
	for i: int in range(1, points.size()):
		walked += points[i - 1].distance_to(points[i])
		if walked > a and walked < b:
			result.append(points[i])
	result.append(_point_along(points, t1))
	return result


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
	_draw_feed(font, text_size, unit)
	_draw_house(font, text_size, unit)
	for cell: int in range(BreakerGrid.CELL_COUNT):
		_draw_switch(font, cell, unit)
	_draw_cursor(unit)
	_draw_spark(unit)
	_draw_trip(panel)


func _draw_wires(unit: float) -> void:
	var dead_width: float = maxf(1.5, unit * 0.03)
	var core_width: float = maxf(3.0, unit * 0.1)
	var glow_width: float = maxf(7.0, unit * 0.22)
	var preview: Array[int] = _preview_wires()
	var front: float = _fill_front()
	# Dead wires: thin and grey (live ones are drawn over them).
	for i: int in range(grid.wires.size()):
		board.draw_polyline(_pixel_points(i), WIRE_DEAD, dead_width)
	# Wires that just lost power fade out.
	var fade: float = 1.0 - (_time - _fade_start) / FADE_SECONDS
	if fade > 0.0:
		for i: int in _fading:
			board.draw_polyline(_pixel_points(i), Color(WIRE_LIVE, 0.8 * fade), core_width * (0.5 + 0.5 * fade))
	if grid.is_solved():
		_draw_drain(core_width, glow_width)
		return
	for i: int in _flow:
		var flow_range: Vector3 = _flow[i]
		var span: float = flow_range.y - flow_range.x
		var reach: float = clampf((front - flow_range.x) / span, 0.0, 1.0)
		if reach <= 0.0:
			continue
		var points: PackedVector2Array = _sub_polyline(_flow_points(i, flow_range), 0.0, reach)
		var flicker: float = 0.86 + 0.08 * sin(_time * 21.0 + i * 1.7) + 0.06 * sin(_time * 53.0 + i * 3.1)
		if preview.has(i):
			# This wire would go dark if the selected switch were cut: it turns cold and blinks.
			var blink: float = 0.5 + 0.5 * sin(_time * 7.0)
			var cold: Color = WIRE_LIVE.lerp(PREVIEW, 0.35 + 0.5 * blink)
			board.draw_polyline(points, Color(WIRE_GLOW, 0.1), glow_width)
			board.draw_polyline(points, cold, core_width * 0.8)
			continue
		board.draw_polyline(points, Color(WIRE_GLOW, 0.2 * flicker), glow_width)
		board.draw_polyline(points, Color(WIRE_LIVE, flicker), core_width)
		_draw_pulses(points, flow_range, reach, unit)


## Bright dashes running along the wire from the FEED side to the house side.
func _draw_pulses(points: PackedVector2Array, flow_range: Vector3, reach: float, unit: float) -> void:
	var span: float = flow_range.y - flow_range.x
	var shift: float = fposmod(_time * PULSE_SPEED, PULSE_SPACING)
	var s: float = ceil((flow_range.x - shift) / PULSE_SPACING) * PULSE_SPACING + shift
	var width: float = maxf(2.0, unit * 0.06)
	while s < flow_range.y + PULSE_LENGTH:
		var head: float = minf((s - flow_range.x) / span, reach)
		var tail: float = maxf((s - PULSE_LENGTH - flow_range.x) / span, 0.0)
		if head > tail:
			var dash: PackedVector2Array = _sub_polyline(points, tail, head)
			board.draw_polyline(dash, PULSE, width)
			board.draw_circle(dash[dash.size() - 1], width * 0.75, Color(1.0, 1.0, 0.95))
		s += PULSE_SPACING
	# The leading edge of the current while it fills in.
	if reach < 1.0:
		board.draw_circle(_point_along(points, reach), unit * 0.09, Color(1.0, 1.0, 0.85))


## Success: the current drains out of the house back towards the FEED.
func _draw_drain(core_width: float, glow_width: float) -> void:
	var front: float = _drain_max * (1.0 - _drain_progress())
	for i: int in _drain_flow:
		var flow_range: Vector3 = _drain_flow[i]
		var reach: float = clampf((front - flow_range.x) / (flow_range.y - flow_range.x), 0.0, 1.0)
		if reach <= 0.0:
			continue
		var points: PackedVector2Array = _sub_polyline(_flow_points(i, flow_range), 0.0, reach)
		board.draw_polyline(points, Color(WIRE_GLOW, 0.22), glow_width)
		board.draw_polyline(points, WIRE_LIVE, core_width)


## The FEED: a power source with a lightning bolt that pulses.
func _draw_feed(font: Font, text_size: int, unit: float) -> void:
	var center: Vector2 = _point(Vector2(-TERMINAL_OFFSET, -TERMINAL_OFFSET))
	var half: float = unit * 0.27
	var pulse: float = 0.5 + 0.5 * sin(_time * 5.0)
	board.draw_circle(center, half * (1.45 + 0.2 * pulse), Color(WIRE_GLOW, 0.12 + 0.14 * pulse))
	var box: Rect2 = Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0)
	_feed_style.set_border_width_all(maxi(2, int(unit * 0.04)))
	_feed_style.set_corner_radius_all(int(half * 0.35))
	board.draw_style_box(_feed_style, box)
	var bolt: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in [Vector2(0.15, -0.78), Vector2(-0.45, 0.12), Vector2(-0.02, 0.12),
			Vector2(-0.18, 0.8), Vector2(0.46, -0.16), Vector2(0.04, -0.16), Vector2(0.24, -0.78)]:
		bolt.append(center + p * half)
	board.draw_colored_polygon(bolt, Color(1.0, 0.85, 0.3).lerp(Color(1.0, 1.0, 0.8), pulse * 0.6))
	board.draw_string(font, Vector2(box.position.x, box.position.y - unit * 0.08),
			GameText.get_text("screen.breaker.feed_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, ACCENT)


## The APARTMENT: a small house whose windows are lit while power reaches it.
func _draw_house(font: Font, text_size: int, unit: float) -> void:
	var base: Vector2 = _point(Vector2(3.0 + TERMINAL_OFFSET, 3.0 + TERMINAL_OFFSET))
	var power: float = _house_power()
	var w: float = unit * 0.56
	var body: Rect2 = Rect2(base.x - w * 0.5, base.y - unit * 0.1, w, unit * 0.36)
	if power > 0.0:
		board.draw_circle(body.get_center(), w * 0.7, Color(WINDOW_LIT, 0.14 * power))
	var roof: PackedVector2Array = PackedVector2Array([
		Vector2(body.position.x - w * 0.12, body.position.y),
		Vector2(base.x, body.position.y - unit * 0.26),
		Vector2(body.end.x + w * 0.12, body.position.y)])
	board.draw_colored_polygon(roof, Color(0.55, 0.3, 0.24))
	board.draw_rect(body, Color(0.82, 0.8, 0.74))
	board.draw_rect(body, Color(0.12, 0.12, 0.13), false, maxf(1.5, unit * 0.02))
	var window_color: Color = WINDOW_DARK.lerp(WINDOW_LIT, power)
	var win: Vector2 = Vector2(w * 0.24, unit * 0.12)
	board.draw_rect(Rect2(Vector2(body.position.x + w * 0.1, body.position.y + unit * 0.06), win), window_color)
	board.draw_rect(Rect2(Vector2(body.end.x - w * 0.1 - win.x, body.position.y + unit * 0.06), win), window_color)
	board.draw_rect(Rect2(Vector2(base.x - w * 0.09, body.end.y - unit * 0.17), Vector2(w * 0.18, unit * 0.17)), Color(0.35, 0.24, 0.18))
	var text_x: float = body.end.x + w * 0.2
	board.draw_string(font, Vector2(text_x, base.y - unit * 0.04),
			GameText.get_text("screen.breaker.apartment_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(0.85, 0.86, 0.88))
	var volts: int = _meter_volts()
	var volts_color: Color = Color(0.4, 1.0, 0.45) if volts > 0 else Color(1.0, 0.4, 0.3)
	board.draw_string(font, Vector2(text_x, base.y + text_size * 1.05),
			GameText.format("screen.breaker.meter_value", [volts]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(text_size * 1.15), volts_color)


## True while the switch still shows OFF after a trip, before it snaps back up.
func _snapping_back(cell: int) -> bool:
	var index: int = _trip_cells.find(cell)
	if index < 0:
		return false
	return _time < _trip_start + 0.15 + SNAP_STAGGER * index


func _draw_switch(font: Font, cell: int, unit: float) -> void:
	var rect: Rect2 = _plate_rect(cell)
	var switch_state: BreakerGrid.SwitchState = grid.state(cell)
	var burnt: bool = switch_state == BreakerGrid.SwitchState.BURNT
	var closed: bool = switch_state != BreakerGrid.SwitchState.OPEN and not _snapping_back(cell)
	var lit: bool = closed and grid.is_live(cell) and _flow_front_cell(cell, _flow) <= _fill_front()
	if grid.is_solved():
		# The switches go dark as the current drains out past them.
		lit = closed and _flow_front_cell(cell, _drain_flow) < _drain_max * (1.0 - _drain_progress())
	var plate: Color = PLATE_BURNT if burnt else (PLATE_LIVE if lit else (PLATE_UNLIT if closed else PLATE_OFF))
	_plate_style.bg_color = plate
	_plate_style.border_color = Color(0.45, 0.2, 0.12) if burnt else Color(0.1, 0.1, 0.11)
	board.draw_style_box(_plate_style, rect)
	# Lever slot: the lever is UP while the switch is ON, DOWN while it is OFF.
	var slot: Rect2 = Rect2(rect.position.x + rect.size.x * 0.38, rect.position.y + rect.size.y * 0.14,
			rect.size.x * 0.24, rect.size.y * 0.72)
	board.draw_rect(slot, Color(0.05, 0.05, 0.06))
	var lever_height: float = slot.size.y * 0.52
	var lever_y: float = slot.position.y if closed else slot.end.y - lever_height
	var lever: Rect2 = Rect2(slot.position.x - slot.size.x * 0.35, lever_y, slot.size.x * 1.7, lever_height)
	var lever_color: Color = Color(1.0, 0.7, 0.25) if lit else Color(0.92, 0.92, 0.9)
	if not closed:
		lever_color = Color(0.2, 0.21, 0.23)
	if burnt:
		lever_color = Color(0.28, 0.24, 0.22)
	board.draw_rect(lever, lever_color)
	board.draw_rect(lever, Color(0.08, 0.08, 0.08), false, maxf(1.5, unit * 0.02))
	# Snap flash after a trip.
	var snap_index: int = _trip_cells.find(cell)
	if snap_index >= 0:
		var since: float = _time - (_trip_start + 0.15 + SNAP_STAGGER * snap_index)
		if since >= 0.0 and since < 0.18:
			board.draw_rect(rect.grow(unit * 0.04), Color(1.0, 1.0, 1.0, 0.6 * (1.0 - since / 0.18)))
	if burnt:
		_draw_char(rect, unit)
	# ON / OFF tag under the plate.
	var small: int = int(unit * 0.16)
	if small >= 9:
		var label: String = GameText.get_text("screen.breaker.on" if closed else "screen.breaker.off")
		var label_color: Color = Color(0.75, 0.77, 0.8) if closed else Color(0.55, 0.57, 0.6)
		var text_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var tag: Rect2 = Rect2(rect.get_center().x - text_width * 0.5 - small * 0.3, rect.end.y + unit * 0.02,
				text_width + small * 0.6, small * 1.15)
		board.draw_rect(tag, PANEL_BG)
		board.draw_string(font, Vector2(tag.position.x, tag.position.y + small * 0.92),
				label, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, small, label_color)


## Flow position where the current reaches this switch (for the fill animation).
func _flow_front_cell(cell: int, flow: Dictionary) -> float:
	var earliest: float = 1000.0
	for i: int in flow:
		var wire: Vector2i = grid.wires[i]
		if wire.x == cell or wire.y == cell:
			var flow_range: Vector3 = flow[i]
			var arrives: float = flow_range.y if (wire.y == cell) != (flow_range.z > 0.5) else flow_range.x
			earliest = minf(earliest, arrives)
	return earliest


## A burnt switch: charred, cracked, with a faint ember.
func _draw_char(rect: Rect2, unit: float) -> void:
	var c: Vector2 = rect.get_center()
	var s: float = rect.size.x
	board.draw_circle(c, s * 0.42, Color(0.05, 0.04, 0.04, 0.55))
	var crack_color: Color = Color(1.0, 0.42, 0.2, 0.75 + 0.2 * sin(_time * 3.0 + c.x))
	var width: float = maxf(1.5, unit * 0.025)
	board.draw_polyline(PackedVector2Array([c + Vector2(-0.42, -0.4) * s, c + Vector2(-0.12, -0.12) * s,
			c + Vector2(-0.02, -0.2) * s, c + Vector2(0.14, 0.08) * s, c + Vector2(0.4, 0.38) * s]), crack_color, width)
	board.draw_polyline(PackedVector2Array([c + Vector2(0.4, -0.38) * s, c + Vector2(0.1, -0.06) * s,
			c + Vector2(0.18, 0.04) * s, c + Vector2(-0.1, 0.18) * s, c + Vector2(-0.38, 0.4) * s]), crack_color, width)


## The selected switch: four animated corner brackets that show on any plate colour.
func _draw_cursor(unit: float) -> void:
	if grid.is_solved():
		return
	var rect: Rect2 = _plate_rect(cursor_cell()).grow(unit * (0.1 + 0.03 * sin(_time * 6.0)))
	var arm: float = rect.size.x * 0.3
	var width: float = maxf(3.0, unit * 0.055)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at: Vector2 = rect.position + rect.size * corner
		var dx: float = arm if corner.x == 0.0 else -arm
		var dy: float = arm if corner.y == 0.0 else -arm
		var bracket: PackedVector2Array = PackedVector2Array([at + Vector2(dx, 0.0), at, at + Vector2(0.0, dy)])
		board.draw_polyline(bracket, Color(0.0, 0.0, 0.0, 0.7), width + 3.0)
		board.draw_polyline(bracket, CURSOR_COLOR, width)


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
	var refilling: bool = trip_age < TRIP_SECONDS
	if refilling:
		left = int(ceil(count * trip_age / TRIP_SECONDS))
	var low: bool = grid.flips_left <= 2 and not grid.is_solved() and not refilling
	var alarm: float = 0.5 + 0.5 * sin(_time * 9.0)
	board.draw_string(font, Vector2(top.x - unit * 0.4, top.y - unit * 0.12),
			GameText.get_text("screen.breaker.bar_label"), HORIZONTAL_ALIGNMENT_CENTER, width + unit * 0.8, text_size,
			TRIP_COLOR if low else ACCENT)
	var frame: Rect2 = Rect2(top - Vector2(gap, gap) * 1.5, Vector2(width, height) + Vector2(gap, gap) * 3.0)
	board.draw_rect(frame, Color(0.04, 0.04, 0.05))
	if low:
		board.draw_rect(frame.grow(gap), Color(TRIP_COLOR, 0.35 + 0.5 * alarm), false, maxf(2.0, unit * 0.05))
	for i: int in range(count):
		# i = 0 is the bottom segment.
		var y: float = top.y + height - (i + 1) * segment - i * gap
		var rect: Rect2 = Rect2(top.x, y, width, segment)
		var color: Color = Color(0.14, 0.15, 0.17)
		if i < left:
			color = ACCENT
			if low:
				color = TRIP_COLOR.lerp(ACCENT, 0.35 * alarm)
		board.draw_rect(rect, color)
		# The tick just spent flashes and drops out of the bar.
		var tick_age: float = _time - _tick_start
		if i == _tick_index and tick_age < TICK_DRAIN_SECONDS and not refilling:
			var t: float = tick_age / TICK_DRAIN_SECONDS
			var falling: Rect2 = Rect2(rect.position + Vector2(0.0, segment * 0.6 * t), rect.size * Vector2(1.0, 1.0 - 0.5 * t))
			board.draw_rect(falling, Color(1.0, 0.95, 0.75, 1.0 - t))


func _draw_spark(unit: float) -> void:
	if _spark_cell < 0:
		return
	var age: float = _time - _spark_start
	var center: Vector2 = _cell_center(_spark_cell)
	# Smoke puffs rise from the burnt switch for a while.
	if age < SMOKE_SECONDS:
		for i: int in range(3):
			var t: float = clampf((age - i * 0.25) / (SMOKE_SECONDS - 0.5), 0.0, 1.0)
			if t <= 0.0 or t >= 1.0:
				continue
			var at: Vector2 = center + Vector2((i - 1) * unit * 0.12 + sin(t * 6.0 + i) * unit * 0.05, -unit * (0.1 + 0.7 * t))
			board.draw_circle(at, unit * (0.08 + 0.14 * t), Color(0.55, 0.55, 0.58, 0.45 * (1.0 - t)))
	if age > SPARK_SECONDS:
		return
	var t: float = age / SPARK_SECONDS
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
	board.draw_rect(panel, Color(1.0, 0.2, 0.15, 0.4 * (1.0 - t) * (1.0 - t)))
