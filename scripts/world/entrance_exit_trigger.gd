class_name EntranceExitTrigger
extends Area3D
## The street just outside the apartment building's entrance archway. When the player walks out
## of the entrance and onto this strip, `player_exited` is emitted (every time they enter it).
## Mission 3 starts here: test_room.gd and ScreenFlow decide what it means (only in EVACUATION,
## that is with the breaker, gas and bag done). It keeps no GameState field and never changes the
## phase.

signal player_exited

const GROUP: StringName = &"entrance_exit_trigger"


func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if GymShelterGoal.is_player(body):
		player_exited.emit()
