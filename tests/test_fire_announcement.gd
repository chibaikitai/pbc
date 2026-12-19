extends "res://tests/unit_test_base.gd"
## The nearby-fire text (Screen 12, #13): one line, a finished signal at the end, and the red
## window glow (FireGlow).

const ScreenScene: PackedScene = preload("res://scenes/ui/fire_announcement_screen.tscn")
const GlowScene: PackedScene = preload("res://scenes/props/fire_glow.tscn")
const FlamesScene: PackedScene = preload("res://scenes/props/fire_flames.tscn")

var _finished_count: int = 0


func _on_finished() -> void:
	_finished_count += 1


## Adds a node to the tree. The runner works in SceneTree._initialize(), before the root
## enters the tree, so _ready() may not have run yet: run it by hand in that case.
func _add(node: Node) -> void:
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(node)
	if not node.is_inside_tree():
		node.notification(Node.NOTIFICATION_READY)


func test_fire_text_is_english_and_says_there_is_a_fire() -> void:
	check_eq(FireAnnouncementScreen.LINE_KEYS.size(), 1, "one line")
	for key: String in FireAnnouncementScreen.LINE_KEYS:
		check(GameText.has_text(key), "text for %s" % key)
	var text: String = GameText.get_text("screen.fire_notice")
	check(text.contains("fire"), "says there is a fire")
	check(not text.to_lower().contains("stairs"), "no hint about the stairs (team decision)")
	check(not text.to_lower().contains("elevator"), "no hint about the elevator (team decision)")


func test_text_shows_then_finishes() -> void:
	_finished_count = 0
	var screen: FireAnnouncementScreen = ScreenScene.instantiate()
	_add(screen)
	screen.finished.connect(_on_finished)
	check(not screen.is_playing(), "not playing before start")
	screen.start()
	check(screen.is_playing(), "playing after start")
	check_eq(screen.current_line(), 0, "first line")
	check_eq(screen.subtitle_label.get_plain_text(), GameText.get_text("screen.fire_notice"), "text")
	screen.advance(FireAnnouncementScreen.LINE_SECONDS - 0.1)
	check_eq(_finished_count, 0, "not finished before its time")
	screen.advance(0.2)
	check_eq(_finished_count, 1, "finished once after the line")
	check(not screen.is_playing(), "stopped")
	check(not screen.visible, "hidden after the end")
	screen.advance(10.0)
	check_eq(_finished_count, 1, "no second finished signal")
	screen.free()


func test_glow_respects_the_webgl_light_budget() -> void:
	var glow: FireGlow = GlowScene.instantiate()
	_add(glow)
	check(glow.is_in_group(FireGlow.GROUP), "found through its group")
	check(not glow.is_active(), "off at first")
	check(not glow.light.visible, "light is off at first")
	check(not glow.light.shadow_enabled, "no shadows")
	check(glow.light.spot_range <= 4.8, "tight range")
	check_eq(glow.light.light_bake_mode, Light3D.BAKE_DISABLED, "not baked")
	glow.free()


func test_glow_starts_and_stops() -> void:
	var glow: FireGlow = GlowScene.instantiate()
	_add(glow)
	glow.start()
	check(glow.is_active(), "active after start")
	glow.stop()
	check(not glow.is_active(), "inactive after stop")
	check(not glow.light.visible, "light off after stop")
	glow.free()


func test_fire_flames_are_off_until_started_and_stop_again() -> void:
	var flames: FireFlames = FlamesScene.instantiate()
	_add(flames)
	check(flames.is_in_group(FireGlow.GROUP), "found through the fire_glow group")
	check(not flames.is_active(), "off at first")
	check(not flames.visible, "hidden at first")
	flames.start()
	check(flames.is_active() and flames.visible, "started")
	if flames.is_inside_tree():
		check(flames.flames.emitting and flames.smoke.emitting, "flames and smoke emit")
	flames.stop()
	check(not flames.is_active() and not flames.visible, "stopped for a new run")
	if flames.is_inside_tree():
		check(not flames.flames.emitting and not flames.smoke.emitting, "nothing emits")
	flames.free()


func test_fire_flames_stay_within_the_web_budget() -> void:
	var flames: FireFlames = FlamesScene.instantiate()
	check(flames.find_children("*", "Light3D", true, false).is_empty(), "no real lights")
	check(flames.find_children("*", "GPUParticles3D", true, false).is_empty(), "CPU particles only")
	var total: int = 0
	for node: Node in flames.find_children("*", "CPUParticles3D", true, false):
		total += (node as CPUParticles3D).amount
	check(total <= 100, "at most 100 particles, got %d" % total)
	flames.free()


func test_view_aims_at_the_window_when_the_wall_blocks_the_fire() -> void:
	var glow: FireGlow = GlowScene.instantiate()
	_add(glow)
	var fire: Vector3 = Vector3(8.9, -8.5, 13.0)
	# Desk side: the line to the fire hits the wall beside the window.
	var desk: Vector3 = Vector3(-2.5, 1.7, -0.3)
	check(glow.aim_point(desk, fire).is_equal_approx(glow.window_target.position), "desk: look at the window")
	# Near the window: the line passes through the opening.
	var bed: Vector3 = Vector3(2.4, 1.7, 0.9)
	check(glow.aim_point(bed, fire).is_equal_approx(fire), "near the window: look at the fire")
	glow.free()


## The bathroom interior in apartment space, read from BathInteriorCutout in apartment_1k.tscn
## (read as text: the level's scripts need autoloads that --script mode does not load).
func _bath_box() -> AABB:
	var text: String = FileAccess.get_file_as_string("res://scenes/world/apartment_1k.tscn")
	var numbers: Array[PackedStringArray] = []
	for key: String in ["ApartmentInterior", "BathInteriorCutout"]:
		var header: int = text.find('[node name="%s"' % key)
		var line_start: int = text.find("transform = Transform3D(", header)
		var line_end: int = text.find(")", line_start)
		numbers.append(text.substr(line_start, line_end - line_start).get_slice("(", 1).split(","))
	var header2: int = text.find('[node name="BathInteriorCutout"')
	var size_start: int = text.find("size = Vector3(", header2)
	var size_end: int = text.find(")", size_start)
	var size_n: PackedStringArray = text.substr(size_start, size_end - size_start).get_slice("(", 1).split(",")
	var centre: Vector3 = Vector3(numbers[1][9].to_float(), numbers[1][10].to_float(), numbers[1][11].to_float()) \
			+ Vector3(numbers[0][9].to_float(), numbers[0][10].to_float(), numbers[0][11].to_float())
	var size: Vector3 = Vector3(size_n[0].to_float(), size_n[1].to_float(), size_n[2].to_float())
	return AABB(centre - size * 0.5, size)


## #181: the red glow must not light the bathroom (washroom and shower) through its wall.
func test_glow_does_not_light_the_bathroom() -> void:
	var glow: FireGlow = GlowScene.instantiate()
	_add(glow)
	var bath: AABB = _bath_box()
	check(bath.size.x > 3.0 and bath.size.z > 2.0, "bathroom read from the level")
	var lit: int = 0
	for ix: int in 11:
		for iy: int in 5:
			for iz: int in 11:
				var p: Vector3 = bath.position + bath.size * Vector3(ix / 10.0, iy / 4.0, iz / 10.0)
				if glow.lights_point(p):
					lit += 1
	check_eq(lit, 0, "no point of the bathroom is in the glow")
	check(glow.lights_point(glow.window_target.position), "the window is lit")
	check(glow.lights_point(Vector3(2.3, 1.0, 0.0)), "the main room by the window is lit")
	check(glow.lights_point(Vector3(2.8, 0.1, 2.3)), "the balcony floor is lit")
	glow.free()
