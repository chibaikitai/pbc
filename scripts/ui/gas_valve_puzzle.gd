extends Control

signal finished(success: bool)

const SPEED: float = 1.15
const KEY_POOL: Array[Key] = [KEY_R, KEY_T, KEY_Y, KEY_U, KEY_F, KEY_G, KEY_H, KEY_J, KEY_V, KEY_B, KEY_N, KEY_M]
var keys: Array[Key] = []
var angles: Array[float] = [0.0, 0.0, 0.0]
var target: float = 0.0
var held: Array[bool] = [false, false, false]
var solved: bool = false
var finish_timer: float = 0.0


func _ready() -> void:
	set_process(false)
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


func start_puzzle() -> void:
	var pool: Array[Key] = KEY_POOL.duplicate()
	pool.shuffle()
	keys = [pool[0], pool[1], pool[2]]
	target = randf_range(0.0, TAU)
	for i: int in range(3):
		angles[i] = fposmod(target + randf_range(0.7, TAU - 0.7), TAU)
		held[i] = false
	solved = false
	finish_timer = 0.0
	visible = true
	set_process(true)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey:
		return
	var key_event: InputEventKey = event as InputEventKey
	if solved:
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_ESCAPE and key_event.pressed and not key_event.echo:
		_close(false)
		get_viewport().set_input_as_handled()
		return
	for i: int in range(3):
		if key_event.physical_keycode == keys[i] or (key_event.physical_keycode == KEY_NONE and key_event.keycode == keys[i]):
			held[i] = key_event.pressed
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if solved:
		finish_timer += delta
		if finish_timer >= 3.0:
			_close(true)
		return
	for i: int in range(3):
		if held[i]:
			var direction: float = -1.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
			angles[i] = fposmod(angles[i] + direction * SPEED * delta, TAU)
	if _aligned(0) and _aligned(1) and _aligned(2):
		solved = true
	queue_redraw()


func _aligned(index: int) -> bool:
	return GasValveRules.is_aligned(angles[index], target)


func _close(success: bool) -> void:
	visible = false
	set_process(false)
	finished.emit(success)


func _draw() -> void:
	if not visible:
		return
	var center: Vector2 = size * Vector2(0.5, 0.52)
	var radius: float = minf(size.x * 0.27, size.y * 0.39)
	var font: Font = ThemeDB.fallback_font
	var scale_factor: float = clampf(size.y / 720.0, 0.7, 1.4)
	var title_size: int = int(30 * scale_factor)
	draw_rect(Rect2(size.x * 0.025, size.y * 0.025, size.x * 0.37, size.y * 0.065), Color(0.32, 0.06, 0.05, 0.95))
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.075), "CLOSE THE GAS VALVE", HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, Color(1.0, 0.91, 0.78))
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.13), "Hold each key to rotate its dial clockwise.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * scale_factor), Color.WHITE)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.16), "Hold Shift + key to rotate counterclockwise.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * scale_factor), Color.WHITE)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.19), "Align all marks with the red line.", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * scale_factor), Color.WHITE)
	# Pipe and mounting plate give the dial a physical valve housing.
	draw_rect(Rect2(center.x - radius * 0.12, center.y - radius * 1.35, radius * 0.24, radius * 2.7), Color(0.36, 0.25, 0.13))
	draw_rect(Rect2(center.x - radius * 0.075, center.y - radius * 1.35, radius * 0.07, radius * 2.7), Color(0.68, 0.47, 0.22, 0.7))
	draw_rect(Rect2(center - Vector2.ONE * radius * 0.79, Vector2.ONE * radius * 1.58), Color(0.18, 0.17, 0.15))
	draw_rect(Rect2(center - Vector2.ONE * radius * 0.79, Vector2.ONE * radius * 1.58), Color(0.66, 0.49, 0.31), false, 3.0)
	draw_circle(center, radius * 1.07, Color(0.08, 0.08, 0.09))
	draw_arc(center, radius * 1.02, 0.0, TAU, 128, Color(0.62, 0.43, 0.24), radius * 0.07, true)
	draw_arc(center, radius * 0.98, 0.0, TAU, 128, Color(0.85, 0.73, 0.55), 2.0, true)
	for tick: int in range(48):
		var tick_direction: Vector2 = Vector2.from_angle(TAU * float(tick) / 48.0)
		var tick_length: float = 0.045 if tick % 4 == 0 else 0.022
		draw_line(center + tick_direction * radius * 0.94, center + tick_direction * radius * (0.94 - tick_length), Color(0.92, 0.77, 0.52, 0.8), 2.0, true)
	for i: int in range(3):
		var r: float = radius * (0.88 - i * 0.27)
		var ring_color: Color = Color(1.0, 0.12, 0.08) if _aligned(i) else Color(0.50, 0.52, 0.54)
		if _aligned(i):
			draw_arc(center, r, 0.0, TAU, 128, Color(1.0, 0.12, 0.04, 0.25), radius * 0.25, true)
		draw_arc(center, r, 0.0, TAU, 128, Color(0.15, 0.16, 0.17), radius * 0.20, true)
		draw_arc(center, r, 0.0, TAU, 128, ring_color, radius * 0.15, true)
		draw_arc(center, r + radius * 0.045, 0.0, TAU, 128, Color(0.85, 0.82, 0.74, 0.55), 2.0, true)
		draw_arc(center, r - radius * 0.045, 0.0, TAU, 128, Color(0.15, 0.18, 0.20, 0.8), 2.0, true)
		var mark: Vector2 = Vector2.from_angle(angles[i])
		draw_line(center + mark * (r - radius * 0.075), center + mark * (r + radius * 0.075), Color(0.02, 0.12, 0.20), radius * 0.07, true)
		draw_line(center + mark * (r - radius * 0.07), center + mark * (r + radius * 0.07), Color(0.12, 0.62, 1.0), radius * 0.045, true)
	draw_circle(center, radius * 0.15, Color(0.17, 0.19, 0.20))
	draw_circle(center, radius * 0.115, Color(0.56, 0.57, 0.54))
	draw_arc(center, radius * 0.09, 0.0, TAU, 48, Color(0.84, 0.81, 0.72), 2.0, true)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var bolt: Vector2 = center + corner * radius * 0.73
		draw_circle(bolt, radius * 0.035, Color(0.68, 0.62, 0.51))
		draw_line(bolt - Vector2(radius * 0.018, 0), bolt + Vector2(radius * 0.018, 0), Color(0.12, 0.12, 0.12), 2.0, true)
	# The red line is one radius, from the centre to the rim: it points at the only
	# accepted direction (#67). A full diameter suggested a second, silent target.
	var axis: Vector2 = Vector2.from_angle(target)
	for step: int in range(0, 8):
		var start: float = float(step) * radius * 0.14
		draw_line(center + axis * start, center + axis * (start + radius * 0.07), Color(1.0, 0.15, 0.12), 3.0, true)
	draw_circle(center + axis * radius * 1.14, radius * 0.025, Color(1.0, 0.32, 0.15))
	var labels: Array[String] = ["OUTER", "MIDDLE", "INNER"]
	for i: int in range(3):
		var text: String = "%s   [ %s ]%s" % [labels[i], OS.get_keycode_string(keys[i]), "  ALIGNED" if _aligned(i) else ""]
		draw_rect(Rect2(size.x * 0.74, size.y * (0.36 + i * 0.08), size.x * 0.24, size.y * 0.06), Color(0.40, 0.06, 0.05, 0.92) if _aligned(i) else Color(0.12, 0.11, 0.10, 0.9))
		draw_string(font, Vector2(size.x * 0.76, size.y * (0.40 + i * 0.08)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * scale_factor), Color(1.0, 0.38, 0.34) if _aligned(i) else Color.WHITE)
	draw_string(font, Vector2(size.x * 0.04, size.y * 0.94), "ESC  BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, int(16 * scale_factor), Color.WHITE)
	if solved:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.025, 0.02, 0.8))
		draw_rect(Rect2(size.x * 0.1, size.y * 0.37, size.x * 0.8, size.y * 0.23), Color(0.18, 0.07, 0.04, 0.97))
		draw_rect(Rect2(size.x * 0.1, size.y * 0.37, size.x * 0.8, size.y * 0.23), Color(0.95, 0.57, 0.24), false, 3.0)
		var message_size: int = int(minf(size.x * 0.055, size.y * 0.085))
		draw_string(font, Vector2(size.x * 0.1, size.y * 0.49), "MISSION COMPLETED", HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.8, message_size, Color(1.0, 0.82, 0.54))
		draw_string(font, Vector2(size.x * 0.1, size.y * 0.55), "Gas valve closed", HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.8, int(20 * scale_factor), Color.WHITE)
