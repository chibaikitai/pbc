extends "res://tests/unit_test_base.gd"
## Playtest fixes: no prompt on the bed (#159), the home fire says "your room" (#160) and the
## mirror copy of a held item stays off the first-person view (#161).

const BedScript: GDScript = preload("res://scripts/props/bed_sleep.gd")


func test_bed_never_shows_a_prompt() -> void:
	var bed: Interactable = BedScript.new() as Interactable
	check_eq(bed.get_prompt(), "", "aiming at the bed shows nothing")
	check(not GameText.has_text("prompt.bed.sleep"), "the unused sleep prompt is gone")
	check_eq(GameText.get_text("prompt.bed.wake"), "[E] Get Up", "getting up still has a prompt")
	bed.free()


func test_home_fire_says_your_room() -> void:
	var seen: String = GameText.get_text("screen.home_fire.seen")
	check(seen.contains("That is your room!"), "the fire line says your room")
	check(not seen.contains("apartment"), "the fire line no longer says apartment")
	for cause: StringName in [&"BREAKER", &"GAS", &"BOTH"]:
		var mission: String = ScreenTexts.PROFILE_LEAK_MISSIONS[cause]
		check(mission.contains("Your room caught fire"), "%s profile mission says your room" % cause)


func test_set_layers_includes_a_single_mesh_root() -> void:
	var root := MeshInstance3D.new()
	root.layers = FirstPersonHand.FIRST_PERSON_LAYER_BIT
	var child := MeshInstance3D.new()
	root.add_child(child)
	HumanRig.set_layers(root, 1024)
	check_eq(root.layers, 1024, "the root mesh moves to the mirror layer")
	check_eq(child.layers, 1024, "children too")
	check_eq(root.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "root casts no shadow")
	root.free()
