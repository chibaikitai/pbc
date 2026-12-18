class_name ExitDoor
extends Interactable

@export var is_interactable: bool = true
@export var door_width: float = 1.0
@export var open_angle_deg: float = -95.0
@export var open_duration: float = 0.45
@export var trigger_evacuation: bool = false

var is_open: bool = false
var _closed_transform: Transform3D
var _hinge_world_pos: Vector3
var _current_angle_rad: float = 0.0
var _tween: Tween = null


func _ready() -> void:
	_closed_transform = global_transform
	_hinge_world_pos = _closed_transform * Vector3(-door_width * 0.5, 0.0, 0.0)
	if not is_interactable:
		collision_layer = 1


func get_prompt() -> String:
	if not is_interactable:
		return ""
	if trigger_evacuation:
		match GameState.current_phase:
			GameState.Phase.PREP:
				return GameText.get_text("prompt.door.prep_first")
			GameState.Phase.QUAKE:
				return GameText.get_text("prompt.door.no_exit_quake")
			_:
				# Once opened, the way out is the building entrance: no prompt on this door.
				return "" if is_open else GameText.get_text("prompt.door.evacuate")
	return GameText.get_text("prompt.door.close" if is_open else "prompt.door.open")


func interact(interactor: Node) -> void:
	if not is_interactable:
		return
	if trigger_evacuation:
		# Leaving the apartment starts the EVACUATION phase and opens the way out. The run
		# does not end here: Game Clear comes at the outermost entrance door of the building
		# (AutolockDoor.open_for_exit).
		if not is_open and GameState.current_phase in [GameState.Phase.MITIGATION, GameState.Phase.EVACUATION]:
			GameState.set_phase(GameState.Phase.EVACUATION)
			set_open(true)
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

	var target_rad := deg_to_rad(open_angle_deg) if is_open else 0.0
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_apply_hinge_angle, _current_angle_rad, target_rad, open_duration)


func _apply_hinge_angle(angle_rad: float) -> void:
	_current_angle_rad = angle_rad
	var rot := Basis(Vector3.UP, angle_rad)
	var offset_from_hinge := _closed_transform.origin - _hinge_world_pos
	global_transform = Transform3D(
		rot * _closed_transform.basis,
		_hinge_world_pos + rot * offset_from_hinge
	)
