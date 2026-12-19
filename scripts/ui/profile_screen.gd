class_name ProfileScreen
extends OverlayScreen
## Player profile: who you are, the current mission and evacuation-area information.

## Input action that opens/closes this overlay (used for the on-screen hint).
@export var toggle_action: StringName = &"profile_toggle"

## Group ScreenFlow tells which time slip ran last (set_elevator_slip).
const GROUP: StringName = &"profile_screen"

## True when the last time slip was the elevator one: no leak mission then.
var _elevator_slip: bool = false

@onready var title_label: Label = %TitleLabel
@onready var about_heading: Label = %AboutHeading
@onready var about_label: Label = %AboutLabel
@onready var mission_heading: Label = %MissionHeading
@onready var mission_label: KeywordLabel = %MissionLabel
@onready var area_heading: Label = %AreaHeading
@onready var area_label: Label = %AreaLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	add_to_group(GROUP)
	visible = false
	title_label.text = ScreenTexts.PROFILE["title"]
	about_heading.text = ScreenTexts.PROFILE["about_heading"]
	about_label.text = ScreenTexts.PROFILE["about"]
	mission_heading.text = ScreenTexts.PROFILE["mission_heading"]
	area_heading.text = ScreenTexts.PROFILE["area_heading"]
	area_label.text = ScreenTexts.PROFILE["area"]
	hint_label.text = GameText.format("screen.close_hint", [InputLabels.for_action(toggle_action)])


func set_elevator_slip(value: bool) -> void:
	_elevator_slip = value


func _on_opening() -> void:
	var phase_key: StringName = StringName(GameState.Phase.keys()[GameState.current_phase])
	mission_label.set_marked_text(str(ScreenTexts.PROFILE_MISSIONS.get(phase_key, "")))
	# After a time slip the mission is what to prevent, until it is prevented.
	if GameState.current_phase == GameState.Phase.MITIGATION or GameState.current_phase == GameState.Phase.EVACUATION:
		var leak_key: StringName = HomeFire.profile_mission_key(GameState.time_slips,
				GameState.gas_shut_off, GameState.breaker_shut_off, _elevator_slip)
		if leak_key != &"":
			mission_label.set_marked_text(str(ScreenTexts.PROFILE_LEAK_MISSIONS[leak_key]))
