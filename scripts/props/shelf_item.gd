class_name ShelfItemProp
extends Interactable
## One small object on the bookshelf (plush, photo frame, a book...) that the player can take out.
##
## [E] Take Out -> the object is held in front of the camera. Aim at the shelf (or another item)
## and press [E] again to put it back exactly where it was; press [B] to put it in the bag, which
## removes it from the world for good. Only one item is held at a time.
## Bagged items are only recorded in `bagged_ids` for now (the bag screen is still a placeholder).
## Items are built at runtime by `BookshelfProp` from the shelf model; nothing here touches
## GameState fields.

signal taken
signal put_back
signal bagged

const HOLD_POSITION: Vector3 = Vector3(0.2, -0.16, -0.6)
const HOLD_TILT_FLAT_DEG: float = 65.0
const HOLD_YAW_DEG: float = -20.0
const COLLISION_MARGIN: float = 0.01

static var held: ShelfItemProp = null
## IDs (snake_case of the display name, e.g. "dinosaur_plush") of everything put in the bag.
static var bagged_ids: Array[String] = []

var item_name: String = "Item"
var take_prompt: String = "[E] Take Out %s"
var put_back_prompt: String = "[E] Put Back %s"

var _mesh: MeshInstance3D = null
var _shape: CollisionShape3D = null
var _aabb: AABB = AABB()
var _home_parent: Node = null
var _home_transform: Transform3D = Transform3D.IDENTITY


## Wraps `mesh` (already a child of the shelf model) so it can be targeted and taken.
func setup(mesh: MeshInstance3D, display_name: String, take_text: String, put_back_text: String) -> void:
	item_name = display_name
	take_prompt = take_text
	put_back_prompt = put_back_text
	_mesh = mesh
	_aabb = mesh.get_aabb()
	_home_parent = mesh.get_parent()
	_home_transform = mesh.transform
	name = "Item_" + String(mesh.name)
	_home_parent.add_child(self)
	transform = _home_transform
	mesh.reparent(self, false)
	mesh.transform = Transform3D.IDENTITY
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _aabb.size + Vector3.ONE * COLLISION_MARGIN
	_shape.shape = box
	_shape.position = _aabb.get_center()
	add_child(_shape)


func get_prompt() -> String:
	if GameState.current_phase != GameState.Phase.PREP:
		return ""
	if held != null:
		return put_back_prompt % held.item_name
	return take_prompt % item_name


func interact(interactor: Node) -> void:
	if GameState.current_phase != GameState.Phase.PREP:
		return
	if held != null:
		held.return_to_shelf()
		return
	_take(interactor)
	super.interact(interactor)


func _input(event: InputEvent) -> void:
	if held != self or not event.is_action_pressed("bag_toggle") or event.is_echo():
		return
	if GameState.current_phase != GameState.Phase.PREP:
		return
	get_viewport().set_input_as_handled()
	put_in_bag()


## Removes the held item from the world and records it as packed in the bag.
func put_in_bag() -> void:
	if held != self:
		return
	bagged_ids.append(item_name.to_lower().replace(" ", "_"))
	bagged.emit()
	queue_free()  # _exit_tree clears `held`


func is_held() -> bool:
	return held == self


## Puts the held item back on its shelf spot (also used when the phase changes).
func return_to_shelf() -> void:
	if held != self:
		return
	held = null
	if is_instance_valid(_home_parent):
		get_parent().remove_child(self)
		_home_parent.add_child(self)
		transform = _home_transform
	_mesh.position = Vector3.ZERO
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_shape.disabled = false
	put_back.emit()


func _take(interactor: Node) -> void:
	var camera: Camera3D = interactor.get("camera") as Camera3D
	if camera == null:
		return
	_shape.disabled = true
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.position = -_aabb.get_center()  # centre the model on the hold point
	get_parent().remove_child(self)
	camera.add_child(self)
	held = self  # set after reparenting: leaving the tree clears `held`
	var lying_flat: bool = _aabb.size.y < _aabb.size.z * 0.5
	var hold_basis: Basis
	if lying_flat:
		hold_basis = Basis(Vector3.RIGHT, deg_to_rad(HOLD_TILT_FLAT_DEG))
	else:
		hold_basis = Basis(Vector3.UP, deg_to_rad(HOLD_YAW_DEG))
	transform = Transform3D(hold_basis, HOLD_POSITION)
	taken.emit()


func _exit_tree() -> void:
	if held == self:
		held = null
