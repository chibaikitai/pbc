class_name ExitDoor
extends Interactable

@export var is_interactable: bool = true
@export var door_width: float = 1.0
@export var open_angle_deg: float = -95.0
@export var open_duration: float = 0.45
## When not zero the door slides this far along its local X axis instead of swinging on a hinge.
@export var slide_distance: float = 0.0
@export var trigger_evacuation: bool = false
## The apartment's entrance door: after the quake (MITIGATION) it stays shut until the player
## is ready to evacuate: has taken the bag, closed the gas valve and turned off the breaker.
@export var requires_evacuation_prep: bool = false

var is_open: bool = false
var _closed_transform: Transform3D
var _hinge_world_pos: Vector3
var _current_angle_rad: float = 0.0
var _current_slide: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	# The bed closes every room door when the player falls asleep.
	add_to_group(&"room_door")
	_closed_transform = global_transform
	_hinge_world_pos = _closed_transform * Vector3(-door_width * 0.5, 0.0, 0.0)
	if not is_interactable:
		collision_layer = 1


## The three things Mission 2 asks for before the player may leave.
static func evacuation_ready(has_bag: bool, gas_off: bool, breaker_off: bool) -> bool:
	return has_bag and gas_off and breaker_off


## True when the player has taken the backpack (the old bag-packing flow counts when the
## packing inventory does not exist), shut off the gas and turned off the breaker.
func _evacuation_ready() -> bool:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	var has_bag: bool = inventory.has_backpack if inventory != null else GameState.bag_packed
	return evacuation_ready(has_bag, GameState.gas_shut_off, GameState.breaker_shut_off)


## The door is locked: it is the entrance door, the quake is over, it is still shut, and the
## player is not ready to evacuate.
func _is_locked_for_prep() -> bool:
	return requires_evacuation_prep and not is_open \
			and GameState.current_phase == GameState.Phase.MITIGATION and not _evacuation_ready()


func get_prompt() -> String:
	if not is_interactable:
		return ""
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
	if _is_locked_for_prep():
		return
	if trigger_evacuation:
		if GameState.current_phase in [GameState.Phase.MITIGATION, GameState.Phase.EVACUATION]:
			GameState.set_phase(GameState.Phase.EVACUATION)
			GameState.complete_evacuation()
	else:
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
