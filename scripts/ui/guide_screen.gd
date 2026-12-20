class_name GuideScreen
extends OverlayScreen
## "How to Play" controls list. It has no dependency on the player or the apartment scene,
## so the Title screen can instance the same scene.

## Input action that opens/closes this overlay (used for the on-screen hint).
@export var toggle_action: StringName = &"guide_toggle"
## GameText key of the hint line; it takes the toggle_action key name as %s.
## The Title screen uses its own "back" hint (the guide is closed differently there).
@export var hint_key: String = "screen.close_hint"

## Each row: the input actions to show, and the GameText key of what they do.
## Key names come from the InputMap.
const ROWS: Array = [
	[[&"move_forward", &"move_left", &"move_back", &"move_right"], "screen.guide.move"],
	[[&"interact"], "screen.guide.interact"],
	[[&"crouch"], "screen.guide.crouch"],
	[[&"profile_toggle"], "screen.guide.profile"],
	[[&"bag_toggle"], "screen.guide.bag"],
	[[&"guide_toggle"], "screen.guide.guide"],
	[[&"phone_toggle"], "screen.guide.phone"],
]

@onready var title_label: Label = %TitleLabel
@onready var rows_container: GridContainer = %RowsContainer
@onready var note_label: Label = %NoteLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	visible = false
	title_label.text = ScreenTexts.guide_title()
	note_label.text = ScreenTexts.guide_mouse_note()
	hint_label.text = GameText.format(hint_key, [InputLabels.for_action(toggle_action)])
	_build_rows()


func _build_rows() -> void:
	for row: Array in ROWS:
		var key_label := Label.new()
		key_label.text = _keys_text(row[0])
		key_label.custom_minimum_size = Vector2(160, 0)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var action_label := Label.new()
		action_label.text = GameText.get_text(row[1])
		action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows_container.add_child(key_label)
		rows_container.add_child(action_label)


func _keys_text(actions: Array) -> String:
	var keys: PackedStringArray = []
	for action: StringName in actions:
		keys.append(InputLabels.for_action(action))
	return " ".join(keys)
