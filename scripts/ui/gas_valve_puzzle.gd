extends Control
## Screen 15: turn one wheel clockwise to close the gas valve.

signal finished(success: bool)

const ValveSounds = preload("res://scripts/props/game_sounds.gd")
# Match the title, instrument panels, and amber accents of the breaker screen.
const ACCENT: Color = Color(1.0, 0.72, 0.2)
const PANEL_BG: Color = Color(0.09, 0.10, 0.13, 0.92)
const PANEL_EDGE: Color = Color(0.30, 0.32, 0.36)
const SECONDARY_TEXT: Color = Color(0.78, 0.80, 0.84)

@onready var intro: GasValveIntro = $Intro

var intro_active: bool = false
var dragging: bool = false
var hovered: bool = false
var flow_time: float = 0.0
var guide_angle: float = 0.0
var solved: bool = false
var finish_timer: float = 0.0
var rotation_travel: float = 0.0
var required_turns: int = GasValveRules.MIN_TURNS
var _previous_angle: float = 0.0
var _has_pointer_angle: bool = false


func _ready() -> void:
	set_process(false)
	intro.start_pressed.connect(_begin_wheel)
	intro.cancelled.connect(_on_intro_cancelled)
	var blur: ColorRect = ColorRect.new()
	blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur.show_behind_parent = true
	var shader: Shader = Shader.new()
	shader.code = "shader_type canvas_item; uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap; void fragment() { vec3 c = textureLod(screen_texture, SCREEN_UV, 4.0).rgb; COLOR = vec4(c * 0.38, 1.0); }"
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	blur.material = material
	add_child(blur)
	move_child(blur, 0)
	call_deferred("_start_if_standalone")


func _start_if_standalone() -> void:
	if get_parent() == get_tree().root:
		start_puzzle()


## Opens the valve screen: the overview first, or straight to the wheel with `skip_intro`.
func start_puzzle(skip_intro: bool = false) -> void:
	visible = true
	dragging = false
	solved = false
	intro.close()
	if skip_intro:
		_begin_wheel()
		return
	intro_active = true
	set_process(false)
	intro.open()
	queue_redraw()


func _on_intro_cancelled() -> void:
	intro_active = false
	_close(false)


func _begin_wheel() -> void:
	intro_active = false
	ValveSounds.play_once(self, &"minigame_start")
	required_turns = randi_range(GasValveRules.MIN_TURNS, GasValveRules.MAX_TURNS)
	rotation_travel = 0.0
	dragging = false
	hovered = false
	flow_time = 0.0
	guide_angle = -0.5
	solved = false
	finish_timer = 0.0
	visible = true
	set_process(true)
	queue_redraw()


## Centre and radius of the valve wheel for the current size (the _draw layout).
func valve_center() -> Vector2:
	return Vector2(size.x * 0.48, size.y * 0.55)


func valve_radius() -> float:
	return minf(size.x * 0.19, size.y * 0.30)


func _over_wheel(distance: float) -> bool:
	return distance >= valve_radius() * 0.20 and distance <= valve_radius()


func grab(point: Vector2) -> void:
	var offset: Vector2 = point - valve_center()
	if solved or intro_active or not _over_wheel(offset.length()):
		return
	dragging = true
	_has_pointer_angle = true
	_previous_angle = offset.angle()
	queue_redraw()


func drag_to(point: Vector2) -> void:
	if solved or intro_active:
		return
	var offset: Vector2 = point - valve_center()
	hovered = _over_wheel(offset.length())
	if dragging:
		# Ignore the hub where small mouse movements can produce large angle jumps.
		if offset.length() < valve_radius() * 0.20:
			_has_pointer_angle = false
		else:
			var next_angle: float = offset.angle()
			if _has_pointer_angle:
				var step: float = GasValveRules.signed_step(_previous_angle, next_angle)
				var required_rotation: float = TAU * required_turns
				rotation_travel = clampf(rotation_travel + step, 0.0, required_rotation)
				# Mouse coordinates use float precision, so a full turn can land slightly short.
				if is_equal_approx(rotation_travel, required_rotation):
					rotation_travel = required_rotation
					solved = true
					dragging = false
					ValveSounds.play_once(self, &"minigame_complete")
			_previous_angle = next_angle
			_has_pointer_angle = true
	queue_redraw()


func release() -> void:
	dragging = false
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or intro_active:
		return
	if solved:
		if event is InputEventKey or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_ESCAPE and key_event.pressed and not key_event.echo:
			_close(false)
		# While the puzzle is open no key reaches the player or the HUD.
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			grab(button.position - global_position)
		else:
			release()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		drag_to((event as InputEventMouseMotion).position - global_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and dragging:
		release()


func _process(delta: float) -> void:
	flow_time += delta * (1.0 - GasValveRules.closure_fraction(rotation_travel, TAU * required_turns))
	guide_angle = fposmod(guide_angle + delta * TAU / 1.8, TAU)
	if solved:
		finish_timer += delta
		if finish_timer >= 3.0:
			_close(true)
			return
	queue_redraw()


func _close(success: bool) -> void:
	visible = false
	set_process(false)
	dragging = false
	finished.emit(success)


func _draw() -> void:
	if not visible or intro_active:
		return
	var font: Font = ThemeDB.fallback_font
	var s: float = minf(size.x / 1152.0, size.y / 648.0)
	var center: Vector2 = valve_center()
	var radius: float = valve_radius()
	var closure: float = GasValveRules.closure_fraction(rotation_travel, TAU * required_turns)
	var gas: float = 1.0 - closure
	var cream: Color = Color("fff0d0")
	var green: Color = Color("68e6a4")
	# The dark overlay and unboxed title follow the breaker screen.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.035, 0.72))
	draw_string(font, Vector2(size.x * 0.042, size.y * 0.095), GameText.get_text("screen.gas.title"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(16, int(34 * s)), ACCENT)
	draw_string(font, Vector2(size.x * 0.042, size.y * 0.15), GameText.get_text("screen.gas.instruction_1"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, int(20 * s)), Color.WHITE)
	draw_string(font, Vector2(size.x * 0.042, size.y * 0.185), GameText.get_text("screen.gas.instruction_2"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(16 * s)), SECONDARY_TEXT)

	_draw_center_pipe(center.y, radius, gas, s)
	_draw_cast_wheel(center, radius)
	if not solved:
		GasValveIntro.draw_clockwise_arrow(self, center, radius * 1.10, ACCENT)
		_draw_mouse_guide(font, s)
	_draw_gauge(font, gas, s)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.96), GameText.get_text("screen.gas.back"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(15 * s)), SECONDARY_TEXT)
	if solved:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.09, 0.08, 0.24))
		var banner: Rect2 = Rect2(size.x * 0.1, size.y * 0.66, size.x * 0.8, size.y * 0.19)
		draw_rect(banner, Color("173d39"))
		draw_rect(banner, green, false, 3.0 * s)
		draw_string(font, Vector2(banner.position.x, size.y * 0.75), GameText.get_text("screen.minigame.completed"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(20, int(52 * s)), Color("e6ffce"))
		draw_string(font, Vector2(banner.position.x, size.y * 0.81), GameText.get_text("screen.gas.completed_sub"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(12, int(20 * s)), cream)


func _draw_center_pipe(center_y: float, radius: float, gas: float, s: float) -> void:
	var height: float = radius * 0.31
	var pipe: Rect2 = Rect2(size.x * 0.23, center_y - height * 0.5, size.x * 0.50, height)
	_draw_steel_cylinder(pipe, s)
	# An instrument sight glass shows the current along the pipe axis.
	var slot: Rect2 = Rect2(pipe.position.x + height * 0.45, center_y - height * 0.09, pipe.size.x - height * 0.9, height * 0.18)
	draw_rect(slot.grow(2.0 * s), Color("77684e"))
	draw_rect(slot, Color("181713"))
	for packet: int in range(14):
		if gas <= 0.0:
			break
		var x: float = fposmod(float(packet) * slot.size.x / 14.0 + flow_time * 85.0 * s, slot.size.x)
		var length: float = minf(height * 0.25 * gas, slot.size.x - x)
		draw_line(slot.position + Vector2(x, slot.size.y * 0.5), slot.position + Vector2(x + length, slot.size.y * 0.5),
				Color(ACCENT, 0.34 + gas * 0.44), maxf(1.0, 2.0 * s), true)

	for x: float in [pipe.position.x + height * 0.23, pipe.end.x - height * 0.23]:
		var flange: Rect2 = Rect2(x - height * 0.15, center_y - height * 0.64, height * 0.30, height * 1.28)
		_draw_steel_cylinder(flange, s)
		for offset: float in [-0.43, 0.43]:
			_draw_bolt(Vector2(x, center_y + height * offset), height * 0.075)

	# The valve body sits behind the wheel and joins both lengths of pipe.
	var body: Rect2 = Rect2(size.x * 0.48 - radius * 0.46, center_y - height * 0.90, radius * 0.92, height * 1.80)
	_draw_steel_cylinder(body, s)


func _draw_steel_cylinder(rect: Rect2, s: float) -> void:
	draw_rect(rect.grow(2.0 * s), Color("111317"))
	var band_height: float = rect.size.y / 12.0
	for band: int in range(12):
		var t: float = (float(band) + 0.5) / 12.0
		var reflection: float = exp(-pow((t - 0.29) / 0.28, 2.0))
		var steel: Color = Color("23262a").lerp(Color("95938a"), reflection * 0.78)
		draw_rect(Rect2(rect.position + Vector2(0.0, band_height * band), Vector2(rect.size.x, band_height + 0.5)), steel)
	draw_line(rect.position + Vector2(0.0, rect.size.y * 0.26), rect.position + Vector2(rect.size.x, rect.size.y * 0.26), Color(0.84, 0.82, 0.72, 0.30), maxf(1.0, s), true)


func _draw_cast_wheel(center: Vector2, radius: float) -> void:
	var enamel: Color = Color("526f58") if solved else Color("a13830")
	var shadow: Color = Color("45201e") if not solved else Color("273e2e")
	var highlight: Color = enamel.lerp(Color("f0b195"), 0.42)
	var angle: float = fposmod(rotation_travel, TAU)
	if dragging or hovered:
		draw_arc(center, radius * 0.96, 0.0, TAU, 96, Color(ACCENT, 0.28), radius * 0.035, true)
	for spoke: int in range(5):
		var direction: Vector2 = Vector2.from_angle(angle + TAU * float(spoke) / 5.0)
		var tip: Vector2 = center + direction * radius * 0.83
		var bevel: Vector2 = Vector2.UP * radius * 0.016
		draw_line(center, tip, shadow.darkened(0.22), radius * 0.17, true)
		draw_line(center, tip, enamel.darkened(0.07), radius * 0.12, true)
		draw_line(center + bevel, tip + bevel, highlight, radius * 0.031, true)

	draw_arc(center, radius * 0.86, 0.0, TAU, 112, shadow.darkened(0.25), radius * 0.22, true)
	for band: int in range(7):
		var t: float = float(band) / 6.0
		var finish: Color = shadow.lerp(enamel, sin(t * PI) * 0.98)
		draw_arc(center, radius * lerpf(0.77, 0.95, t), 0.0, TAU, 112, finish, radius * 0.04, true)
	draw_arc(center, radius * 0.918, -2.90, -0.40, 44, highlight, radius * 0.019, true)
	draw_arc(center, radius * 0.802, 0.23, 2.68, 44, enamel.lightened(0.18), radius * 0.018, true)

	# The bare-metal witness mark makes the wheel's rotation easy to read.
	var mark: Vector2 = Vector2.from_angle(angle)
	draw_line(center + mark * radius * 0.82, center + mark * radius * 0.92, Color("e5cbb0"), radius * 0.038, true)
	draw_circle(center, radius * 0.23, shadow.darkened(0.28), true, -1.0, true)
	draw_circle(center, radius * 0.19, enamel.darkened(0.16), true, -1.0, true)
	_draw_bolt(center, radius * 0.14, angle)


func _draw_bolt(center: Vector2, radius: float, angle: float = 0.0) -> void:
	var corners: PackedVector2Array = PackedVector2Array()
	for side: int in range(6):
		corners.append(center + Vector2.from_angle(angle + TAU * float(side) / 6.0) * radius)
	draw_colored_polygon(corners, Color("8d8677"))
	for side: int in range(6):
		var next: int = (side + 1) % 6
		var upper_edge: bool = (corners[side].y + corners[next].y) * 0.5 < center.y
		draw_line(corners[side], corners[next], Color("c1b69e") if upper_edge else Color("3c3933"), radius * 0.17, true)
	draw_circle(center, radius * 0.46, Color("58554d"), true, -1.0, true)


func _draw_gauge(font: Font, gas: float, s: float) -> void:
	var box: Rect2 = Rect2(size.x * 0.035, size.y * 0.29, size.x * 0.19, size.y * 0.46)
	draw_rect(box, PANEL_BG)
	draw_rect(box, ACCENT, false, 2.0 * s)
	draw_string(font, box.position + Vector2(0.0, box.size.y * 0.16), GameText.get_text("screen.gas.flow_label"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, maxi(10, int(17 * s)), ACCENT)
	var center: Vector2 = box.position + box.size * Vector2(0.5, 0.51)
	var radius: float = minf(box.size.x, box.size.y) * 0.36
	draw_circle(center, radius, Color("141519"), true, -1.0, true)
	draw_arc(center, radius * 0.95, 0.0, TAU, 72, Color("797670"), radius * 0.065, true)
	draw_arc(center, radius * 0.92, -2.95, -0.30, 42, Color("bcaf91"), radius * 0.025, true)
	for tick: int in range(21):
		var angle: float = lerpf(PI * 0.75, PI * 2.25, float(tick) / 20.0)
		var direction: Vector2 = Vector2.from_angle(angle)
		var tick_inner: float = 0.69 if tick % 5 == 0 else 0.77
		draw_line(center + direction * radius * tick_inner, center + direction * radius * 0.86, SECONDARY_TEXT, (2.0 if tick % 5 == 0 else 1.0) * s, true)
	var needle: Vector2 = Vector2.from_angle(lerpf(PI * 0.75, PI * 2.25, gas))
	draw_line(center - needle * radius * 0.19, center + needle * radius * 0.77, ACCENT, 3.0 * s, true)
	draw_circle(center, radius * 0.09, Color("c7bca6"), true, -1.0, true)
	draw_string(font, box.position + Vector2(0.0, box.size.y * 0.91), "%d%%" % roundi(gas * 100.0), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, maxi(14, int(25 * s)), Color.WHITE)


func _draw_mouse_guide(font: Font, s: float) -> void:
	var panel: Rect2 = Rect2(size.x * 0.735, size.y * 0.32, size.x * 0.23, size.y * 0.38)
	draw_rect(panel, PANEL_BG)
	draw_rect(panel, ACCENT, false, 2.0 * s)

	var center: Vector2 = panel.position + panel.size * Vector2(0.5, 0.39)
	var orbit: float = 53.0 * s
	draw_arc(center, orbit, 0.0, TAU, 64, PANEL_EDGE, 2.0 * s, true)
	GasValveIntro.draw_clockwise_arrow(self, center, orbit, ACCENT)
	var mouse_center: Vector2 = center + Vector2.from_angle(guide_angle) * orbit
	var mouse_size: Vector2 = Vector2(26.0, 36.0) * s
	var body: StyleBoxFlat = StyleBoxFlat.new()
	body.bg_color = Color("ffeed0")
	body.border_color = Color("14262b")
	body.set_border_width_all(maxi(1, roundi(2.0 * s)))
	body.set_corner_radius_all(maxi(1, roundi(8.0 * s)))
	draw_style_box(body, Rect2(mouse_center - mouse_size * 0.5, mouse_size))
	# The left mouse button stays highlighted throughout the drag.
	var button: Rect2 = Rect2(mouse_center + Vector2(-9.0, -13.0) * s, Vector2(8.0, 11.0) * s)
	draw_rect(button, Color("b66b28"))
	draw_line(mouse_center + Vector2(0.0, -15.0) * s, mouse_center + Vector2(0.0, 0.0) * s, body.border_color, 2.0 * s, true)
	draw_line(mouse_center + Vector2(-11.0, 0.0) * s, mouse_center + Vector2(11.0, 0.0) * s, body.border_color, 2.0 * s, true)

	var label_position: Vector2 = Vector2(panel.position.x, panel.position.y + panel.size.y * 0.87)
	draw_string(font, label_position, GameText.get_text("screen.gas.rotate_guide"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, maxi(13, int(35 * s)), ACCENT)
