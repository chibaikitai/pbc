extends "res://tests/unit_test_base.gd"

const SCENE: PackedScene = preload("res://scenes/ui/injury_vignette.tscn")


func _make() -> InjuryVignette:
	var v: InjuryVignette = SCENE.instantiate() as InjuryVignette
	Engine.get_main_loop().root.add_child(v)
	return v


func test_starts_hidden() -> void:
	var v: InjuryVignette = _make()
	check(not v.is_injured(), "starts not injured")
	check(not (v.get_node("%Border") as ColorRect).visible, "starts hidden")
	v.free()


func test_on_off() -> void:
	var v: InjuryVignette = _make()
	v.set_injured(true, false)
	check(v.is_injured(), "injured on")
	check((v.get_node("%Border") as ColorRect).visible, "visible when on")
	v.set_injured(false)
	check(not (v.get_node("%Border") as ColorRect).visible, "hidden when off")
	v.free()


func test_layer_and_mouse_filter() -> void:
	var v: InjuryVignette = _make()
	check_eq(v.layer, 1, "HUD layer")
	check_eq((v.get_node("%Border") as ColorRect).mouse_filter, Control.MOUSE_FILTER_IGNORE, "ignores mouse")
	v.free()
