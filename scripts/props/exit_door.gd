class_name ExitDoor
extends Interactable

@export var is_interactable: bool = true
@export var door_width: float = 1.0
@export var open_angle_deg: float = -95.0
@export var open_duration: float = 0.45
## When not zero the door slides this far along its local X axis instead of swinging on a hinge.
@export var slide_distance: float = 0.0
## Moves the child "LeverHandle" to this local X (the handle on a door that has one) when
## set_lever_x is on. A property on the door survives the editor re-saving the scene, which a
## hand-made override of the child node did not.
@export var set_lever_x: bool = false
@export var lever_x: float = 0.32
@export var trigger_evacuation: bool = false
## The apartment's entrance door: after the quake (MITIGATION) it stays shut until the player
## has taken the bag. The gas valve and the breaker are NOT required: leaving them on makes the
## apartment burn (see HomeFire), which sends the player back in time.
@export var requires_evacuation_prep: bool = false

## The apartment's entrance door joins this group (the time slip puts the player in front of it).
const ENTRANCE_GROUP: StringName = &"entrance_door"
## How far inside the apartment the player stands after a time slip.
const SLIP_DISTANCE: float = 1.1

var is_open: bool = false
var _closed_transform: Transform3D
var _hinge_world_pos: Vector3
var _current_angle_rad: float = 0.0
var _current_slide: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	# The bed closes every room door when the player falls asleep.
	add_to_group(&"room_door")
	if requires_evacuation_prep:
		add_to_group(ENTRANCE_GROUP)
	if set_lever_x:
		var lever: Node3D = get_node_or_null("LeverHandle") as Node3D
		if lever != null:
			lever.position.x = lever_x
	_closed_transform = global_transform
	_hinge_world_pos = _closed_transform * Vector3(-door_width * 0.5, 0.0, 0.0)
	if not is_interactable:
		collision_layer = 1


## The time slip: the player stands inside the apartment in front of the shut door, with their
## back to it (looking into the room). The door is a hinged door that opens outwards, so inside
## is local -Z.
func place_player_inside(player: CharacterBody3D) -> void:
	player.global_transform = inside_spot(_closed_transform)
	player.velocity = Vector3.ZERO


## The elevator time slip: the player stands in the corridor outside the shut door, with their
## back to it, looking away from it (out of the building).
func place_player_outside(player: CharacterBody3D) -> void:
	player.global_transform = outside_spot(_closed_transform)
	player.velocity = Vector3.ZERO


## Where the player stands in the corridor in front of a shut door at `door` (in world space):
## SLIP_DISTANCE outside it, looking away from it.
static func outside_spot(door: Transform3D) -> Transform3D:
	var outward: Vector3 = door.basis.z.normalized()
	return Transform3D(Basis.looking_at(outward, Vector3.UP), door.origin + outward * SLIP_DISTANCE)


## Where the player stands in front of a shut door at `door` (in world space): SLIP_DISTANCE inside
## it, looking into the room (so the back is to the door).
static func inside_spot(door: Transform3D) -> Transform3D:
	var inward: Vector3 = -door.basis.z.normalized()
	return Transform3D(Basis.looking_at(inward, Vector3.UP), door.origin + inward * SLIP_DISTANCE)


## What the player needs before the door opens: the bag.
static func evacuation_ready(has_bag: bool) -> bool:
	return has_bag


## True when the player has taken the backpack (the old bag-packing flow counts when the
## packing inventory does not exist).
func _evacuation_ready() -> bool:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	var has_bag: bool = inventory.has_backpack if inventory != null else GameState.bag_packed
	return evacuation_ready(has_bag)


## The entrance door cannot be used while the ground shakes (QUAKE), open or shut: leaving
## mid-shake is not allowed. A door that is already open stays as it is; it just cannot be toggled.
static func locked_during_quake(is_entrance_door: bool, is_quake: bool) -> bool:
	return is_entrance_door and is_quake


func _is_quake_locked() -> bool:
	var quake: bool = GameState.current_phase == GameState.Phase.QUAKE
	return locked_during_quake(requires_evacuation_prep, quake)


## The door is locked: it is the entrance door, the quake is over, it is still shut, and the
## player is not ready to evacuate.
func _is_locked_for_prep() -> bool:
	return requires_evacuation_prep and not is_open \
			and GameState.current_phase == GameState.Phase.MITIGATION and not _evacuation_ready()


func get_prompt() -> String:
	if not is_interactable:
		return ""
	if _is_quake_locked():
		return GameText.get_text("prompt.door.no_exit_quake")
	if _is_locked_for_prep():
		return GameText.get_text("prompt.door.not_ready")
	if trigger_evacuation:
		match GameState.current_phase:
			GameState.Phase.PREP:
				return GameText.get_text("prompt.door.prep_first")
			GameState.Phase.QUAKE:
				return GameText.get_text("prompt.door.no_exit_quake")
			_:
				return GameText.get_text("prompt.door.evacuate")
	return GameText.get_text("prompt.door.close" if is_open else "prompt.door.open")


func interact(interactor: Node) -> void:
	if not is_interactable:
		return
	if _is_quake_locked() or _is_locked_for_prep():
		return
	if trigger_evacuation:
		if GameState.current_phase in [GameState.Phase.MITIGATION, GameState.Phase.EVACUATION]:
			GameState.set_phase(GameState.Phase.EVACUATION)
			GameState.complete_evacuation()
	else:
		if is_in_group(ENTRANCE_GROUP):
			GameSounds.play_once(self, &"door")
		toggle_door()
	super.interact(interactor)


func toggle_door() -> void:
	set_open(not is_open)


func set_open(open: bool) -> void:
	if is_open == open:
		return
	is_open = open

	if _tween and _tween.is_running():
		_tween.kill()

	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if slide_distance != 0.0:
		var to_slide: float = slide_distance if is_open else 0.0
		_tween.tween_method(_apply_slide, _current_slide, to_slide, open_duration)
		return
	var target_rad := deg_to_rad(open_angle_deg) if is_open else 0.0
	_tween.tween_method(_apply_hinge_angle, _current_angle_rad, target_rad, open_duration)


func _apply_hinge_angle(angle_rad: float) -> void:
	_current_angle_rad = angle_rad
	var rot := Basis(Vector3.UP, angle_rad)
	var offset_from_hinge := _closed_transform.origin - _hinge_world_pos
	global_transform = Transform3D(
		rot * _closed_transform.basis,
		_hinge_world_pos + rot * offset_from_hinge
	)


func _apply_slide(amount: float) -> void:
	_current_slide = amount
	global_transform = Transform3D(
		_closed_transform.basis,
		_closed_transform.origin + _closed_transform.basis.x * amount
	)
