extends Control

@onready var results_label: Label = $PanelContainer/VBoxContainer/ResultsLabel
@onready var restart_button: Button = $PanelContainer/VBoxContainer/RestartButton


func _ready() -> void:
	restart_button.pressed.connect(_on_restart_pressed)


func refresh_results() -> void:
	var bag_status := "Yes (%s)" % ", ".join(GameState.packed_items) if GameState.bag_packed else "No"
	var gas_status := "Yes" if GameState.gas_shut_off else "No"
	var breaker_status := "Yes" if GameState.breaker_shut_off else "No"

	var all_safe := GameState.bag_packed and GameState.gas_shut_off and GameState.breaker_shut_off
	var summary := "All safety checks completed!" if all_safe else "Some safety steps were missed."

	results_label.text = (
		"Bag Packed: %s\nGas Shut Off: %s\nBreaker Shut Off: %s\n\n%s"
		% [bag_status, gas_status, breaker_status, summary]
	)


func _on_restart_pressed() -> void:
	GameState.reset_run()
	get_tree().reload_current_scene()
