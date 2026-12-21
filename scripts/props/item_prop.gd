class_name ItemProp
extends Node3D
## A small item (bread, flashlight, ...) lying around the apartment, built from a Blender model
## that is the child named `Model`. Before the simulation the player can take it in the hand
## ([E]) and put it in the bag ([T]), exactly like the things on the bookshelf (ShelfItemProp).
## Hints and the bag list come from the BookshelfProp node, which hosts the pickup hint line.
##
## While it is in the hand [F] uses it: the flashlight lights up, the first aid kit opens and
## shows what is inside, the mobile battery charges the player's phone.

enum Kind { NONE, FLASHLIGHT, FIRST_AID, BATTERY }

const BEAM_RANGE: float = 8.0
const BEAM_ENERGY: float = 3.0
const BEAM_ANGLE_DEGREES: float = 26.0
const ZIPPER_ANIMATION: StringName = &"ZipperOpenClose"
const ZIPPER_SPEED: float = 1.4
## The phone is charged while the battery sits in the bag; the player is told when it is done.
const CHARGE_SECONDS: float = 300.0
const FIRST_AID_TILT_DEGREES: float = 40.0
## Where the first aid contents lie when the pouch is open (model space, in front of it).
const FIRST_AID_OUT: Dictionary = {
	"BandAid": [Vector3(-0.048, 0.002, 0.072), -14.0],
	"Bandage": [Vector3(0.015, 0.0, 0.068), 15.0],
	"Antiseptic": [Vector3(0.068, 0.0, 0.058), -18.0],
}

## What [F] does with this item.
@export var kind: Kind = Kind.NONE
## Shown in the prompts and in the bag list.
@export var display_name: String = "Item"
## ItemCatalog ID used by the backpack packing (empty: no catalog entry yet).
@export var catalog_item_id: String = ""
## Meshes hidden until a script switches them on (e.g. the flashlight's beam cone).
@export var hide_nodes: PackedStringArray = []
## Meshes whose glow (emission) is switched off, so the item starts "off".
@export var dark_nodes: PackedStringArray = []
## Some Blender models are not in metres: this scales the model's children.
@export var model_scale: float = 1.0
## Switch off the lights that come with the model (flashlight and battery start "off").
@export var lights_off: bool = false
## The item has no light at all: every light and glowing surface in the model is switched off,
## also while it is used. A plain checkbox on the item, so an editor re-save of the room scene
## cannot undo it (it wrote empty hide_nodes / dark_nodes arrays over the scene's own values).
@export var no_light: bool = false
## False keeps the dark_nodes meshes unlit even while the item is being used (no LED glow).
@export var glow_when_used: bool = true
## Stand the item with its light pointing straight down (flashlight on the desk).
@export var light_down: bool = false
@export var pickable: bool = true
## Several props stand for one catalog item (bread and Calorie Friends): taking one makes the
## others of the same kind disappear until it is put back. Set it on all of them.
@export var vanish_when_kind_taken: bool = false
## The drawer or cabinet door that hides this item while it is closed (a SlidingDrawer or
## CabinetDoor). Empty: a sibling named "DrawerBody" under the parent, if there is one. While
## the container is closed the item cannot be aimed at, so it cannot be taken through the furniture.
@export var container: NodePath = ^""
@export var take_prompt_key: String = "prompt.item.take"
@export var put_back_prompt_key: String = "prompt.item.put_back"

var item: ShelfItemProp = null

var _container: Node = null

var _glow_materials: Array[StandardMaterial3D] = []
var _beam: SpotLight3D = null
var _light_on: bool = false
var _anim: AnimationPlayer = null
var _zip_open: bool = false
var _zip_busy: bool = false
var _contents: Dictionary[String, Node3D] = {}
var _contents_home: Dictionary[String, Transform3D] = {}
var _charging: bool = false


func _ready() -> void:
	var model: Node3D = get_node_or_null("Model") as Node3D
	if model == null:
		return
	if not is_equal_approx(model_scale, 1.0):
		for child: Node in model.get_children():
			(child as Node3D).scale *= model_scale
	if no_light:
		for light: Node in model.find_children("*", "Light3D", true, false):
			(light as Light3D).visible = false
		var beam_visual: Node3D = model.find_child("BeamVisual", true, false) as Node3D
		if beam_visual != null:
			beam_visual.visible = false
		for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
			_switch_off_glow(mesh as MeshInstance3D)
	for node_name: String in hide_nodes:
		var node: Node3D = model.find_child(node_name, true, false) as Node3D
		if node != null:
			node.visible = false
	if lights_off:
		for light: Node in model.find_children("*", "Light3D", true, false):
			(light as Light3D).visible = false
	for node_name: String in dark_nodes:
		_switch_off_glow(model.find_child(node_name, true, false) as MeshInstance3D)
	var hold_basis: Variant = null
	match kind:
		Kind.FLASHLIGHT:
			hold_basis = _setup_flashlight(model)
		Kind.FIRST_AID:
			_setup_first_aid(model)
			# Tilted towards the player so the open pouch and its contents face the camera.
			hold_basis = Basis(Vector3.RIGHT, deg_to_rad(FIRST_AID_TILT_DEGREES))
	if not pickable:
		return
	item = ShelfItemProp.new()
	item.setup_model(model, display_name, GameText.get_text(take_prompt_key), GameText.get_text(put_back_prompt_key), catalog_item_id)
	item.vanish_when_claimed = vanish_when_kind_taken
	if hold_basis is Basis:
		item.set_hold_basis(hold_basis as Basis)
	item.used.connect(_on_used)
	match kind:
		Kind.FLASHLIGHT:
			item.use_label = GameText.get_text("prompt.item.use_light_on")
		Kind.FIRST_AID:
			item.use_label = GameText.get_text("prompt.item.use_open")
		Kind.BATTERY:
			item.use_label = GameText.get_text("prompt.item.use_charge")
	_container = get_node_or_null(container) if not container.is_empty() else null
	if _container == null and get_parent() != null:
		_container = get_parent().get_node_or_null("DrawerBody")
	item.in_container = _container != null
	_adopt.call_deferred()


func _process(_delta: float) -> void:
	if _container == null or item == null:
		return
	item.set_reachable(bool(_container.get("is_open")))


func _adopt() -> void:
	var hud: Node = _hud()
	if hud != null and hud.has_method(&"adopt"):
		hud.call(&"adopt", item)


func _hud() -> Node:
	return get_tree().get_first_node_in_group(&"pickup_hud")


func _tell(text: String) -> void:
	var hud: Node = _hud()
	if hud != null and hud.has_method(&"notify"):
		hud.call(&"notify", text)


func _refresh_hint() -> void:
	var hud: Node = _hud()
	if hud != null and hud.has_method(&"refresh_hold_hint"):
		hud.call(&"refresh_hold_hint")


func _on_used() -> void:
	match kind:
		Kind.FLASHLIGHT:
			_toggle_light()
		Kind.FIRST_AID:
			_toggle_pouch()
		Kind.BATTERY:
			_charge_phone()


# --- Flashlight -------------------------------------------------------------------------

## Returns the basis that holds the flashlight with its beam pointing forward and a little down.
func _setup_flashlight(model: Node3D) -> Variant:
	_beam = model.find_child("Beam", true, false) as SpotLight3D
	if _beam == null:
		return null
	_beam.visible = false
	_beam.shadow_enabled = false  # WebGL light budget: no shadows
	_beam.spot_range = BEAM_RANGE
	_beam.spot_angle = BEAM_ANGLE_DEGREES
	_beam.light_energy = BEAM_ENERGY
	_beam.light_color = Color(1.0, 0.95, 0.8)
	_beam.light_bake_mode = Light3D.BAKE_DISABLED
	# The lens points from the tail to the glass lens. The Blender spot light does not follow it,
	# so aim the light along it (in the model's own frame, before anything is rotated).
	var tail: Node3D = model.find_child("Tail", true, false) as Node3D
	var lens: Node3D = model.find_child("GlassLens", true, false) as Node3D
	if tail == null or lens == null:
		return null
	var world_lens: Vector3 = (lens.global_position - tail.global_position).normalized()
	_beam.global_basis = Basis(Quaternion(-_beam.global_basis.z, world_lens)) * _beam.global_basis
	var native_forward: Vector3 = (model.global_basis.orthonormalized().inverse() * world_lens).normalized()
	if light_down:
		var down_local: Vector3 = global_basis.orthonormalized().inverse() * Vector3.DOWN
		model.basis = Basis(Quaternion(native_forward, down_local))
		_stand_on_floor(model)
	return Basis(Quaternion(native_forward, Vector3(0.0, -0.3, -1.0).normalized()))


## Moves the model so its lowest point sits at this node's origin (the desk surface).
func _stand_on_floor(model: Node3D) -> void:
	var to_local: Transform3D = global_transform.affine_inverse()
	var lowest: float = INF
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.is_visible_in_tree():
			lowest = minf(lowest, (to_local * mesh.global_transform * mesh.get_aabb()).position.y)
	if lowest < INF:
		model.position.y -= lowest


func _toggle_light() -> void:
	if _beam == null:
		return
	_light_on = not _light_on
	_beam.visible = _light_on
	_set_glow(_light_on)
	item.use_label = GameText.get_text("prompt.item.use_light_off" if _light_on else "prompt.item.use_light_on")
	_refresh_hint()


# --- First aid kit ----------------------------------------------------------------------

func _setup_first_aid(model: Node3D) -> void:
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null and _anim.has_animation(ZIPPER_ANIMATION):
		_anim.play(ZIPPER_ANIMATION)
		_anim.speed_scale = 0.0
		_anim.seek(0.0, true)
	for part_name: String in FIRST_AID_OUT:
		var part: Node3D = model.find_child(part_name, true, false) as Node3D
		if part != null:
			_contents[part_name] = part
			_contents_home[part_name] = part.transform


func _toggle_pouch() -> void:
	if _zip_busy or _anim == null:
		return
	_zip_busy = true
	if not _zip_open:
		_zip_open = true
		item.use_label = ""
		_refresh_hint()
		_anim.speed_scale = 1.0
		_anim.play(ZIPPER_ANIMATION, -1.0, ZIPPER_SPEED, false)
		await _anim.animation_finished
		await _move_contents(true)
		_tell(GameText.get_text("notice.item.first_aid_contents"))
		item.use_label = GameText.get_text("prompt.item.use_close")
	else:
		item.use_label = ""
		_refresh_hint()
		await _move_contents(false)
		_anim.speed_scale = 1.0
		_anim.play(ZIPPER_ANIMATION, -1.0, -ZIPPER_SPEED, true)
		await _anim.animation_finished
		_zip_open = false
		item.use_label = GameText.get_text("prompt.item.use_open")
	_zip_busy = false
	_refresh_hint()


## Lays the contents out in front of the pouch, or puts them back inside.
func _move_contents(out: bool) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	for part_name: String in _contents:
		var part: Node3D = _contents[part_name]
		var target: Transform3D = _contents_home[part_name]
		if out:
			var pose: Array = FIRST_AID_OUT[part_name]
			target = Transform3D(Basis(Vector3.UP, deg_to_rad(pose[1] as float)), pose[0] as Vector3)
		tween.tween_property(part, "transform", target, 0.35) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


# --- Mobile battery ---------------------------------------------------------------------

func _charge_phone() -> void:
	if _charging:
		return
	var phone: Smartphone = get_tree().get_first_node_in_group(&"smartphone") as Smartphone
	if phone == null:
		return
	if phone.battery_level >= 0.999:
		_tell(GameText.get_text("notice.item.phone_already_charged"))
		return
	_charging = true
	item.use_label = ""
	_set_glow(true)
	# The battery goes into the bag and charges the phone there.
	item.put_in_bag()
	await item.bagged
	_tell(GameText.get_text("notice.item.phone_charging"))
	phone.charge_to(1.0, CHARGE_SECONDS)
	await get_tree().create_timer(CHARGE_SECONDS).timeout
	_charging = false
	_set_glow(false)
	item.use_label = GameText.get_text("prompt.item.use_charge")
	_tell(GameText.get_text("notice.item.phone_charged"))


# --- Glow -------------------------------------------------------------------------------

func _set_glow(on: bool) -> void:
	if on and (no_light or not glow_when_used):
		return
	for material: StandardMaterial3D in _glow_materials:
		ShaderKeyUnify.set_glow(material, on)


func _switch_off_glow(mesh: MeshInstance3D) -> void:
	if mesh == null:
		return
	for surface: int in mesh.get_surface_override_material_count():
		var source: Material = mesh.get_active_material(surface)
		if source is StandardMaterial3D:
			var dark: StandardMaterial3D = (source as StandardMaterial3D).duplicate()
			ShaderKeyUnify.set_glow(dark, false)
			mesh.set_surface_override_material(surface, dark)
			_glow_materials.append(dark)
