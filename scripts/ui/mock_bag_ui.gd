extends Control

signal packing_finished

@onready var done_button: Button = $PanelContainer/VBoxContainer/SimulateDoneButton


func _ready() -> void:
	done_button.pressed.connect(_on_done_pressed)


func _on_done_pressed() -> void:
	GameState.complete_bag_packing(["water_2l", "flashlight", "first_aid"])
	packing_finished.emit()
