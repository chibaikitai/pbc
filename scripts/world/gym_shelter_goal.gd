class_name GymShelterGoal
extends Area3D
## The end of the game: the hall of the school gym, the evacuation shelter. Once the gym
## doors (GymDoor) are open and the phase is EVACUATION, the player walking into the hall
## (the trigger box starts about 8 m inside the doorway) ends the run as a Game Clear:
## GameState.complete_evacuation() fires once, so the level controller shows Screen 20.
## Placed by docs/models/make_town_scene.py at the gym's origin in
## scenes/world/neighborhood.tscn.

const GameStateScript = preload("res://autoloads/game_state.gd")

## The gym's doors. The goal waits until they are open (left empty: only the phase counts).
@export var door: GymDoor = null

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var reached: bool = false


func _ready() -> void:
	if state == null:
		state = get_node_or_null(^"/root/GameState")
	body_entered.connect(_on_body_entered)


## True once the doors are open and the phase is EVACUATION (the doors set it).
func is_ready_to_clear() -> bool:
	if state == null or reached:
		return false
	if door != null and not door.is_open:
		return false
	var phase: int = state.get(&"current_phase")
	return phase == GameStateScript.Phase.EVACUATION


## The player is the CharacterBody3D with a first-person camera (walkers in town are not).
static func is_player(body: Node) -> bool:
	return body is CharacterBody3D and body.get_node_or_null(^"Head/Camera3D") is Camera3D


func _on_body_entered(body: Node3D) -> void:
	if is_player(body):
		reach()


## The player is inside the hall: a Game Clear, once.
func reach() -> void:
	if not is_ready_to_clear():
		return
	reached = true
	state.call(&"complete_evacuation")
