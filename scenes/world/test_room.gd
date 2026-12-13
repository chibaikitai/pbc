extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var bag_layer: CanvasLayer = $BagLayer
@onready var bag_ui: Control = $BagLayer/MockBagUI
@onready var debrief_layer: CanvasLayer = $DebriefLayer
@onready var debrief_ui: Control = $DebriefLayer/DebriefUI
@onready var debug_label: Label = $DebugUI/DebugStatusLabel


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
	debug_label.text = "Phase: %s (F5 = Force Quake)\nBag Packed: %s\nGas Off: %s\nBreaker Off: %s" % [
		phase_name,
		GameState.bag_packed,
		GameState.gas_shut_off,
		GameState.breaker_shut_off
	]

	for light in get_tree().get_nodes_in_group("apartment_lights"):
		if light is Node3D:
			light.visible = not GameState.breaker_shut_off


func _on_bag_packing_requested() -> void:
	bag_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_bag_packing_finished() -> void:
	bag_layer.visible = false
	player.can_move = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_evacuation_completed() -> void:
	if is_instance_valid(debrief_ui):
		debrief_ui.refresh_results()
	debrief_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
