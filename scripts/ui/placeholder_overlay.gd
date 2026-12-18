class_name PlaceholderOverlay
extends OverlayScreen
## Temporary overlay used until the real Profile / Bag / Guide screens exist.
## Real overlays should keep the same interface: open(), close(), is_open(), closed signal.

@export var title: String = "Overlay"
@export var body: String = "Coming soon."
## Input action that opens/closes this overlay (used only for the on-screen hint).
@export var toggle_action: StringName = &""

@onready var title_label: Label = %TitleLabel
@onready var body_label: Label = %BodyLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	visible = false
	title_label.text = title
	body_label.text = body
	hint_label.text = GameText.format("screen.close_hint", [InputLabels.for_action(toggle_action)])
