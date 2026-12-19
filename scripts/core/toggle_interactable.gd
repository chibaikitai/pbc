class_name ToggleInteractable
extends Interactable
## Gas valve and main breaker. Shutting the breaker off opens its mini-game (Screen 16):
## this prop only emits shut_off_requested, and the flow controller (test_room.gd) opens
## the puzzle and updates GameState when it succeeds.

## The player asked to shut this off; the flow controller opens the matching mini-game.
signal shut_off_requested(target_flag: String)

const GROUP: StringName = &"shut_off_prop"

@export_enum("gas", "breaker") var target_flag: String = "gas"
@export var off_prompt: String = "[E] Shut Off"
@export var on_prompt: String = "[E] Turn Back On"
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
	var target_rot := _base_rotation_deg + toggled_rotation_deg if _is_shut_off() else _base_rotation_deg
	var tween := create_tween()
	tween.tween_property(visual_node, "rotation_degrees", target_rot, 0.15)


func _is_shut_off() -> bool:
	if target_flag == "gas":
		return GameState.gas_shut_off
	if target_flag == "breaker":
		return GameState.breaker_shut_off
	return false


func get_prompt() -> String:
	return on_prompt if _is_shut_off() else off_prompt


func interact(interactor: Node) -> void:
	var new_state := not _is_shut_off()
	if target_flag == "gas":
		if new_state:
			GameState.gas_puzzle_requested.emit()
		else:
			GameState.set_gas_shut_off(false)
	elif target_flag == "breaker":
		if new_state:
			shut_off_requested.emit(target_flag)
		else:
			GameState.set_breaker_shut_off(false)

	super.interact(interactor)
