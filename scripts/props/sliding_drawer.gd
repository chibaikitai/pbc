class_name SlidingDrawer
extends Interactable
## Drawer that slides out. Put this body as a child of the node holding the drawer model
## (origin on the drawer's front plane); interacting slides that parent toward +Z (out of the unit).

signal opened
signal closed

## GameText keys of the prompts (assets/data/game_text.gd).
@export var open_prompt_key: String = "prompt.drawer.open"
@export var close_prompt_key: String = "prompt.drawer.close"
@export var slide_distance: float = 0.34
@export var slide_time: float = 0.35
## An open drawer normally does not block the player (see CabinetDoor.blocks_player, #68).
@export var blocks_player: bool = false
## Off: the drawer jumps straight to open / closed (unit tests, no tween).
@export var animate: bool = true

const FLOOR_THICKNESS: float = 0.04

var is_open: bool = false
var _pivot: Node3D = null
var _closed_z: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	_pivot = get_parent() as Node3D
	if not blocks_player:
		collision_layer &= ~1
	if _pivot != null:
		_closed_z = _pivot.position.z
		_add_floor_shape()


## An open drawer is only a thin front slab, so a look down into it passed through to the closed
## drawer below and offered "open" for that one. A slab over the tray floor makes the whole open
## drawer answer "close". Items lie on the floor, above the slab, so they are still aimed first.
func _add_floor_shape() -> void:
	for node: Node in _pivot.get_children():
		var floor_mesh: MeshInstance3D = node as MeshInstance3D
		if floor_mesh == null or not String(floor_mesh.name).begins_with("TrayBottom"):
			continue
		var box: AABB = global_transform.affine_inverse() * floor_mesh.global_transform * floor_mesh.get_aabb()
		var shape_box: BoxShape3D = BoxShape3D.new()
		shape_box.size = Vector3(box.size.x, FLOOR_THICKNESS, box.size.z)
		var floor_shape: CollisionShape3D = CollisionShape3D.new()
		floor_shape.name = "TrayFloorShape"
		floor_shape.shape = shape_box
		floor_shape.position = box.get_center() + Vector3(0.0, FLOOR_THICKNESS * 0.5 - box.size.y * 0.5, 0.0)
		add_child(floor_shape)
		return


func get_prompt() -> String:
	return GameText.get_text(close_prompt_key if is_open else open_prompt_key)


func interact(interactor: Node) -> void:
	if _pivot == null:
		return
	is_open = not is_open
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var target_z: float = _closed_z + (slide_distance if is_open else 0.0)
	if animate:
		_tween = create_tween()
		_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_pivot, "position:z", target_z, slide_time)
	else:
		_pivot.position.z = target_z
	if is_open:
		opened.emit()
	else:
		closed.emit()
	super.interact(interactor)
