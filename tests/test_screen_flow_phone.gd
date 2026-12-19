extends "res://tests/unit_test_base.gd"
## The smartphone flow pieces that run without a scene (Screen 11, #12): the phone
## flashlight on the player camera, and the phone key in the shortcut bar and Guide.


func test_flashlight_is_created_on_first_use() -> void:
	var camera: Camera3D = Camera3D.new()
	check(PhoneFlashlight.get_light(camera) == null, "no light before first use")
	PhoneFlashlight.set_on(camera, false)
	check(PhoneFlashlight.get_light(camera) == null, "turning off creates no light")
	PhoneFlashlight.set_on(camera, true)
	var light: SpotLight3D = PhoneFlashlight.get_light(camera)
	check(light != null, "light created when turned on")
	if light != null:
		check(light.visible, "light is on")
		check(not light.shadow_enabled, "no shadows (WebGL light budget)")
		check(light.spot_range <= 8.0, "short range")
		check_eq(light.light_bake_mode, Light3D.BAKE_DISABLED, "not baked")
	camera.free()


func test_flashlight_toggles_one_light() -> void:
	var camera: Camera3D = Camera3D.new()
	PhoneFlashlight.set_on(camera, true)
	PhoneFlashlight.set_on(camera, false)
	PhoneFlashlight.set_on(camera, true)
	check_eq(camera.get_child_count(), 1, "one light only")
	var light: SpotLight3D = PhoneFlashlight.get_light(camera)
	check(light != null and light.visible, "on again")
	PhoneFlashlight.set_on(camera, false)
	check(light != null and not light.visible, "off again")
	camera.free()


func test_flashlight_ignores_missing_camera() -> void:
	PhoneFlashlight.set_on(null, true)
	check(PhoneFlashlight.get_light(null) == null, "no camera, no light")


func test_phone_key_hints() -> void:
	check_eq(InputLabels.for_action(&"phone_toggle"), "Up", "phone key name")
	check(GameText.has_text("screen.guide.phone"), "guide row text")
	var bar: String = GameText.format("screen.shortcut_bar", ["P", "B", "G", "M", InputLabels.for_action(&"phone_toggle")])
	check(bar.ends_with("[Up] Phone"), "shortcut bar shows the phone key")
