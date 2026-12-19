extends "res://tests/unit_test_base.gd"
## Chest of drawers (scenes/props/chest_drawers.tscn): seven drawers that slide out
## one at a time, and the SlidingDrawer prompts from GameText.

const CHEST: PackedScene = preload("res://scenes/props/chest_drawers.tscn")
const NAMES: Array[String] = ["Drawer0", "Drawer1", "Drawer2", "Drawer3", "Drawer4", "Drawer5", "Drawer6"]


func _drawer(chest: Node, drawer_name: String) -> SlidingDrawer:
	return chest.get_node("Model/%s/DrawerBody" % drawer_name) as SlidingDrawer


## The scene outside the tree: run _ready by hand, as the tree would.
func _chest() -> Node3D:
	var chest: Node3D = CHEST.instantiate() as Node3D
	for drawer_name: String in NAMES:
		_drawer(chest, drawer_name)._ready()
	return chest


func test_seven_drawers_on_the_interact_layer() -> void:
	var chest: Node3D = _chest()
	check(chest is StaticBody3D, "root is a static body")
	check_eq((chest as StaticBody3D).collision_layer, 1, "carcass on the world layer")
	for drawer_name: String in NAMES:
		var drawer: SlidingDrawer = _drawer(chest, drawer_name)
		check(drawer != null, drawer_name + " has a SlidingDrawer")
		# Hit by the player's ray (layer 2), does not block the player (layer 1 off).
		check_eq(drawer.collision_layer, 2, drawer_name + " layer")
		check(drawer.slide_distance >= 0.25 and drawer.slide_distance <= 0.35, drawer_name + " pull distance")
		# Only the two bottom drawers hold clothes; the others hold emergency gear placed in the scene.
		var has_clothes: bool = drawer.get_parent().get_node_or_null(drawer_name + "Contents") != null
		check_eq(has_clothes, drawer_name in ["Drawer5", "Drawer6"], drawer_name + " clothes")
	chest.free()


func test_each_drawer_toggles_on_its_own() -> void:
	var chest: Node3D = _chest()
	# The runner works before the root enters the tree, so tweens never run: slide
	# without animation (the in-game tween ends at the same position).
	for drawer_name: String in NAMES:
		_drawer(chest, drawer_name).animate = false
	var closed_z: Array[float] = []
	for drawer_name: String in NAMES:
		closed_z.append((chest.get_node("Model/" + drawer_name) as Node3D).position.z)
	var target: SlidingDrawer = _drawer(chest, "Drawer2")
	target.interact(null)
	check(target.is_open, "Drawer2 opens")
	for drawer_name: String in NAMES:
		if drawer_name != "Drawer2":
			check(not _drawer(chest, drawer_name).is_open, drawer_name + " stays closed")
	var pivot: Node3D = chest.get_node("Model/Drawer2") as Node3D
	check(absf(pivot.position.z - (closed_z[2] + target.slide_distance)) < 0.001, "Drawer2 slid out")
	for i: int in NAMES.size():
		if i != 2:
			var other: Node3D = chest.get_node("Model/" + NAMES[i]) as Node3D
			check_eq(other.position.z, closed_z[i], NAMES[i] + " did not move")
	target.interact(null)
	check(not target.is_open, "Drawer2 closes")
	check(absf(pivot.position.z - closed_z[2]) < 0.001, "Drawer2 back in")
	chest.free()


func test_drawer_prompts_come_from_game_text() -> void:
	var chest: Node3D = _chest()
	var drawer: SlidingDrawer = _drawer(chest, "Drawer0")
	check_eq(drawer.get_prompt(), GameText.get_text("prompt.drawer.open"), "open prompt")
	check_eq(drawer.get_prompt(), "[E] Open Drawer", "same text as before")
	drawer.is_open = true
	check_eq(drawer.get_prompt(), "[E] Close Drawer", "close prompt")
	chest.free()
