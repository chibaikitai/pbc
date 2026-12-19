class_name ItemPickup
extends Interactable
## One of the 29 candidate items (ItemCatalog) lying in the room (Screen 04, #5).
##
## Aim at it and press [E] ("[E] Take <Item Name>"): GameState records the item as found
## (once per run, `GameState.discover_item`) and the item leaves the room, so it cannot be
## taken twice. Screen 06 (bag packing, #7) offers the found items; the [B] Bag overlay
## lists them.
##
## The item can be drawn by meshes that are already part of a furniture model (`model` +
## `mesh_names`, e.g. the folded clothes on the clothes rack): they are hidden when taken and
## the collision box is fitted around them at runtime. A pickup with its own model can instead
## put MeshInstance3D children under this node; then the scene's box is used as it is.
## An item inside furniture (drawer, cabinet) sets `container`: it can only be taken while
## that container's `is_open` is true (SlidingDrawer, CabinetDoor).

signal discovered(item_id: String)

const FIT_MARGIN: float = 0.02

## Stable ItemCatalog ID, e.g. "flashlight".
@export var item_id: String = ""
## The furniture model holding this item's meshes (usually the prop's "Model" node).
@export var model: Node3D = null
## Names of the meshes inside `model` that show this item.
@export var mesh_names: PackedStringArray = PackedStringArray()
## Optional drawer or cabinet door the item lies behind (needs an `is_open` property).
@export var container: Node = null

var _meshes: Array[MeshInstance3D] = []
var _taken: bool = false

@onready var _shape: CollisionShape3D = get_node_or_null("CollisionShape3D") as CollisionShape3D


func _ready() -> void:
	if not ItemCatalog.has_item(item_id):
		push_warning("ItemPickup %s: unknown item ID '%s'." % [name, item_id])
		_remove_from_room()
		return
	_find_meshes()
	_fit_collision()
	var found: bool = GameState.is_item_discovered(item_id)
	if found:
		_remove_from_room()


func get_prompt() -> String:
	if not _can_take():
		return ""
	return GameText.format("prompt.item.take", [ItemCatalog.get_item(item_id).display_name])


func interact(interactor: Node) -> void:
	if not _can_take():
		return
	var recorded: bool = GameState.discover_item(item_id)
	_remove_from_room()
	if recorded:
		discovered.emit(item_id)
	super.interact(interactor)


func is_taken() -> bool:
	return _taken


func _can_take() -> bool:
	if _taken or GameState.current_phase == GameState.Phase.QUAKE:
		return false
	if container != null and not bool(container.get("is_open")):
		return false
	return true


func _find_meshes() -> void:
	if model == null:
		return
	for mesh_name: String in mesh_names:
		var mesh: MeshInstance3D = model.find_child(mesh_name, true, false) as MeshInstance3D
		if mesh == null:
			push_warning("ItemPickup %s: no mesh named %s." % [name, mesh_name])
			continue
		_meshes.append(mesh)


## Resizes the collision box to wrap the item's meshes (in this body's space).
func _fit_collision() -> void:
	if _meshes.is_empty() or _shape == null:
		return
	var to_local: Transform3D = global_transform.affine_inverse()
	var bounds: AABB = AABB()
	var first: bool = true
	for mesh: MeshInstance3D in _meshes:
		var box: AABB = (to_local * mesh.global_transform) * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	bounds = bounds.grow(FIT_MARGIN)
	var shape := BoxShape3D.new()  # a new shape: the scene's box is shared by every instance
	shape.size = bounds.size
	_shape.shape = shape
	_shape.transform = Transform3D(Basis.IDENTITY, bounds.get_center())


func _remove_from_room() -> void:
	_taken = true
	visible = false
	for mesh: MeshInstance3D in _meshes:
		mesh.visible = false
	collision_layer = 0
	collision_mask = 0
	if _shape != null:
		_shape.set_deferred("disabled", true)
