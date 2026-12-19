extends "res://tests/unit_test_base.gd"
## The nearby-fire text (Screen 12, #13): one line, a finished signal at the end, and the red
## window glow (FireGlow).

const ScreenScene: PackedScene = preload("res://scenes/ui/fire_announcement_screen.tscn")
const GlowScene: PackedScene = preload("res://scenes/props/fire_glow.tscn")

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
	check_eq(screen.subtitle_label.text, GameText.get_text("screen.fire_notice"), "text")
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
	check(glow.light.omni_range <= 4.8, "tight range")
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
	check(not glow.haze.visible, "haze hidden after stop")
	glow.free()
