class_name GymShelterGoal
extends Area3D
## The end of the game: the hall of the school gym, the evacuation shelter. Its doors
## (GymDoor) stand open. After the quake (phase MITIGATION or EVACUATION) the player walking
## into the hall (the trigger box starts about 8 m inside the doorway) ends the run as a
## Game Clear: the phase becomes EVACUATION (if it was not yet) and
## GameState.complete_evacuation() fires once, so the level controller shows Screen 20.
## Before the quake (PREP, QUAKE) walking in does nothing. If the player is already in the
## hall when the quake ends, it clears as the phase changes.
## Placed by docs/models/make_town_scene.py at the gym's origin in
## scenes/world/neighborhood.tscn.

const GameStateScript = preload("res://autoloads/game_state.gd")

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var reached: bool = false


func _ready() -> void:
	if state == null:
		state = get_node_or_null(^"/root/GameState")
	body_entered.connect(_on_body_entered)
	if state != null and state.has_signal(&"phase_changed"):
		state.connect(&"phase_changed", _on_phase_changed)


## True after the quake (MITIGATION or EVACUATION), until the goal has been reached.
func is_ready_to_clear() -> bool:
	if state == null or reached:
		return false
	var phase: int = state.get(&"current_phase")
	return phase == GameStateScript.Phase.MITIGATION or phase == GameStateScript.Phase.EVACUATION


## The player is the CharacterBody3D with a first-person camera (walkers in town are not).
static func is_player(body: Node) -> bool:
	return body is CharacterBody3D and body.get_node_or_null(^"Head/Camera3D") is Camera3D


func _on_body_entered(body: Node3D) -> void:
	if is_player(body):
		reach()


func _on_phase_changed(_new_phase: int) -> void:
	if not is_inside_tree() or not monitoring:
		return
	for body: Node3D in get_overlapping_bodies():
		if is_player(body):
			reach()
			return


## The player is inside the hall: a Game Clear, once (after the quake only).
func reach() -> void:
	if not is_ready_to_clear():
		return
	reached = true
	state.call(&"set_phase", GameStateScript.Phase.EVACUATION)
	state.call(&"complete_evacuation")
