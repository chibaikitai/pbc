class_name GasValveProp
extends ToggleInteractable
## The gas valve inside the kitchen cabinet under the stove. Aiming at the valve (once the cabinet
## door is open) shows "[E] Inspect inside"; [E] moves the view to a crouched look at the valve from
## the front (ViewFocus). There the middle of the screen says what [E] does: before the quake
## "[E] Close it when an earthquake happens" ([E] only leaves the view), after the quake
## "[E] Close the gas valve" ([E] leaves the view and asks for the gas valve puzzle, like before:
## `shut_off_requested`, then test_room.gd opens it). It keeps ToggleInteractable's rules
## (shut off once the shaking has stopped, stays off for the run).

## Head height of the crouched look (metres above the floor), as in the player's crouch.
const VIEW_HEAD_Y: float = 0.65

@export var stand_point_path: NodePath = ^"StandPoint"

var _focus: ViewFocus = null
var _enter_frame: int = -1


func _ready() -> void:
	super._ready()
	_focus = ViewFocus.new()
	_focus.name = "Focus"
	add_child(_focus)
	GameState.phase_changed.connect(_on_phase_changed_view)


func is_inspecting() -> bool:
	return _focus != null and _focus.is_active()


## What the middle of the screen says while the valve is in view.
func view_prompt() -> String:
	if can_shut_off_now():
		return GameText.get_text("prompt.gas.view_close")
	return GameText.get_text("prompt.gas.view_wait")


func get_prompt() -> String:
	if _is_shut_off():
		return GameText.get_text("prompt.gas.done")
	if is_inspecting():
		return ""
	return GameText.get_text("prompt.gas.inspect")


func interact(interactor: Node) -> void:
	var player: CharacterBody3D = interactor as CharacterBody3D
	var point: Node3D = get_node_or_null(stand_point_path) as Node3D
	if player == null or point == null or _is_shut_off() or is_inspecting():
		return
	get_viewport().set_input_as_handled()
	_enter_frame = Engine.get_process_frames()
	# Face the valve from the front: the player looks along the cabinet's -Z.
	var yaw: float = global_transform.basis.get_euler().y
	_focus.enter(player, point.global_position, yaw, VIEW_HEAD_Y)
	_focus.set_prompt(view_prompt())
	# Not Interactable.interact(): [E] here only looks, the puzzle is asked for from the view.
	interacted.emit(interactor)


func _unhandled_input(event: InputEvent) -> void:
	if not is_inspecting() or not event.is_action_pressed(&"interact"):
		return
	if event is InputEventKey and event.echo:
		return
	if Engine.get_process_frames() == _enter_frame:
		return
	get_viewport().set_input_as_handled()
	var close_it: bool = can_shut_off_now()
	_focus.leave(true)
	if close_it:
		shut_off_requested.emit(target_flag)


func _on_phase_changed_view(new_phase: GameState.Phase) -> void:
	if not is_inspecting():
		return
	# The quake started or ended while looking: back to where the player stood. Before / during the
	# quake they keep control; after it ScreenFlow owns the freeze.
	_focus.leave(new_phase == GameState.Phase.PREP or new_phase == GameState.Phase.QUAKE)
