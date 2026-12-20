extends Control
## Screen 15: turn one wheel clockwise to close the gas valve.

signal finished(success: bool)

const ValveSounds = preload("res://scripts/props/game_sounds.gd")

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
	return Vector2(size.x * 0.47, size.y * 0.56)


func valve_radius() -> float:
	return minf(size.x * 0.23, size.y * 0.34)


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
				if required_rotation - rotation_travel <= 0.000001:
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
	# Deep blue overlay keeps the apartment visible behind the instrument panel.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.075, 0.10, 0.38))
	draw_rect(Rect2(size.x * 0.035, size.y * 0.045, size.x * 0.46, size.y * 0.07), Color("b89a75"))
	draw_string(font, Vector2(size.x * 0.052, size.y * 0.096), GameText.get_text("screen.gas.title"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(15, int(30 * s)), Color("202b32"))
	draw_string(font, Vector2(size.x * 0.05, size.y * 0.16), GameText.get_text("screen.gas.instruction_1"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, int(17 * s)), cream)
	draw_string(font, Vector2(size.x * 0.05, size.y * 0.195), GameText.get_text("screen.gas.instruction_2"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(15 * s)), Color("f6c99e"))
	# Brass pipe with a translucent channel and moving gas packets.
	var pipe_x: float = center.x - radius * 0.18
	var pipe: Rect2 = Rect2(pipe_x, size.y * 0.22, radius * 0.36, size.y * 0.74)
	draw_rect(pipe.grow(5.0 * s), Color("26343c"))
	draw_rect(pipe, Color("b77747"))
	draw_rect(Rect2(pipe.position + Vector2(pipe.size.x * 0.22, 0), Vector2(pipe.size.x * 0.56, pipe.size.y)), Color("344e54"))
	if gas > 0.0:
		for n: int in range(7):
			var y: float = pipe.position.y + fposmod(float(n) * pipe.size.y / 7.0 + flow_time * 65.0 * s, pipe.size.y)
			var width: float = pipe.size.x * 0.19 * gas
			draw_circle(Vector2(center.x, y), maxf(1.0, width), Color(0.86, 0.82, 0.63, 0.18 + gas * 0.30))
	# A cross-section of the supply pipe stays visible on both sides of the wheel.
	var cross_pipe: Rect2 = Rect2(size.x * 0.24, size.y * 0.86, size.x * 0.70, size.y * 0.06)
	draw_rect(cross_pipe.grow(4.0 * s), Color("243439"))
	draw_rect(cross_pipe, Color("9e7958"))
	var channel: Rect2 = Rect2(cross_pipe.position + Vector2(0, cross_pipe.size.y * 0.25), Vector2(cross_pipe.size.x, cross_pipe.size.y * 0.5))
	draw_rect(channel, Color("344b49"))
	if gas > 0.0:
		for n: int in range(15):
			var x: float = channel.position.x + fposmod(float(n) * channel.size.x / 15.0 + flow_time * 85.0 * s, channel.size.x)
			draw_circle(Vector2(x, channel.get_center().y), maxf(1.0, channel.size.y * 0.30 * gas), Color(0.86, 0.82, 0.63, 0.25 + gas * 0.45))
	# Mounting plate, wheel, and fixed direction guide.
	var plate: Rect2 = Rect2(center - Vector2.ONE * radius * 0.86, Vector2.ONE * radius * 1.72)
	draw_rect(plate, Color("27383d"))
	draw_rect(plate, Color("cb9565"), false, 3.0 * s)
	GasValveIntro.draw_wheel(self, center, radius, rotation_travel, solved, dragging or hovered)
	if not solved:
		GasValveIntro.draw_clockwise_arrow(self, center, radius * 1.10, Color("ffd58a"))
		_draw_mouse_guide(font, s)
	_draw_gauge(font, gas, s)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.96), GameText.get_text("screen.gas.back"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(15 * s)), cream)
	if solved:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.09, 0.08, 0.24))
		var banner: Rect2 = Rect2(size.x * 0.1, size.y * 0.66, size.x * 0.8, size.y * 0.19)
		draw_rect(banner, Color("173d39"))
		draw_rect(banner, green, false, 3.0 * s)
		draw_string(font, Vector2(banner.position.x, size.y * 0.75), GameText.get_text("screen.minigame.completed"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(20, int(52 * s)), Color("e6ffce"))
		draw_string(font, Vector2(banner.position.x, size.y * 0.81), GameText.get_text("screen.gas.completed_sub"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(12, int(20 * s)), cream)


func _draw_gauge(font: Font, gas: float, s: float) -> void:
	var box: Rect2 = Rect2(size.x * 0.035, size.y * 0.29, size.x * 0.19, size.y * 0.46)
	draw_rect(box, Color("1a3238"))
	draw_rect(box, Color("d5a778"), false, 2.0 * s)
	draw_string(font, box.position + Vector2(box.size.x * 0.08, box.size.y * 0.13), GameText.get_text("screen.gas.flow_label"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(17 * s)), Color("ffe3af"))
	var bar: Rect2 = Rect2(box.position + Vector2(box.size.x * 0.13, box.size.y * 0.22), Vector2(box.size.x * 0.22, box.size.y * 0.62))
	draw_rect(bar.grow(3.0 * s), Color("b88158"))
	draw_rect(bar, Color("122429"))
	var fill: Rect2 = Rect2(bar.position + Vector2(0, bar.size.y * (1.0 - gas)), Vector2(bar.size.x, bar.size.y * gas))
	draw_rect(fill, Color("c7b88c"))
	for i: int in range(5):
		var y: float = bar.position.y + bar.size.y * float(i) / 4.0
		draw_line(Vector2(bar.end.x + 5.0 * s, y), Vector2(bar.end.x + 12.0 * s, y), Color("e6c398"), 2.0 * s)
	draw_string(font, box.position + Vector2(box.size.x * 0.48, box.size.y * 0.49), "%d%%" % roundi(gas * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(16, int(28 * s)), Color("e2d8b2"))


func _draw_mouse_guide(font: Font, s: float) -> void:
	var panel: Rect2 = Rect2(size.x * 0.735, size.y * 0.32, size.x * 0.23, size.y * 0.38)
	var gold: Color = Color("ffd58a")
	draw_rect(panel, Color("20383c"))
	draw_rect(panel, gold.darkened(0.25), false, 2.0 * s)

	var center: Vector2 = panel.position + panel.size * Vector2(0.5, 0.39)
	var orbit: float = 53.0 * s
	draw_arc(center, orbit, 0.0, TAU, 64, Color("496065"), 2.0 * s, true)
	GasValveIntro.draw_clockwise_arrow(self, center, orbit, gold)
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
	draw_string(font, label_position, GameText.get_text("screen.gas.rotate_guide"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, maxi(13, int(35 * s)), gold)
