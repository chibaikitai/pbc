class_name BreakerPuzzle
extends Control
## Screen 16 (#17): turn off the breaker. A 2D breaker panel with the MAIN breaker and four
## circuit breakers; the player picks one and flips it. The rules live in BreakerPanel
## (scripts/data/breaker_panel.gd); this script only shows them and reads input.
## It never reads or writes GameState and never freezes the player: it reports the result
## with `finished`, and the flow controller (test_room.gd) updates GameState.
##
## Interface: start_puzzle() opens a fresh panel (also the retry after a cancel),
## cancel_puzzle() closes it without success, finished(success) reports the end.
## A wrong breaker only shows a hint; the player can keep trying.

signal finished(success: bool)

## Seconds the success feedback stays up before the puzzle closes by itself.
const SUCCESS_SECONDS: float = 3.5
## The interact key closes the success feedback early, but not in the same instant.
const SUCCESS_SKIP_AFTER: float = 0.4
const ACCENT: Color = Color(1.0, 0.72, 0.2)
const SUCCESS_COLOR: Color = Color(0.45, 0.9, 0.5)
const MAIN_BODY: Color = Color(0.24, 0.25, 0.28)
const CIRCUIT_BODY: Color = Color(0.86, 0.86, 0.82)
const LAMP_ON: Color = Color(1.0, 0.85, 0.3)
const LAMP_OFF: Color = Color(0.16, 0.16, 0.17)

var panel: BreakerPanel = BreakerPanel.new()
var _success_time: float = 0.0
var _hint_style: StyleBoxFlat

@onready var title_label: Label = %TitleLabel
@onready var instruction_label: Label = %InstructionLabel
@onready var board: Control = %Board
@onready var hint_panel: PanelContainer = %HintPanel
@onready var hint_label: Label = %HintLabel
@onready var keys_label: Label = %KeysLabel


func _ready() -> void:
	visible = false
	set_process(false)
	board.draw.connect(_draw_board)
	board.gui_input.connect(_on_board_gui_input)
	board.resized.connect(board.queue_redraw)
	# A copy, so the success colour never changes the style saved in the scene.
	_hint_style = (hint_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	hint_panel.add_theme_stylebox_override(&"panel", _hint_style)


func is_open() -> bool:
	return visible


func start_puzzle() -> void:
	panel.reset()
	_success_time = 0.0
	title_label.text = GameText.get_text("screen.breaker.title")
	title_label.add_theme_color_override(&"font_color", ACCENT)
	instruction_label.text = GameText.get_text("screen.breaker.instruction")
	keys_label.text = GameText.format("screen.breaker.keys", [
		InputLabels.for_action(&"move_left"), InputLabels.for_action(&"move_right"),
		InputLabels.for_action(&"interact"), "Esc"])
	_set_hint(GameText.format("screen.breaker.hint_start", [panel.meter_volts()]), ACCENT)
	visible = true
	set_process(false)
	board.queue_redraw()


func cancel_puzzle() -> void:
	if not visible or panel.solved:
		return
	_close(false)


## The player chose breaker `index` (key or click). Returns the rule result.
func flip_breaker(index: int) -> BreakerPanel.FlipResult:
	var result: BreakerPanel.FlipResult = panel.flip(index)
	var name_text: String = _breaker_name(index)
	match result:
		BreakerPanel.FlipResult.SOLVED:
			_show_success()
		BreakerPanel.FlipResult.CIRCUIT_OFF:
			var key: String = "screen.breaker.hint_wrong" if panel.wrong_flips < 2 else "screen.breaker.hint_wrong_again"
			_set_hint(GameText.format(key, [name_text, panel.meter_volts()]), Color(1.0, 0.55, 0.35))
		BreakerPanel.FlipResult.CIRCUIT_ON:
			_set_hint(GameText.format("screen.breaker.hint_back_on", [name_text]), ACCENT)
	board.queue_redraw()
	return result


func _show_success() -> void:
	title_label.text = GameText.get_text("screen.breaker.success_title")
	title_label.add_theme_color_override(&"font_color", SUCCESS_COLOR)
	_set_hint(GameText.get_text("screen.breaker.success_body"), SUCCESS_COLOR)
	keys_label.text = GameText.format("screen.continue_prompt", [InputLabels.for_action(&"interact")])
	_success_time = 0.0
	set_process(true)


func _process(delta: float) -> void:
	if not visible or not panel.solved:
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
	if panel.solved:
		if event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
			if _success_time >= SUCCESS_SKIP_AFTER:
				_close(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") or _is_backspace(event):
		cancel_puzzle()
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		panel.move_selection(-1)
		board.queue_redraw()
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		panel.move_selection(1)
		board.queue_redraw()
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		flip_breaker(panel.selected)
	# While the puzzle is open no key reaches the player or the HUD.
	get_viewport().set_input_as_handled()


func _is_backspace(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var key_event: InputEventKey = event as InputEventKey
	return key_event.pressed and (key_event.keycode == KEY_BACKSPACE or key_event.physical_keycode == KEY_BACKSPACE)


func _on_board_gui_input(event: InputEvent) -> void:
	if not visible or panel.solved:
		return
	var index: int = -1
	if event is InputEventMouse:
		index = _breaker_at((event as InputEventMouse).position)
	if index < 0:
		return
	if event is InputEventMouseMotion and index != panel.selected:
		panel.select(index)
		board.queue_redraw()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			flip_breaker(index)
			board.accept_event()


func _close(success: bool) -> void:
	visible = false
	set_process(false)
	finished.emit(success)


func _set_hint(text: String, border: Color) -> void:
	hint_label.text = text
	_hint_style.border_color = border


func _breaker_name(index: int) -> String:
	return GameText.get_text("screen.breaker.lever.%s" % panel.breaker_id(index))


# --- Drawing (presentation only) -------------------------------------------------------------


## The metal box of the breaker panel, centered in the board area.
func _box_rect() -> Rect2:
	var area: Vector2 = board.size
	var width: float = minf(area.x * 0.9, area.y * 2.1)
	var height: float = area.y * 0.98
	return Rect2((area.x - width) * 0.5, (area.y - height) * 0.5, width, height)


## Body rect of each breaker, left to right. The MAIN breaker is wider than the others.
func _breaker_rects() -> Array[Rect2]:
	var box: Rect2 = _box_rect()
	var weights: Array[float] = []
	for i: int in range(panel.breaker_count()):
		weights.append(1.5 if i == BreakerPanel.MAIN else 1.0)
	var gap: float = 0.3
	var main_gap: float = 0.8	# extra space after the MAIN breaker, as on a real board
	var total: float = main_gap
	for weight: float in weights:
		total += weight + gap
	total -= gap
	var unit: float = box.size.x * 0.86 / total
	var x: float = box.position.x + box.size.x * 0.07
	var top: float = box.position.y + box.size.y * 0.34
	var height: float = box.size.y * 0.44
	var rects: Array[Rect2] = []
	for i: int in range(weights.size()):
		var width: float = weights[i] * unit
		# The MAIN breaker is also taller, centred on the circuit row.
		var grow: float = height * 0.08 if i == BreakerPanel.MAIN else 0.0
		rects.append(Rect2(x, top - grow, width, height + grow * 2.0))
		x += width + gap * unit
		if i == BreakerPanel.MAIN:
			x += main_gap * unit
	return rects


func _breaker_at(point: Vector2) -> int:
	var rects: Array[Rect2] = _breaker_rects()
	for i: int in range(rects.size()):
		if rects[i].grow(6.0).has_point(point):
			return i
	return -1


func _draw_board() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font
	var box: Rect2 = _box_rect()
	var text_size: int = int(clampf(box.size.y * 0.055, 12.0, 24.0))
	# Metal box with a darker frame.
	board.draw_rect(box, Color(0.55, 0.57, 0.6))
	board.draw_rect(box.grow(-box.size.y * 0.025), Color(0.66, 0.68, 0.7))
	board.draw_rect(box, Color(0.25, 0.26, 0.28), false, 3.0)
	board.draw_string(font, box.position + Vector2(box.size.x * 0.05, box.size.y * 0.12),
			GameText.get_text("screen.breaker.panel_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, Color(0.15, 0.16, 0.18))
	_draw_meter(font, box, text_size)
	var rects: Array[Rect2] = _breaker_rects()
	for i: int in range(rects.size()):
		_draw_breaker(font, i, rects[i], text_size)


func _draw_meter(font: Font, box: Rect2, text_size: int) -> void:
	var meter: Rect2 = Rect2(box.position.x + box.size.x * 0.62, box.position.y + box.size.y * 0.05,
			box.size.x * 0.32, box.size.y * 0.17)
	board.draw_rect(meter, Color(0.08, 0.09, 0.1))
	board.draw_rect(meter, Color(0.2, 0.21, 0.23), false, 3.0)
	var volts: int = panel.meter_volts()
	var color: Color = Color(0.4, 1.0, 0.45) if volts > 0 else Color(1.0, 0.4, 0.3)
	board.draw_string(font, meter.position + Vector2(meter.size.x * 0.06, meter.size.y * 0.64),
			GameText.get_text("screen.breaker.meter_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(text_size * 0.8), Color(0.7, 0.72, 0.75))
	board.draw_string(font, meter.position + Vector2(0.0, meter.size.y * 0.72),
			GameText.format("screen.breaker.meter_value", [volts]), HORIZONTAL_ALIGNMENT_RIGHT,
			meter.size.x * 0.92, int(text_size * 1.5), color)


func _draw_breaker(font: Font, index: int, body: Rect2, text_size: int) -> void:
	var is_main: bool = index == BreakerPanel.MAIN
	var selected: bool = index == panel.selected and not panel.solved
	if selected:
		board.draw_rect(body.grow(7.0), ACCENT, false, 4.0)
	board.draw_rect(body, MAIN_BODY if is_main else CIRCUIT_BODY)
	board.draw_rect(body, Color(0.12, 0.12, 0.13), false, 2.0)
	var label_color: Color = Color(0.92, 0.92, 0.9) if is_main else Color(0.18, 0.18, 0.2)
	var small: int = int(text_size * 0.75)
	# ON / OFF marks above and below the lever slot.
	board.draw_string(font, Vector2(body.position.x, body.position.y + body.size.y * 0.13),
			GameText.get_text("screen.breaker.on"), HORIZONTAL_ALIGNMENT_CENTER, body.size.x, small, label_color)
	board.draw_string(font, Vector2(body.position.x, body.end.y - body.size.y * 0.05),
			GameText.get_text("screen.breaker.off"), HORIZONTAL_ALIGNMENT_CENTER, body.size.x, small, label_color)
	var slot: Rect2 = Rect2(body.position.x + body.size.x * 0.32, body.position.y + body.size.y * 0.19,
			body.size.x * 0.36, body.size.y * 0.62)
	board.draw_rect(slot, Color(0.08, 0.08, 0.09))
	var lever_height: float = slot.size.y * 0.5
	var lever_y: float = slot.position.y if panel.is_on[index] else slot.end.y - lever_height
	var lever: Rect2 = Rect2(slot.position.x + 3.0, lever_y + 3.0, slot.size.x - 6.0, lever_height - 6.0)
	var lever_color: Color = Color(0.85, 0.22, 0.16) if is_main else Color(0.97, 0.97, 0.95)
	board.draw_rect(lever, lever_color)
	board.draw_rect(lever, Color(0.1, 0.1, 0.1), false, 1.5)
	# Power lamp above each breaker: lit while its circuit has power.
	var lamp_center: Vector2 = Vector2(body.get_center().x, body.position.y - body.size.y * 0.1)
	var lamp_radius: float = minf(body.size.x * 0.13, body.size.y * 0.05)
	if panel.has_power(index):
		board.draw_circle(lamp_center, lamp_radius * 1.8, Color(LAMP_ON, 0.25))
	board.draw_circle(lamp_center, lamp_radius, LAMP_ON if panel.has_power(index) else LAMP_OFF)
	# Name under the breaker.
	var name_color: Color = ACCENT if selected else Color(0.12, 0.13, 0.15)
	board.draw_string(font, Vector2(body.position.x - 20.0, body.end.y + text_size * 1.3),
			_breaker_name(index), HORIZONTAL_ALIGNMENT_CENTER, body.size.x + 40.0, text_size, name_color)
	if selected:
		var tip: Vector2 = Vector2(body.get_center().x, body.end.y + text_size * 1.7)
		var half: float = text_size * 0.45
		board.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-half, half), tip + Vector2(half, half)]), ACCENT)
