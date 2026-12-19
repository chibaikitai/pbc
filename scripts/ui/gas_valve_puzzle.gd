extends Control
## Screen 15 (#16): close the gas valve. Three concentric dials are grabbed with the mouse and
## spun until every one reads 100% (see GasValveRules). A closed dial stays closed until it is
## grabbed again. Reports the outcome via `finished`.

signal finished(success: bool)

## The overview (GasValveIntro) comes first; Start begins the dials, Esc closes the valve.
@onready var intro: GasValveIntro = $Intro

const RING_COLORS: Array[Color] = [Color("c0a47b"), Color("a8a9a1"), Color("ba9575")]
const LABEL_KEYS: Array[String] = [
	"screen.gas.dial_1",
	"screen.gas.dial_2",
	"screen.gas.dial_3",
]

## Angle (radians) of each dial's mark, and the hidden angle that closes it.
var angles: Array[float] = [0.0, 0.0, 0.0]
var targets: Array[float] = [0.0, 0.0, 0.0]
var closed: Array[bool] = [false, false, false]
## The dial being dragged (-1: none) and the dial under the cursor (-1: none).
## True while the overview is on screen (the dials are not live yet).
var intro_active: bool = false
var dragging: int = -1
var hovered: int = -1
var elapsed: float = 0.0
var solved: bool = false
var finish_timer: float = 0.0
## Mouse angle minus dial angle at the moment of the grab, so the dial does not jump.
var _grab_offset: float = 0.0


func _ready() -> void:
	set_process(false)
	intro.start_pressed.connect(_begin_dials)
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


## Opens the valve screen: the overview first, or straight to the dials with `skip_intro`.
func start_puzzle(skip_intro: bool = false) -> void:
	visible = true
	dragging = -1
	hovered = -1
	solved = false
	for i: int in GasValveRules.DIAL_COUNT:
		closed[i] = false
	if skip_intro:
		_begin_dials()
		return
	intro_active = true
	set_process(false)
	intro.open()
	queue_redraw()


func _on_intro_cancelled() -> void:
	intro_active = false
	_close(false)


## The overview's Start: new random dials, and the minigame is live.
func _begin_dials() -> void:
	intro_active = false
	GameSounds.play_once(self, &"minigame_start")
	for i: int in GasValveRules.DIAL_COUNT:
		angles[i] = randf() * TAU
		targets[i] = GasValveRules.target_for(angles[i], randf(), randf())
		closed[i] = false
	dragging = -1
	hovered = -1
	elapsed = 0.0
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


## Mouse press at `point` (this control's own coordinates): grab the ring under it.
func grab(point: Vector2) -> void:
	if solved or intro_active:
		return
	var offset: Vector2 = point - valve_center()
	var index: int = GasValveRules.ring_at(offset.length(), valve_radius())
	if index < 0:
		return
	dragging = index
	hovered = index
	_grab_offset = offset.angle() - angles[index]
	closed[index] = false
	queue_redraw()


## Mouse moved to `point`: turn the grabbed dial after it (or just highlight the ring under it).
func drag_to(point: Vector2) -> void:
	var offset: Vector2 = point - valve_center()
	if dragging < 0:
		hovered = GasValveRules.ring_at(offset.length(), valve_radius())
		queue_redraw()
		return
	angles[dragging] = fposmod(offset.angle() - _grab_offset, TAU)
	queue_redraw()


## Mouse released: the dial stays where it was let go; inside the tolerance it closes.
func release() -> void:
	if dragging < 0:
		return
	var index: int = dragging
	dragging = -1
	closed[index] = GasValveRules.is_closed(angles[index], targets[index])
	if _closed_count() == GasValveRules.DIAL_COUNT:
		solved = true
		GameSounds.play_once(self, &"minigame_complete")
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


func _process(delta: float) -> void:
	elapsed += delta
	if solved:
		finish_timer += delta
		if finish_timer >= 3.0:
			_close(true)
			return
	queue_redraw()


func _closed_count() -> int:
	var count: int = 0
	for is_closed: bool in closed:
		if is_closed:
			count += 1
	return count


func _close(success: bool) -> void:
	visible = false
	set_process(false)
	dragging = -1
	finished.emit(success)


func _draw() -> void:
	if not visible or intro_active:
		return
	var font: Font = ThemeDB.fallback_font
	var s: float = minf(size.x / 1152.0, size.y / 648.0)
	var center: Vector2 = valve_center()
	var radius: float = valve_radius()
	var gas: float = GasValveRules.gas_fraction(_closed_count())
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
			var y: float = pipe.position.y + fposmod(float(n) * pipe.size.y / 7.0 + elapsed * 65.0 * s * gas, pipe.size.y)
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
			var x: float = channel.position.x + fposmod(float(n) * channel.size.x / 15.0 + elapsed * 85.0 * s * gas, channel.size.x)
			draw_circle(Vector2(x, channel.get_center().y), maxf(1.0, channel.size.y * 0.30 * gas), Color(0.86, 0.82, 0.63, 0.25 + gas * 0.45))
	# Mounting plate and concentric wheels.
	draw_rect(Rect2(center - Vector2.ONE * radius * 0.86, Vector2.ONE * radius * 1.72), Color("27383d"))
	draw_rect(Rect2(center - Vector2.ONE * radius * 0.86, Vector2.ONE * radius * 1.72), Color("cb9565"), false, 3.0 * s)
	draw_circle(center, radius * 1.04, Color("17272e"))
	draw_arc(center, radius * 0.99, 0.0, TAU, 100, Color("d59f69"), radius * 0.07, true)
	for tick: int in range(48):
		var direction: Vector2 = Vector2.from_angle(TAU * float(tick) / 48.0)
		draw_line(center + direction * radius * 0.94, center + direction * radius * (0.90 if tick % 4 == 0 else 0.92), Color("efd8aa"), 1.5 * s, true)
	for i: int in range(GasValveRules.DIAL_COUNT):
		var r: float = GasValveRules.ring_radius(i, radius)
		var ring_color: Color = green if closed[i] else RING_COLORS[i]
		if i == dragging or i == hovered:
			draw_arc(center, r, 0.0, TAU, 96, Color(1.0, 0.95, 0.7, 0.28 if i == hovered else 0.45), radius * 0.15, true)
		if closed[i]:
			draw_arc(center, r, 0.0, TAU, 96, Color(0.35, 1.0, 0.6, 0.20), radius * 0.14, true)
		draw_arc(center, r, 0.0, TAU, 96, Color("14262b"), radius * 0.13, true)
		draw_arc(center, r, 0.0, TAU, 96, ring_color.darkened(0.35), radius * 0.10, true)
		draw_arc(center, r - radius * 0.018, 0.0, TAU, 96, ring_color, radius * 0.04, true)
		var mark: Vector2 = Vector2.from_angle(angles[i])
		draw_line(center + mark * (r - radius * 0.055), center + mark * (r + radius * 0.055), Color("19353c"), radius * 0.055, true)
		draw_line(center + mark * (r - radius * 0.045), center + mark * (r + radius * 0.045), Color("fff1c7"), radius * 0.03, true)
	draw_circle(center, radius * 0.105, Color("233b3e"))
	draw_circle(center, radius * 0.07, Color("dfbe86"))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var bolt: Vector2 = center + corner * radius * 0.78
		draw_circle(bolt, radius * 0.026, Color("e3be8a"))
		draw_line(bolt - Vector2(radius * 0.015, 0), bolt + Vector2(radius * 0.015, 0), Color("384444"), 2.0 * s)
	_draw_gauge(font, gas, s)
	_draw_dial_panels(font, s)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.96), GameText.get_text("screen.gas.back"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(15 * s)), cream)
	if solved:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.09, 0.08, 0.84))
		var banner: Rect2 = Rect2(size.x * 0.1, size.y * 0.37, size.x * 0.8, size.y * 0.23)
		draw_rect(banner, Color("173d39"))
		draw_rect(banner, green, false, 3.0 * s)
		draw_string(font, Vector2(banner.position.x, size.y * 0.48), GameText.get_text("screen.minigame.completed"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(20, int(52 * s)), Color("e6ffce"))
		draw_string(font, Vector2(banner.position.x, size.y * 0.55), GameText.get_text("screen.gas.completed_sub"), HORIZONTAL_ALIGNMENT_CENTER, banner.size.x, maxi(12, int(20 * s)), cream)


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
	for i: int in range(GasValveRules.DIAL_COUNT + 1):
		var y: float = bar.position.y + bar.size.y * float(i) / float(GasValveRules.DIAL_COUNT)
		draw_line(Vector2(bar.end.x + 5.0 * s, y), Vector2(bar.end.x + 12.0 * s, y), Color("e6c398"), 2.0 * s)
	draw_string(font, box.position + Vector2(box.size.x * 0.48, box.size.y * 0.49), "%d%%" % roundi(gas * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(16, int(28 * s)), Color("e2d8b2"))
	draw_string(font, box.position + Vector2(box.size.x * 0.48, box.size.y * 0.60), GameText.format("screen.gas.closed_count", [_closed_count(), GasValveRules.DIAL_COUNT]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(11, int(17 * s)), Color("ffe3af"))
	draw_string(font, box.position + Vector2(box.size.x * 0.48, box.size.y * 0.68), GameText.get_text("screen.gas.closed_state"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(9, int(12 * s)), Color("b6ccc0"))


func _draw_dial_panels(font: Font, s: float) -> void:
	for i: int in GasValveRules.DIAL_COUNT:
		var box: Rect2 = Rect2(size.x * 0.735, size.y * (0.27 + float(i) * 0.19), size.x * 0.23, size.y * 0.16)
		var color: Color = Color("68e6a4") if closed[i] else RING_COLORS[i]
		var fraction: float = GasValveRules.alignment_fraction(angles[i], targets[i])
		draw_rect(box, Color("20383c"))
		draw_rect(box, color.darkened(0.2), false, 2.0 * s)
		draw_string(font, box.position + Vector2(box.size.x * 0.08, box.size.y * 0.28), GameText.get_text(LABEL_KEYS[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(10, int(16 * s)), color)
		draw_string(font, box.position + Vector2(box.size.x * 0.08, box.size.y * 0.66), "%d%%" % GasValveRules.percent(angles[i], targets[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(14, int(30 * s)), color)
		draw_string(font, box.position + Vector2(box.size.x * 0.50, box.size.y * 0.66), GameText.get_text("screen.gas.closed_state" if closed[i] else "screen.gas.drag_hint"), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(9, int(13 * s)), Color("b6c9be"))
		var bar: Rect2 = Rect2(box.position + Vector2(box.size.x * 0.08, box.size.y * 0.80), Vector2(box.size.x * 0.84, box.size.y * 0.09))
		draw_rect(bar, Color("10272c"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), color)
