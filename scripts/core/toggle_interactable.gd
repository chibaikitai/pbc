class_name ToggleInteractable
extends Interactable
## Gas valve (Screen 15) and main breaker (Screen 16) in the evacuation room (Screen 14, #15).
## E only asks for the mini-game: this prop emits shut_off_requested, and the flow
## controller (test_room.gd) opens the puzzle and updates GameState when it succeeds.
##
## Scenario rules: they can be shut off once the shaking has stopped (MITIGATION or
## EVACUATION). Before that the prompt only says what to do after an earthquake. Once off
## they stay off for the rest of the run (turning the power or gas back on after a quake is
## dangerous), so each action is recorded once. Prompts come from GameText:
## prompt.<target_flag>.shut_off / .done / .after_quake.

## The player asked to shut this off; the flow controller opens the matching mini-game.
signal shut_off_requested(target_flag: String)

const GROUP: StringName = &"shut_off_prop"

@export_enum("gas", "breaker") var target_flag: String = "gas"
@export var visual_node: Node3D
@export var toggled_rotation_deg: Vector3 = Vector3(0, 0, 90)

var _base_rotation_deg: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	if visual_node == null:
		visual_node = get_node_or_null("MeshInstance3D") as Node3D
	if is_instance_valid(visual_node):
		_base_rotation_deg = visual_node.rotation_degrees
	GameState.state_changed.connect(_sync_visual)
	_sync_visual()


func _sync_visual() -> void:
	if not is_instance_valid(visual_node):
		return
	var target_rot: Vector3 = _base_rotation_deg + toggled_rotation_deg if _is_shut_off() else _base_rotation_deg
	var tween: Tween = create_tween()
	tween.tween_property(visual_node, "rotation_degrees", target_rot, 0.15)


func _is_shut_off() -> bool:
	if target_flag == "gas":
		return GameState.gas_shut_off
	if target_flag == "breaker":
		return GameState.breaker_shut_off
	return false


## True once the shaking has stopped: the scenario allows shutting it off now.
func can_shut_off_now() -> bool:
	var phase: GameState.Phase = GameState.current_phase
	return phase == GameState.Phase.MITIGATION or phase == GameState.Phase.EVACUATION


func get_prompt() -> String:
	if _is_shut_off():
		return GameText.get_text("prompt.%s.done" % target_flag)
	if not can_shut_off_now():
		return GameText.get_text("prompt.%s.after_quake" % target_flag)
	return GameText.get_text("prompt.%s.shut_off" % target_flag)


func interact(interactor: Node) -> void:
	if _is_shut_off() or not can_shut_off_now():
		return
	shut_off_requested.emit(target_flag)
	super.interact(interactor)
