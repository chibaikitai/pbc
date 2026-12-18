extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var bag_layer: CanvasLayer = $BagLayer
@onready var bag_ui: Control = $BagLayer/MockBagUI
@onready var debrief_layer: CanvasLayer = $DebriefLayer
@onready var debrief_ui: DebriefUI = $DebriefLayer/DebriefUI
@onready var screen_flow: ScreenFlow = $ScreenFlow
@onready var debug_label: Label = %DebugStatusLabel
@onready var objective_label: Label = %ObjectiveLabel
var gas_puzzle: Control


func _ready() -> void:
	GameState.reset_run()
	GameState.bag_packing_requested.connect(_on_bag_packing_requested)
	GameState.gas_puzzle_requested.connect(_on_gas_puzzle_requested)
	GameState.evacuation_completed.connect(_on_evacuation_completed)
	GameState.state_changed.connect(_on_state_changed)
	if is_instance_valid(bag_ui):
		bag_ui.packing_finished.connect(_on_bag_packing_finished)
	debrief_ui.play_again_requested.connect(_on_play_again_requested)
	debrief_ui.return_to_title_requested.connect(_on_return_to_title_requested)
	_on_state_changed()
	var gas_layer: CanvasLayer = CanvasLayer.new()
	gas_layer.layer = 10
	add_child(gas_layer)
	gas_puzzle = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate()
	gas_layer.add_child(gas_puzzle)
	gas_puzzle.finished.connect(_on_gas_puzzle_finished)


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
	_style_objective_label()

	for light in get_tree().get_nodes_in_group("apartment_lights"):
		if light is Node3D:
			light.visible = not GameState.breaker_shut_off


## During the quake the instruction is shown large and red so it cannot be missed.
func _style_objective_label() -> void:
	var urgent: bool = GameState.current_phase == GameState.Phase.QUAKE and not GameState.took_cover_in_quake
	if urgent:
		objective_label.add_theme_color_override("font_color", Color(1.0, 0.15, 0.15))
		objective_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
		objective_label.add_theme_constant_override("outline_size", 10)
		objective_label.add_theme_font_size_override("font_size", 36)
	else:
		objective_label.remove_theme_color_override("font_color")
		objective_label.remove_theme_color_override("font_outline_color")
		objective_label.remove_theme_constant_override("outline_size")
		objective_label.remove_theme_font_size_override("font_size")


func _get_objective_text() -> String:
	match GameState.current_phase:
		GameState.Phase.PREP:
			return GameText.get_text("objective.prep")
		GameState.Phase.QUAKE:
			if GameState.took_cover_in_quake:
				return GameText.get_text("objective.quake_in_cover")
			return GameText.get_text("objective.quake_take_cover")
		GameState.Phase.MITIGATION:
			return GameText.get_text("objective.mitigation")
		GameState.Phase.EVACUATION:
			return GameText.get_text("objective.evacuation")
	return ""


func _on_bag_packing_requested() -> void:
	bag_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_gas_puzzle_requested() -> void:
	if not player.can_move:
		return
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	gas_puzzle.start_puzzle()


func _on_gas_puzzle_finished(success: bool) -> void:
	if success:
		GameState.set_gas_shut_off(true)
	player.can_move = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_bag_packing_finished() -> void:
	bag_layer.visible = false
	# Screen 07: ScreenFlow shows the Preparation Score, then gives control back.
	screen_flow.show_preparation_result()


func _on_evacuation_completed() -> void:
	# Reaching the exit ends the run as a Game Clear, so the finished run cannot continue.
	GameState.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	# Screen 20: the scores come from the recorded run data through the shared Scoring code.
	var packed: Array[String] = GameState.packed_items
	var record: ResponseRecord = GameState.get_response_record()
	debrief_ui.show_result(Scoring.calculate_final(packed, record), record.outcome)
	debrief_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_play_again_requested() -> void:
	_start_new_run()


func _on_return_to_title_requested() -> void:
	# TODO(#2): open Screen 01 (title) once it exists. Until then, start from the first screen.
	_start_new_run()


func _start_new_run() -> void:
	# Clear every flag, packed item and route so nothing from this run leaks into the next.
	GameState.reset_run()
	get_tree().reload_current_scene()
