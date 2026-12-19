extends "res://tests/unit_test_base.gd"
## The nearby-fire announcement (Screen 12, #13): subtitles in order, about 3 s each, a
## finished signal at the end, and the red window glow (FireGlow).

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


func test_every_subtitle_has_english_text() -> void:
	check_eq(FireAnnouncementScreen.LINE_KEYS.size(), 6, "six subtitles")
	for key: String in FireAnnouncementScreen.LINE_KEYS:
		check(GameText.has_text(key), "text for %s" % key)
	check(GameText.get_text("screen.fire_announcement.3").contains("fire"), "says there is a fire")
	check(not GameText.get_text("screen.fire_announcement.5").to_lower().contains("stairs"),
			"no hint about the stairs (team decision)")
	check(not GameText.get_text("screen.fire_announcement.5").to_lower().contains("elevator"),
			"no hint about the elevator (team decision)")


func test_subtitles_play_in_order_and_finish() -> void:
	_finished_count = 0
	var screen: FireAnnouncementScreen = ScreenScene.instantiate()
	_add(screen)
	screen.finished.connect(_on_finished)
	check(not screen.is_playing(), "not playing before start")
	screen.start()
	check(screen.is_playing(), "playing after start")
	check_eq(screen.current_line(), 0, "first line")
	check_eq(screen.subtitle_label.text, GameText.get_text("screen.fire_announcement.1"), "first subtitle text")
	for index: int in range(1, FireAnnouncementScreen.LINE_KEYS.size()):
		screen.advance(screen.line_seconds(index - 1) - 0.1)
		check_eq(screen.current_line(), index - 1, "line %d still shown before its time" % (index - 1))
		screen.advance(0.2)
		check_eq(screen.current_line(), index, "moved on to line %d" % index)
	check_eq(_finished_count, 0, "not finished while the last line is shown")
	screen.advance(screen.line_seconds(FireAnnouncementScreen.LINE_KEYS.size() - 1) + 0.1)
	check_eq(_finished_count, 1, "finished once after the last line")
	check(not screen.is_playing(), "stopped")
	check(not screen.visible, "hidden after the end")
	check(screen.line_player.stream == null, "audio cleared at the end")
	screen.advance(10.0)
	check_eq(_finished_count, 1, "no second finished signal")
	screen.free()


func test_every_line_has_a_clip() -> void:
	check_eq(FireAnnouncementScreen.CLIP_PATHS.size(), FireAnnouncementScreen.LINE_KEYS.size(),
			"one clip path per subtitle")
	var screen: FireAnnouncementScreen = ScreenScene.instantiate()
	_add(screen)
	check_eq(screen.clips.size(), FireAnnouncementScreen.LINE_KEYS.size(), "one clip slot per subtitle")
	for index: int in FireAnnouncementScreen.CLIP_PATHS.size():
		var path: String = FireAnnouncementScreen.CLIP_PATHS[index]
		check(path.begins_with("res://assets/audio/fire/"), "clip %d under assets/audio/fire" % index)
		check(ResourceLoader.exists(path), "clip exists: %s" % path)
		check(screen.clips[index] != null, "clip %d loaded" % index)
	screen.free()


## Timing follows each clip's length (plus LINE_GAP) and never drops below LINE_SECONDS;
## a missing clip falls back to LINE_SECONDS. No audio is played.
func test_line_timing_uses_clip_length() -> void:
	var screen: FireAnnouncementScreen = ScreenScene.instantiate()
	_add(screen)
	for index: int in screen.clips.size():
		var stream: AudioStream = screen.clips[index]
		if stream == null:
			continue
		check_eq(screen.line_seconds(index),
				maxf(FireAnnouncementScreen.LINE_SECONDS, stream.get_length() + FireAnnouncementScreen.LINE_GAP),
				"line %d timed by its clip" % index)
		check(screen.line_seconds(index) >= FireAnnouncementScreen.LINE_SECONDS, "line %d long enough to read" % index)
	# A 5 s clip keeps its subtitle up for 5 s + gap; a 1 s clip for LINE_SECONDS.
	screen.clips[1] = _silent_clip(5.0)
	screen.clips[2] = _silent_clip(1.0)
	screen.clips[3] = null
	check(absf(screen.line_seconds(1) - (5.0 + FireAnnouncementScreen.LINE_GAP)) < 0.01, "long clip sets the time")
	check_eq(screen.line_seconds(2), FireAnnouncementScreen.LINE_SECONDS, "short clip: at least LINE_SECONDS")
	check_eq(screen.line_seconds(3), FireAnnouncementScreen.LINE_SECONDS, "missing clip: LINE_SECONDS")
	screen.start()
	check_eq(screen.line_player.stream, screen.clips[0], "alarm clip with the first subtitle")
	screen.advance(screen.line_seconds(0) + 0.01)
	check_eq(screen.current_line(), 1, "second line")
	check_eq(screen.line_player.stream, screen.clips[1], "its clip goes with the second subtitle")
	screen.advance(screen.line_seconds(1) - 0.1)
	check_eq(screen.current_line(), 1, "second line stays while its long clip plays")
	screen.advance(0.2)
	screen.advance(screen.line_seconds(2) + 0.01)
	check_eq(screen.current_line(), 3, "fourth line")
	check(screen.line_player.stream == null, "missing clip: silent line")
	screen.stop()
	check(not screen.is_playing(), "stop() ends the announcement")
	check(screen.line_player.stream == null, "stop() clears the audio")
	check(not screen.line_player.playing, "no audio after stop()")
	screen.free()


func _silent_clip(seconds: float) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var data: PackedByteArray = PackedByteArray()
	data.resize(int(seconds * 22050.0) * 2)
	wav.data = data
	return wav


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
