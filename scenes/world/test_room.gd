extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var bag_layer: CanvasLayer = $BagLayer
@onready var bag_ui: Control = $BagLayer/MockBagUI
@onready var debrief_layer: CanvasLayer = $DebriefLayer
@onready var debrief_ui: Control = $DebriefLayer/DebriefUI
@onready var screen_flow: ScreenFlow = $ScreenFlow
@onready var debug_label: Label = %DebugStatusLabel
@onready var objective_label: Label = %ObjectiveLabel


func _ready() -> void:
	GameState.reset_run()
	GameState.bag_packing_requested.connect(_on_bag_packing_requested)
	GameState.evacuation_completed.connect(_on_evacuation_completed)
	GameState.state_changed.connect(_on_state_changed)
	if is_instance_valid(bag_ui):
		bag_ui.packing_finished.connect(_on_bag_packing_finished)
	_on_state_changed()


func _on_state_changed() -> void:
	if GameState.current_phase == GameState.Phase.MITIGATION \
			and GameState.bag_packed \
			and GameState.gas_shut_off \
			and GameState.breaker_shut_off:
		GameState.set_phase(GameState.Phase.EVACUATION)
		return

	var phase_name: String = GameState.Phase.keys()[GameState.current_phase]
	debug_label.text = "Phase: %s (F5 = Force Quake)\nCover: %s | Bag: %s\nGas Off: %s | Breaker Off: %s" % [
		phase_name,
		GameState.took_cover_in_quake,
		GameState.bag_packed,
		GameState.gas_shut_off,
		GameState.breaker_shut_off
	]
	objective_label.text = _get_objective_text()

	for light in get_tree().get_nodes_in_group("apartment_lights"):
		if light is Node3D:
			light.visible = not GameState.breaker_shut_off


func _get_objective_text() -> String:
	match GameState.current_phase:
		GameState.Phase.PREP:
			return "Prepare for an earthquake (pack your bag or explore)"
		GameState.Phase.QUAKE:
			if GameState.took_cover_in_quake:
				return "Stay under cover until the shaking stops!"
			return "EARTHQUAKE! Crouch [C] and take cover under the table!"
		GameState.Phase.MITIGATION:
			return "Shut off gas & breaker, pack your bag, then head to the exit"
		GameState.Phase.EVACUATION:
			return "All safety checks done — evacuate through the exit door!"
	return ""


func _on_bag_packing_requested() -> void:
	bag_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_bag_packing_finished() -> void:
	bag_layer.visible = false
	# Screen 07: ScreenFlow shows the Preparation Score, then gives control back.
	screen_flow.show_preparation_result()


func _on_evacuation_completed() -> void:
	if is_instance_valid(debrief_ui):
		debrief_ui.refresh_results()
	debrief_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
