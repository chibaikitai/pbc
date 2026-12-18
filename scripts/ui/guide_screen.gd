class_name GuideScreen
extends OverlayScreen
## "How to Play" controls list. It has no dependency on the player or the apartment scene,
## so the Title screen can instance the same scene.

## Input action that opens/closes this overlay (used for the on-screen hint).
@export var toggle_action: StringName = &"guide_toggle"

## Each row: the input actions to show, and what they do. Key names come from the InputMap.
const ROWS: Array = [
	[[&"move_forward", &"move_left", &"move_back", &"move_right"], "Move   ↑ ← ↓ →   (forward / left / back / right)"],
	[[&"interact"], "Interact / Continue"],
	[[&"crouch"], "Crouch (hold)"],
	[[&"profile_toggle"], "Profile"],
	[[&"bag_toggle"], "Bag"],
	[[&"guide_toggle"], "How to Play"],
]

@onready var title_label: Label = %TitleLabel
@onready var rows_container: GridContainer = %RowsContainer
@onready var note_label: Label = %NoteLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	visible = false
	title_label.text = ScreenTexts.GUIDE_TITLE
	note_label.text = ScreenTexts.GUIDE_MOUSE_NOTE
	hint_label.text = "Press [%s] again to close" % InputLabels.for_action(toggle_action)
	_build_rows()


func _build_rows() -> void:
	for row: Array in ROWS:
		var key_label := Label.new()
		key_label.text = _keys_text(row[0])
		key_label.custom_minimum_size = Vector2(160, 0)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var action_label := Label.new()
		action_label.text = row[1]
		action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows_container.add_child(key_label)
		rows_container.add_child(action_label)


func _keys_text(actions: Array) -> String:
	var keys: PackedStringArray = []
	for action: StringName in actions:
		keys.append(InputLabels.for_action(action))
	return " ".join(keys)
