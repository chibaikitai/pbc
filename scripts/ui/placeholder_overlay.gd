class_name PlaceholderOverlay
extends Control
## Temporary overlay used until the real Profile / Bag / Guide screens exist.
## Real overlays should keep the same interface: open(), close(), is_open(), closed signal.

signal closed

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
	hint_label.text = "Press [%s] again to close" % InputLabels.for_action(toggle_action)


func set_hint(text: String) -> void:
	hint_label.text = text


func open() -> void:
	visible = true


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible
