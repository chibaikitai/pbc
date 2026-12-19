class_name TownEvacuation
extends Area3D
## Starts the town crowd's evacuation (scenes/world/town_evacuation.tscn). During the quake
## the player is inside the flat and cannot see the street, so the townspeople only stand
## and wait after it. The moment the player reaches the ground floor of the apartment
## building after the quake (down the stairs or the elevator into the 1F lobby, or straight
## out onto the street; phase MITIGATION or EVACUATION, never PREP or QUAKE), this fires
## once: every node in the group "town_evacuees" gets start_evacuation() and
## evacuation_started is emitted, so the player sees the crowd running to the school.
##
## Interface for anything that should react (pedestrians, cars): join the group
## EVACUEE_GROUP ("town_evacuees") and implement `start_evacuation() -> void`. It is called
## once, from a physics callback; it must not assume the player is anywhere in particular.
##
## The trigger boxes cover the whole town at street level, and the GroundFloor box covers
## the building's 1F (lobby, vestibule, the stairs exit next to the elevator) up to 2.4 m
## above the street only, so the upper floors never count. Starting already on the ground
## floor means the crowd is on its way by the time the player walks out of the entrance.
## It also fires if the player reaches the town another way, e.g. the gym area.
## If the player is already outside when the quake ends, it fires as the phase changes.
## Placed by docs/models/make_town_scene.py at the origin of scenes/world/neighborhood.tscn.

signal evacuation_started
## The player stepped out of the building onto the street after the quake. Unlike
## evacuation_started it fires every time (ScreenFlow checks the gas and the breaker here).
signal player_stepped_out

## ScreenFlow finds this node through the group (it sits in the neighbourhood scene).
const GROUP: StringName = &"town_evacuation"

const GameStateScript = preload("res://autoloads/game_state.gd")
## The group whose members get start_evacuation() (pedestrians, cars).
const EVACUEE_GROUP: StringName = &"town_evacuees"
const START_METHOD: StringName = &"start_evacuation"

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
## True once the evacuation has been started (it never fires twice).
var started: bool = false
## Set by a time slip: the player was in the trigger when the clock went back and is then
## moved back up into the building, so the list of overlapping bodies is stale until the
## player walks in again. Until then a phase change (the rewind to MITIGATION, and straight on
## to EVACUATION when everything is done) must not start the crowd.
var _wait_for_entry: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	if state == null and is_inside_tree():
		state = get_node_or_null(^"/root/GameState")
	body_entered.connect(_on_body_entered)
	if state != null and state.has_signal(&"phase_changed"):
		state.connect(&"phase_changed", _on_phase_changed)


## True after the quake (MITIGATION or EVACUATION).
func is_after_quake() -> bool:
	if state == null:
		return false
	var phase: int = int(state.get(&"current_phase"))
	return phase == GameStateScript.Phase.MITIGATION or phase == GameStateScript.Phase.EVACUATION


## The player is the CharacterBody3D with a first-person camera (walkers and cars are not).
static func is_player(body: Node) -> bool:
	return body is CharacterBody3D and body.get_node_or_null(^"Head/Camera3D") is Camera3D


func _on_body_entered(body: Node3D) -> void:
	if is_player(body):
		_wait_for_entry = false
		if is_after_quake():
			player_stepped_out.emit()
		player_left_building()


func _on_phase_changed(_new_phase: int) -> void:
	if started or _wait_for_entry or not is_after_quake() or not is_inside_tree() or not monitoring:
		return
	for body: Node3D in get_overlapping_bodies():
		if is_player(body):
			player_left_building()
			return


## Time slip (ScreenFlow): the clock went back to just after the quake, so the crowd is back
## where it stood then (every evacuee that has reset_after_time_slip()) and the evacuation can
## start again when the player next reaches the ground floor.
func reset_after_time_slip() -> void:
	started = false
	_wait_for_entry = true
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(EVACUEE_GROUP):
		if node.has_method(&"reset_after_time_slip"):
			node.call(&"reset_after_time_slip")


## Holds every townsperson still (or lets them go on): ScreenFlow calls it while a mission
## screen or a phone notification is open. Members of EVACUEE_GROUP with set_held(on) take
## part (pedestrians); the cars do not.
func hold_crowd(on: bool) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(EVACUEE_GROUP):
		if node.has_method(&"set_held"):
			node.call(&"set_held", on)


## The player is out on the street: start the crowd's evacuation, once, after the quake.
func player_left_building() -> void:
	if started or not is_after_quake():
		return
	started = true
	if is_inside_tree():
		get_tree().call_group(EVACUEE_GROUP, START_METHOD)
	evacuation_started.emit()
