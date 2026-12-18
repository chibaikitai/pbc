class_name ShelterGoal
extends Area3D
## The end of the evacuation: the doorway of the school gym, the evacuation shelter.
## When the player walks in after the quake, the run ends as a Game Clear through
## GameState.complete_evacuation() (the level controller shows Screen 20).
## Built by docs/models/make_town_scene.py into scenes/world/neighborhood.tscn.

const GameStateScript = preload("res://autoloads/game_state.gd")

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var _reached: bool = false


func _ready() -> void:
	if state == null:
		state = get_node_or_null(^"/root/GameState")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _reached or state == null or not body is CharacterBody3D:
		return
	# Only after the quake: walking here during PREP does not end the run.
	var phase: int = state.get(&"current_phase")
	if phase != GameStateScript.Phase.MITIGATION and phase != GameStateScript.Phase.EVACUATION:
		return
	_reached = true
	state.call(&"set_phase", GameStateScript.Phase.EVACUATION)
	state.call(&"complete_evacuation")
