class_name FriendMessageTrigger
extends Area3D
## The ground-floor lobby just inside the autolock glass doors. On the way home (PREP) the
## player's friend sends a Chat App message the first time they walk in here: this trigger only
## reports the player (player_entered, every time); ScreenFlow decides whether to show it (once
## per run, only in PREP). It keeps no GameState field and never changes the phase.

signal player_entered

const GROUP: StringName = &"friend_message_trigger"


func _ready() -> void:
	add_to_group(GROUP)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if GymShelterGoal.is_player(body):
		player_entered.emit()
