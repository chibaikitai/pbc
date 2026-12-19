class_name ShelfItemProp
extends Interactable
## One small object on the bookshelf (plush, photo frame, a book...) that the player can take out.
##
## [E] Take Out -> the player's hand reaches out and the object flies into it and is carried in
## front of the camera. Aim at the shelf (or another item) and press [E] again to put it back
## exactly where it was; press [T] to put it in the bag, which removes it from the world for good.
## [R] takes the most recently bagged item back out of the bag into the hand (see
## `BookshelfProp`). Only one item is held at a time. The hand is the player's `FirstPersonHand`; without one the
## item still works, it just floats at a fixed spot.
## Bagged items are recorded in `bagged_ids` and, when the item has a catalog entry (ItemCatalog),
## also added to `PackingInventory` so the packing screen can show and place them.
## Items are built at runtime by `BookshelfProp` from the shelf model; nothing here touches
## GameState fields.

signal taken
signal put_back
signal bagged
## Emitted when [T] is pressed for an item whose catalog entry is already in the bag (one per kind).
signal bag_refused
## [F] pressed while this item is in the hand (flashlight, first aid kit, mobile battery...).
signal used

const FALLBACK_ANCHOR: Vector3 = Vector3(0.2, -0.16, -0.6)  # camera space, no hand
const STASH_ANCHOR: Vector3 = Vector3(0.40, -0.62, -0.38)  # camera space, bag is below the screen
const HOLD_TILT_FLAT_DEG: float = 65.0
const HOLD_YAW_DEG: float = -20.0
const COLLISION_MARGIN: float = 0.01
const MAX_HOLD_SIZE: float = 0.16  # metres: longer items are carried scaled down
const AIM_GRACE_MSEC: int = 250  # the prompt is refreshed every frame while it is aimed at
const TAKE_RANGE: float = 0.9  # horizontal metres, camera -> item: the player has to step up to the shelf
const PUT_BACK_RANGE: float = 1.1  # horizontal metres, camera -> the held item's shelf spot
const REACH_SECONDS: float = 0.16
const FLY_SECONDS: float = 0.32
const BAG_SECONDS: float = 0.3

static var held: ShelfItemProp = null
## The item whose take prompt was shown last (the one the player is looking at) and when.
static var aimed: ShelfItemProp = null
static var _aimed_msec: int = 0
## True while an item is flying between the shelf, the hand and the bag.
static var busy: bool = false
## IDs (snake_case of the display name, e.g. "dinosaur_plush") of everything put in the bag.
static var bagged_ids: Array[String] = []
const GROUP: StringName = &"shelf_item_props"
## The bagged items themselves (kept out of the scene tree), most recent last.
static var bag_contents: Array[ShelfItemProp] = []

var item_name: String = "Item"
## ItemCatalog ID of this object; empty means "derive it from the display name".
var item_id: String = ""
## What [F] does with the held item ("Turn On Light"); empty = nothing to do.
var use_label: String = ""
var take_prompt: String = ""
var put_back_prompt: String = ""

var _visual: Node3D = null  # the mesh (or whole model) that is shown and carried
var _shape: CollisionShape3D = null
var _aabb: AABB = AABB()
var _home_parent: Node = null
var _home_transform: Transform3D = Transform3D.IDENTITY
var _camera: Camera3D = null
var _hand: FirstPersonHand = null
var _hold_basis: Basis = Basis.IDENTITY
var _hold_offset: Vector3 = Vector3.ZERO  # shifts big items so the hand stays in front of them
var _reachable: bool = true  # false while a closed drawer or door hides the item
var _attached: bool = false  # true once the item sits in the hand and follows it
## Where fallen things may land (x, z): inside the walls of the main room.
const FALL_MIN: Vector2 = Vector2(-1.9, -2.7)
const FALL_MAX: Vector2 = Vector2(1.9, 1.2)

## Set for items that stand for the same thing (bread and Calorie Friends are both "no-cook food"):
## once one of the kind is in the hand or in the bag, the others vanish from the room, so the
## player is not tempted to take a second one. They come back if the first one is put back.
var vanish_when_claimed: bool = false
var _vanished: bool = false
## The item lies inside a drawer, cabinet or fridge: it stays there when the quake comes.
var in_container: bool = false


## Wraps `mesh` (already a child of the shelf model) so it can be targeted and taken.
func setup(mesh: MeshInstance3D, display_name: String, take_text: String, put_back_text: String, catalog_item_id: String = "") -> void:
	_setup_visual(mesh, mesh.get_aabb(), display_name, take_text, put_back_text, catalog_item_id)


## Wraps a whole item model (several meshes under `model`, e.g. a flashlight) the same way.
## The model keeps its place under its parent; its box is the merged box of its visible meshes.
func setup_model(model: Node3D, display_name: String, take_text: String, put_back_text: String, catalog_item_id: String = "") -> void:
	var box: AABB = AABB()
	var first: bool = true
	var to_local: Transform3D = model.global_transform.affine_inverse()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var part: AABB = to_local * mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	_setup_visual(model, box, display_name, take_text, put_back_text, catalog_item_id)


func _setup_visual(visual: Node3D, box: AABB, display_name: String, take_text: String, put_back_text: String, catalog_item_id: String) -> void:
	item_name = display_name
	item_id = catalog_item_id
	take_prompt = take_text
	put_back_prompt = put_back_text
	_visual = visual
	_aabb = box
	_home_parent = visual.get_parent()
	_home_transform = visual.transform
	name = "Item_" + String(visual.name)
	add_to_group(GROUP)
	_home_parent.add_child(self)
	transform = _home_transform
	visual.reparent(self, false)
	visual.transform = Transform3D.IDENTITY
	_shape = CollisionShape3D.new()
	var shape_box := BoxShape3D.new()
	shape_box.size = _aabb.size + Vector3.ONE * COLLISION_MARGIN
	_shape.shape = shape_box
	_shape.position = _aabb.get_center()
	add_child(_shape)
	var lying_flat: bool = _aabb.size.y < _aabb.size.z * 0.5
	var view_height: float = _aabb.size.y
	if lying_flat:
		_hold_basis = Basis(Vector3.RIGHT, deg_to_rad(HOLD_TILT_FLAT_DEG))
		view_height = _aabb.size.z
	else:
		_hold_basis = Basis(Vector3.UP, deg_to_rad(HOLD_YAW_DEG))
	# Hold the item up and to the left of the palm, slightly behind it, so the fingers
	# are drawn over its edge instead of being buried inside it.
	_hold_offset = Vector3(-_aabb.size.x * 0.35, view_height * 0.30, -0.04)
	# Big things (manga stack, album, water case) are carried smaller, or they poke into the furniture.
	var longest: float = maxf(_aabb.size.x, maxf(_aabb.size.y, _aabb.size.z))
	var hold_scale: float = clampf(MAX_HOLD_SIZE / longest, 0.4, 1.0)
	_hold_basis = _hold_basis.scaled(Vector3.ONE * hold_scale)
	_hold_offset *= hold_scale


func get_prompt() -> String:
	if busy or GameState.current_phase != GameState.Phase.PREP:
		return ""
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and not inventory.held_id.is_empty():
		return ""
	if held != null:
		if not held.can_put_back():
			return ""
		var back_fmt: String = held.put_back_prompt if not held.put_back_prompt.is_empty() else GameText.get_text("prompt.item.put_back")
		return back_fmt % held.item_name
	if not _in_take_range():
		return ""
	var take_fmt: String = take_prompt if not take_prompt.is_empty() else GameText.get_text("prompt.item.take_out")
	aimed = self
	_aimed_msec = Time.get_ticks_msec()
	if inventory != null and inventory.has_backpack:
		return take_fmt % item_name + "   " + GameText.get_text("prompt.item.put_in_bag")
	return take_fmt % item_name


func interact(interactor: Node) -> void:
	if busy or GameState.current_phase != GameState.Phase.PREP:
		return
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and not inventory.held_id.is_empty():
		return
	if held != null:
		if held.can_put_back():
			held.return_to_shelf()
		return
	if not _in_take_range():
		return
	_take(interactor)
	super.interact(interactor)


func _input(event: InputEvent) -> void:
	if held == null and _bag_aimed_item(event):
		return
	if held == self and not busy and event.is_action_pressed("item_use") and not event.is_echo() \
			and GameState.current_phase == GameState.Phase.PREP and not use_label.is_empty():
		get_viewport().set_input_as_handled()
		used.emit()
		return
	if held == self and not busy and event.is_action_pressed("interact") and not event.is_echo() \
			and GameState.current_phase == GameState.Phase.PREP and can_put_back() and _put_back_target_free():
		get_viewport().set_input_as_handled()
		return_to_shelf()
		return
	if held != self or busy or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_T and event.physical_keycode != KEY_T:
		return
	if GameState.current_phase != GameState.Phase.PREP:
		return
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and (not inventory.has_backpack or (is_instance_valid(inventory.player) and not inventory.player.get("can_move"))):
		return
	get_viewport().set_input_as_handled()
	if inventory != null and inventory.blocks_item(catalog_id()):
		bag_refused.emit()  # the catalog holds one of each kind
		return
	put_in_bag()


## [E] puts the held item back wherever the player looks, unless the crosshair is on something
## else that answers [E] itself (a drawer, a door): that one gets the key.
func _put_back_target_free() -> bool:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory == null or not is_instance_valid(inventory.player):
		return true
	var target: Variant = inventory.player.get("current_target")
	return target == null or target is ShelfItemProp or target is BookshelfProp


## [T] while looking at an item that can be taken (the prompt is on screen): take it and put
## it straight into the bag. Returns true when the key was used.
func _bag_aimed_item(event: InputEvent) -> bool:
	if aimed != self or Time.get_ticks_msec() - _aimed_msec > AIM_GRACE_MSEC or busy:
		return false
	if not event is InputEventKey or not event.pressed or event.echo:
		return false
	if event.keycode != KEY_T and event.physical_keycode != KEY_T:
		return false
	if GameState.current_phase != GameState.Phase.PREP:
		return false
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory == null or not inventory.has_backpack or not is_instance_valid(inventory.player) \
			or not inventory.player.get("can_move") or not inventory.held_id.is_empty():
		return false
	get_viewport().set_input_as_handled()
	if inventory.blocks_item(catalog_id()):
		bag_refused.emit()  # the catalog holds one of each kind
		return true
	if not _in_take_range():
		return true
	taken.connect(put_in_bag, CONNECT_ONE_SHOT)
	_take(inventory.player)
	return true


func _process(_delta: float) -> void:
	if held == self and _attached and _camera != null:
		var anchor: Vector3 = _anchor_local()  # follow the hand
		var k: float = _clearance_scale(anchor)
		transform = Transform3D(_hold_basis.scaled(Vector3.ONE * k), anchor * k)
		if _hand != null:
			_hand.near_scale = k


## Furniture must never cut into the carried item. When something is closer to the camera than
## the item's far edge, the item is moved towards the camera and shrunk by the same factor: it
## looks exactly as before, but it is nearer than the obstacle, so the depth test cannot hide it.
func _clearance_scale(anchor: Vector3) -> float:
	var reach: float = anchor.length() + maxf(_aabb.size.x, maxf(_aabb.size.y, _aabb.size.z)) * 0.5 * _hold_basis.get_scale().x
	if reach <= 0.001:
		return 1.0
	var from: Vector3 = _camera.global_position
	var dir: Vector3 = (_camera.global_transform.basis * anchor).normalized()
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1)
	var node: Node = _camera
	while node != null and not node is CollisionObject3D:
		node = node.get_parent()
	if node is CollisionObject3D:
		query.exclude = [(node as CollisionObject3D).get_rid()]
	var hit: Dictionary = _camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0
	var distance: float = from.distance_to(hit["position"] as Vector3)
	return clampf((distance - 0.03) / reach, 0.25, 1.0)


## A closed drawer or cabinet hides the item: its collision is off, so it cannot be aimed at.
func set_reachable(on: bool) -> void:
	_reachable = on
	if _shape != null and held != self and not busy:
		_shape.disabled = not on or _vanished


## Hides (or shows again) every `vanish_when_claimed` item whose kind is already in the hand or
## in the bag. Called whenever the hand or the bag changes.
static func sync_claimed() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var claimed: Array[String] = bagged_ids.duplicate()
	if held != null and not held.catalog_id().is_empty():
		claimed.append(held.catalog_id())
	for node: Node in tree.get_nodes_in_group(GROUP):
		var item: ShelfItemProp = node as ShelfItemProp
		if item != null and item != held:
			item._set_vanished(item.vanish_when_claimed and claimed.has(item.catalog_id()))


func _set_vanished(on: bool) -> void:
	if on == _vanished:
		return
	_vanished = on
	visible = not on
	if _shape != null and not busy:
		_shape.disabled = on or not _reachable


## True when the camera is close enough to the held item's shelf spot to put it back.
func can_put_back() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_home_parent):
		return true
	var home_centre: Vector3 = (_home_parent.global_transform * _home_transform) * _aabb.get_center()
	return _flat_distance(camera.global_position, home_centre) <= PUT_BACK_RANGE


## Distance ignoring height (the eyes are far above the low shelves).
func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _in_take_range() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	return _flat_distance(camera.global_position, global_transform * _aabb.get_center()) <= TAKE_RANGE


## The item's ItemCatalog ID: the one set by the shelf, else the display name in snake_case.
func catalog_id() -> String:
	if not item_id.is_empty():
		return item_id
	return item_name.to_lower().replace(" ", "_")


## Changes how the item sits in the hand (e.g. a flashlight pointing forward).
func set_hold_basis(basis: Basis) -> void:
	_hold_basis = basis


func is_held() -> bool:
	return held == self


## True once the item sits in the hand (not while it flies to or from it).
func in_hand() -> bool:
	return held == self and _attached


## The model that is shown and carried (the mirror avatar copies it into its own hand).
func get_visual() -> Node3D:
	return _visual


## Draws the item only for the player's own camera while it is carried (render layer 12);
## the mirror shows the avatar's copy instead, which really sits in the avatar's hand.
func _set_first_person_only(on: bool) -> void:
	var bits: int = FirstPersonHand.FIRST_PERSON_LAYER_BIT if on else 1
	if _visual is GeometryInstance3D:
		(_visual as GeometryInstance3D).layers = bits
	for node: Node in _visual.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).layers = bits


## Puts the held item back on its shelf spot (also used when the phase changes).
func return_to_shelf() -> void:
	if held != self or busy:
		return
	busy = true
	_attached = false
	if _hand != null:
		_hand.go(&"reach", REACH_SECONDS)
	var start: Transform3D = transform
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		transform = start.interpolate_with(_home_in_camera_space(), t), 0.0, 1.0, FLY_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_finish_return)


## Removes the held item from the world and records it as packed in the bag.
func put_in_bag() -> void:
	if held != self or busy:
		return
	busy = true
	_attached = false
	bagged_ids.append(catalog_id())
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null:
		inventory.grant_item(catalog_id())  # ignored when the item has no catalog entry
	if _hand != null:
		_hand.go(&"stash", BAG_SECONDS)
	var start: Transform3D = transform
	var target: Transform3D = Transform3D(_hold_basis.scaled(Vector3.ONE * 0.2), STASH_ANCHOR)
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		transform = start.interpolate_with(target, t), 0.0, 1.0, BAG_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_finish_bag)


func _take(interactor: Node) -> void:
	_camera = interactor.get("camera") as Camera3D
	if _camera == null:
		return
	_hand = _camera.get_node_or_null("FirstPersonHand") as FirstPersonHand
	busy = true
	_attached = false
	_shape.disabled = true
	_set_shadows(false)
	_set_first_person_only(true)
	# Move the origin to the model's centre without moving the picture, then into camera space.
	var centre: Vector3 = _aabb.get_center()
	var world: Transform3D = global_transform * Transform3D(Basis.IDENTITY, centre)
	_visual.position = -centre
	get_parent().remove_child(self)
	_camera.add_child(self)
	global_transform = world
	held = self  # set after reparenting: leaving the tree clears `held`
	sync_claimed()
	if _hand != null:
		var hand_tween: Tween = _hand.go(&"reach", REACH_SECONDS)
		hand_tween.chain().tween_callback(func() -> void: _hand.go(&"hold", FLY_SECONDS - REACH_SECONDS))
	var start: Transform3D = transform
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		transform = start.interpolate_with(Transform3D(_hold_basis, _anchor_local()), t), 0.0, 1.0, FLY_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_attached = true
		busy = false
		taken.emit()
		if GameState.current_phase != GameState.Phase.PREP:
			return_to_shelf())  # the phase changed while the item was flying


func _finish_return() -> void:
	if _hand != null:
		_hand.near_scale = 1.0
	held = null
	get_parent().remove_child(self)
	_home_parent.add_child(self)
	transform = _home_transform
	_visual.position = Vector3.ZERO
	_set_shadows(true)
	_set_first_person_only(false)
	_shape.disabled = not _reachable
	busy = false
	sync_claimed()
	if _hand != null:
		_hand.go(&"rest", 0.25)
	put_back.emit()


func _finish_bag() -> void:
	if _hand != null:
		_hand.near_scale = 1.0
	busy = false
	get_parent().remove_child(self)  # _exit_tree clears `held`
	bag_contents.append(self)
	sync_claimed()
	bagged.emit()
	if _hand != null:
		_hand.go(&"rest", 0.3)


## Takes the item back out of the bag into the hand (bagged items are not in the scene tree).
func take_out_of_bag() -> void:
	if held != null or busy or not bag_contents.has(self) or _camera == null:
		return
	busy = true
	_attached = false
	bag_contents.erase(self)
	bagged_ids.pop_back()
	# A bagged item is not in the scene tree, so it has no get_tree() of its own.
	var inventory: PackingInventory = (Engine.get_main_loop() as SceneTree).get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null:
		inventory.remove_item(catalog_id())
	_camera.add_child(self)
	held = self
	sync_claimed()
	_set_first_person_only(true)
	var start: Transform3D = Transform3D(_hold_basis.scaled(Vector3.ONE * 0.2), STASH_ANCHOR)
	transform = start
	if _hand != null:
		_hand.appear_at(&"stash")
		var hand_tween: Tween = _hand.go(&"reach", REACH_SECONDS)
		hand_tween.chain().tween_callback(func() -> void: _hand.go(&"hold", FLY_SECONDS - REACH_SECONDS))
	var tween: Tween = create_tween()
	tween.tween_method(func(t: float) -> void:
		transform = start.interpolate_with(Transform3D(_hold_basis, _anchor_local()), t), 0.0, 1.0, FLY_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func() -> void:
		_attached = true
		busy = false
		taken.emit()
		if GameState.current_phase != GameState.Phase.PREP:
			return_to_shelf())


## Puts an item that is in the bag (outside the scene tree) back on its shelf spot.
func restore_to_shelf() -> void:
	if is_inside_tree() or not is_instance_valid(_home_parent):
		return
	bag_contents.erase(self)
	_home_parent.add_child(self)
	transform = _home_transform
	_visual.position = Vector3.ZERO
	_attached = false
	busy = false
	_set_shadows(true)
	_set_first_person_only(false)
	_shape.disabled = not _reachable


## Everything taken from the room but not put into a bag cell goes back where it was.
## `packed_ids` are the catalogue ids that were placed in the bag grid.
static func return_unpacked(packed_ids: Array[String]) -> Array[ShelfItemProp]:
	var returned: Array[ShelfItemProp] = []
	var packed: Array[String] = packed_ids.duplicate()
	for item: ShelfItemProp in bag_contents.duplicate():
		var id: String = item.catalog_id()
		if packed.has(id):
			packed.erase(id)  # this one went into the bag
			continue
		var at: int = bagged_ids.rfind(id)
		if at >= 0:
			bagged_ids.remove_at(at)
		item.restore_to_shelf()
		returned.append(item)
	sync_claimed()  # a returned bread brings its Calorie Friends back
	return returned


## The quake throws a loose item onto the floor (not the ones inside drawers and cabinets).
func fall_to_floor(floor_y: float, centre: Vector3, rng: RandomNumberGenerator) -> void:
	if in_container or not is_inside_tree() or held == self:
		return
	var from: Vector3 = global_position
	var inward: Vector3 = Vector3(centre.x - from.x, 0.0, centre.z - from.z).normalized()
	var side: Vector3 = inward.cross(Vector3.UP)
	var spot: Vector3 = Vector3(from.x, floor_y, from.z) + inward * rng.randf_range(0.2, 1.0) \
			+ side * rng.randf_range(-0.5, 0.5)
	spot.x = clampf(spot.x, FALL_MIN.x, FALL_MAX.x)
	spot.z = clampf(spot.z, FALL_MIN.y, FALL_MAX.y)
	var lay: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(90.0 if rng.randf() < 0.7 else rng.randf_range(0.0, 40.0)))
	global_transform = Transform3D(lay, spot)
	# Lower it until its lowest point rests on the floor.
	var lowest: float = INF
	for node: Node in _visual.find_children("*", "MeshInstance3D", true, false) + [_visual]:
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if mesh_node == null or not mesh_node.is_visible_in_tree():
			continue
		var box: AABB = mesh_node.global_transform * mesh_node.get_aabb()
		lowest = minf(lowest, box.position.y)
	if lowest < INF:
		global_position.y += floor_y - lowest
	_shape.disabled = true  # a thing on the floor is only scenery now


## Frees every bagged item (a new apartment is a new run).
static func clear_bag() -> void:
	for item: ShelfItemProp in bag_contents:
		if is_instance_valid(item) and not item.is_inside_tree():
			item.free()
	bag_contents.clear()
	bagged_ids.clear()
	sync_claimed()


## The carried item's centre in camera space: the palm anchor, or a fixed spot with no hand.
func _anchor_local() -> Vector3:
	if _hand != null:
		return _camera.global_transform.affine_inverse() * _hand.anchor_position_unscaled() + _hold_offset
	return FALLBACK_ANCHOR


## Turns the shadows of the item's meshes on or off (a carried item should not shadow the room).
func _set_shadows(on: bool) -> void:
	var setting: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON \
		if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _visual is GeometryInstance3D:
		(_visual as GeometryInstance3D).cast_shadow = setting
	for node: Node in _visual.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = setting


## Where the item's centre has to be (in camera space) to sit at its shelf spot.
func _home_in_camera_space() -> Transform3D:
	var home_world: Transform3D = _home_parent.global_transform * _home_transform
	home_world = home_world * Transform3D(Basis.IDENTITY, _aabb.get_center())
	return _camera.global_transform.affine_inverse() * home_world


func _exit_tree() -> void:
	if held == self:
		if _hand != null and is_instance_valid(_hand):
			_hand.near_scale = 1.0
		held = null
		busy = false
