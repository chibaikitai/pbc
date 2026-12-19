class_name HomeArrival
extends Area3D
## The player's flat (Room 601, 6F): the game starts outside the apartment building, so the
## first goal is to go home. This trigger covers the flat's hallway just past the genkan step;
## the first time the player walks in, `arrived` fires once and `reached` stays true for the
## rest of the run (a new run reloads the scene). The level controller (test_room.gd) shows
## the "go to your home" objective until then (see go_home_pending()), then "pack your
## emergency bag" until the bag is packed (see prep_objective_key()), then nothing for the rest
## of PREP. It keeps no GameState field and never changes the phase.

signal arrived

const GameStateScript = preload("res://autoloads/game_state.gd")
const GROUP: StringName = &"home_arrival"

var reached: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_body_entered)


## True while the "go to your home" objective should show: still PREP and not home yet.
## After PREP (the quake starts in the bed, inside the flat) it never shows again.
static func go_home_pending(phase: int, home_reached: bool) -> bool:
	return phase == GameStateScript.Phase.PREP and not home_reached


## The PREP objective's GameText key: go home first, then pack the emergency bag (the friend's
## Chat App message in the lobby asks for it), then none (""). Outside PREP: "".
static func prep_objective_key(phase: int, home_reached: bool, bag_packed: bool) -> String:
	if phase != GameStateScript.Phase.PREP:
		return ""
	if not home_reached:
		return "objective.go_home"
	if not bag_packed:
		return "objective.pack_bag"
	return ""


func _on_body_entered(body: Node3D) -> void:
	if GymShelterGoal.is_player(body):
		reach()


## The player is home: `arrived` fires once.
func reach() -> void:
	if reached:
		return
	reached = true
	arrived.emit()
