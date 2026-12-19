class_name GasValveProp
extends ToggleInteractable
## The gas valve inside the kitchen cabinet under the stove.
##
## 1. With the cabinet door open, aiming into the upper part of the cabinet (`ValveZone`, a shape
##    that leaves the boxes below free) shows "[E] Inspect inside".
## 2. [E] moves the view to a crouched look into the cabinet from the front (ViewFocus, aim mode:
##    no walking, but the crosshair and [E] work). While looking, the menu depends on what the
##    crosshair is on:
##    - the gas valve: before the quake "[E] Close it when an earthquake happens" ([E] only steps
##      back), after the quake "[E] Close the gas valve" ([E] steps back and asks for the gas valve
##      puzzle, `shut_off_requested`, test_room.gd opens it, as before);
##    - a box or another item: the item's own menu (take it, ...);
##    - nothing: "[E] Step back" leaves the view.
## It keeps ToggleInteractable's rules (shut off once the shaking has stopped, stays off for the run).

## Head height of the crouched look (metres above the floor), as in the player's crouch.
const VIEW_HEAD_Y: float = 0.65

@export var stand_point_path: NodePath = ^"StandPoint"
@export var zone_path: NodePath = ^"ValveZone"

var _focus: ViewFocus = null
var _player: CharacterBody3D = null
var _enter_frame: int = -1


func _ready() -> void:
	super._ready()
	_focus = ViewFocus.new()
	_focus.name = "Focus"
	add_child(_focus)
	GameState.phase_changed.connect(_on_phase_changed_view)


func is_inspecting() -> bool:
	return _focus != null and _focus.is_active()


## What the crosshair on the valve says while looking into the cabinet.
func view_prompt() -> String:
	if can_shut_off_now():
		return GameText.get_text("prompt.gas.view_close")
	return GameText.get_text("prompt.gas.view_wait")


func get_prompt() -> String:
	if _is_shut_off():
		return GameText.get_text("prompt.gas.done")
	if is_inspecting():
		return view_prompt()
	return GameText.get_text("prompt.gas.inspect")


func interact(interactor: Node) -> void:
	if _is_shut_off():
		return
	if is_inspecting():
		# Crosshair on the valve while looking in.
		get_viewport().set_input_as_handled()
		var close_it: bool = can_shut_off_now()
		_leave_view(true)
		if close_it:
			shut_off_requested.emit(target_flag)
		return
	var player: CharacterBody3D = interactor as CharacterBody3D
	var point: Node3D = get_node_or_null(stand_point_path) as Node3D
	if player == null or point == null:
		return
	get_viewport().set_input_as_handled()
	_enter_frame = Engine.get_process_frames()
	_player = player
	# Face the cabinet from the front: the player looks along the cabinet's -Z.
	var yaw: float = global_transform.basis.get_euler().y
	_focus.enter(player, point.global_position, yaw, VIEW_HEAD_Y, 0.0, true)
	# Inside the view the small zone would block the rays to the valve and the boxes.
	_set_zone_disabled(true)
	# Not Interactable.interact(): [E] here only looks.
	interacted.emit(interactor)


func _process(_delta: float) -> void:
	if not is_inspecting():
		return
	# Crosshair on nothing: the middle of the screen says how to step back.
	var aimed: bool = is_instance_valid(_player) and _player.get("current_target") != null
	_focus.set_prompt("" if aimed else GameText.get_text("prompt.gas.step_back"))


func _unhandled_input(event: InputEvent) -> void:
	if not is_inspecting() or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	if Engine.get_process_frames() == _enter_frame:
		return
	# [E] with the crosshair on something was already used by it (the valve, a box).
	if is_instance_valid(_player) and _player.get("current_target") != null:
		return
	get_viewport().set_input_as_handled()
	_leave_view(true)


func _leave_view(release: bool) -> void:
	_focus.leave(release)
	_set_zone_disabled(false)


func _set_zone_disabled(off: bool) -> void:
	var zone: CollisionShape3D = get_node_or_null(zone_path) as CollisionShape3D
	if zone != null:
		zone.set_deferred("disabled", off)


func _on_phase_changed_view(new_phase: GameState.Phase) -> void:
	if not is_inspecting():
		return
	# The quake started or ended while looking: back to where the player stood.
	_leave_view(new_phase == GameState.Phase.PREP or new_phase == GameState.Phase.QUAKE)
