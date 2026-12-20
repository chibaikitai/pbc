class_name QuakeAftermath
extends Node3D
## The room before and after the quake (created by test_room.gd).
##
## Before: walking into the flat takes the player's shoes off; they stay on the genkan floor.
## After the quake (MITIGATION): the glass mug breaks, the full-length mirror cracks and falls over,
## glass lies on the floor and
## the loose things (shelf items, desk items, anything not in a drawer) lie on the floor. Things cannot be taken any more
## (ShelfItemProp refuses outside PREP). The glass patches leave a clear way from the bed to the
## genkan, and the middle of the room stays free of glass (keep it so when moving a patch);
## stepping on one without shoes hurts, and the first time is recorded (GameState.stepped_on_glass).

const SHOES_SCENE: PackedScene = preload("res://scenes/props/shoes.tscn")
const GLASS_PATCH_SCRIPT: GDScript = preload("res://scripts/world/glass_patch.gd")

const SHOES_POSITION: Vector3 = Vector3(-0.5, 0.1, -3.75)
## Glass on the floor: centre (x, z), size (x, z), seed.
const PATCHES: Array[Dictionary] = [
	{"centre": Vector2(-1.75, -0.15), "size": Vector2(0.8, 0.9), "seed": 3},
	{"centre": Vector2(-1.45, 0.5), "size": Vector2(0.45, 0.4), "seed": 8},
	{"centre": Vector2(0.62, 0.4), "size": Vector2(0.5, 0.4), "seed": 5},
]
const FLOOR_Y: float = 0.1
const MIRROR_PATH: NodePath = ^"Props/MainRoom/FullLengthMirror/Mirror"
const MIRROR_STAND_PATH: NodePath = ^"Props/MainRoom/FullLengthMirror"
const MUG_PATH: NodePath = ^"Items/glass_mug"
const BOOKSHELF_PATH: NodePath = ^"Props/MainRoom/Bookshelf"
## Loose things fall towards this point (the middle of the room).
const ROOM_CENTRE: Vector3 = Vector3(0.0, 0.1, -0.8)
const CRACK_COLOR: Color = Color(0.93, 0.97, 1.0, 0.85)

var _patches: Array[GlassPatch] = []
var _broken: bool = false
var _unpacked_returned: bool = false


func _ready() -> void:
	var shoes: Node3D = SHOES_SCENE.instantiate() as Node3D
	shoes.name = "Shoes"
	add_child(shoes)
	shoes.position = SHOES_POSITION
	shoes.rotation.y = PI  # toes towards the front door
	for spec: Dictionary in PATCHES:
		var patch: GlassPatch = GLASS_PATCH_SCRIPT.new() as GlassPatch
		patch.size = spec["size"] as Vector2
		patch.seed_value = spec["seed"] as int
		patch.shard_count = int((spec["size"] as Vector2).x * (spec["size"] as Vector2).y * 130.0) + 16
		add_child(patch)
		var centre: Vector2 = spec["centre"] as Vector2
		patch.position = Vector3(centre.x, FLOOR_Y, centre.y)
		_patches.append(patch)
	GameState.phase_changed.connect(_on_phase_changed)
	GameState.state_changed.connect(_on_state_changed)
	for arrival: Node in get_tree().get_nodes_in_group(HomeArrival.GROUP):
		arrival.connect(&"arrived", _on_home_arrived)
	_on_phase_changed.call_deferred(GameState.current_phase)


func _on_home_arrived() -> void:
	if GameState.shoes_off or GameState.wore_shoes or GameState.current_phase != GameState.Phase.PREP:
		return
	GameState.take_off_shoes()
	ShoesProp.show_notice(get_parent().get_node_or_null(^"Player"), "notice.shoes.off")


func _on_phase_changed(phase: GameState.Phase) -> void:
	if phase == GameState.Phase.PREP:
		return
	if phase == GameState.Phase.QUAKE:
		return
	if not _broken:
		_break_things()


func _break_things() -> void:
	_broken = true
	var root: Node = get_parent()
	var mug: Node3D = root.get_node_or_null(MUG_PATH) as Node3D
	if mug != null:
		mug.visible = false
		var mug_item: ShelfItemProp = mug.find_child("Item_*", true, false) as ShelfItemProp
		if mug_item != null:
			mug_item.visible = false
			mug_item.set_reachable(false)
	var mirror: Node3D = root.get_node_or_null(MIRROR_PATH) as Node3D
	if mirror != null:
		_add_cracks(mirror)
	var stand: FullLengthMirror = root.get_node_or_null(MIRROR_STAND_PATH) as FullLengthMirror
	if stand != null:
		stand.fall_over()
	_drop_loose_things(root)
	for patch: GlassPatch in _patches:
		patch.activate()


## Everything that was not taken, or was taken but not put into the bag, falls to the floor,
## except what lies inside drawers, cabinets and the fridge.
func _drop_loose_things(root: Node) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	for node: Node in root.find_children("*", "", true, false):
		var item: ShelfItemProp = node as ShelfItemProp
		if item != null and item.visible:
			item.fall_to_floor(FLOOR_Y, ROOM_CENTRE, rng)


## What the player took but did not put into a bag cell goes back to where it was.
func _on_state_changed() -> void:
	if GameState.bag_packed and not _unpacked_returned:
		_unpacked_returned = true
		_return_unpacked()


func _return_unpacked() -> void:
	var packed: Array[String] = GameState.packed_items.duplicate()
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	for item: ShelfItemProp in ShelfItemProp.return_unpacked(packed):
		if inventory != null:
			inventory.remove_item(item.catalog_id())


## Crack lines on the mirror: rays out of an impact point and two rings around it, drawn as thin
## quads in front of the glass (the glass keeps its reflection under them).
func _add_cracks(mirror: Node3D) -> void:
	var impact: Vector2 = Vector2(0.03, 0.18)
	var verts: PackedVector3Array = PackedVector3Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for i: int in 11:
		var angle: float = TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
		var length: float = rng.randf_range(0.35, 0.9)
		var point: Vector2 = impact
		var heading: float = angle
		var steps: int = 5
		for s: int in steps:
			heading += rng.randf_range(-0.35, 0.35)
			var next: Vector2 = point + Vector2(cos(heading), sin(heading)) * (length / steps)
			next.x = clampf(next.x, -0.17, 0.17)
			next.y = clampf(next.y, -0.75, 0.75)
			_add_segment(verts, point, next, 0.0035 * (1.0 - float(s) / steps * 0.6))
			point = next
	for radius: float in [0.07, 0.16]:
		var previous: Vector2 = impact + Vector2(radius, 0.0)
		for k: int in range(1, 13):
			var a: float = TAU * k / 12.0
			var next: Vector2 = impact + Vector2(cos(a), sin(a)) * radius * rng.randf_range(0.9, 1.1)
			_add_segment(verts, previous, next, 0.0025)
			previous = next
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = CRACK_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	var cracks: MeshInstance3D = MeshInstance3D.new()
	cracks.name = "Cracks"
	cracks.mesh = mesh
	cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cracks.position = Vector3(0.0, 0.0, 0.006)
	mirror.add_child(cracks)


static func _add_segment(verts: PackedVector3Array, from: Vector2, to: Vector2, width: float) -> void:
	var side: Vector2 = (to - from).orthogonal().normalized() * width
	var quad: Array[Vector2] = [from - side, from + side, to + side, to - side]
	for index: int in [0, 1, 2, 0, 2, 3]:
		verts.append(Vector3(quad[index].x, quad[index].y, 0.0))
