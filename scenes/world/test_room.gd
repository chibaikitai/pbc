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
var quake_alert: VBoxContainer
var quake_hint: Label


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
	# Beds are ready before this node: the hint under the quake text depends on being in bed.
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_signal(&"woke_up"):
			bed.connect(&"woke_up", _update_quake_alert)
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
	_update_quake_alert()

	for light in get_tree().get_nodes_in_group("apartment_lights"):
		if light is Node3D:
			light.visible = not GameState.breaker_shut_off


## During the quake the instruction is shown large and red in the middle of the screen
## (until the player takes cover), so it cannot be missed. The top banner hides meanwhile.
func _update_quake_alert() -> void:
	var urgent: bool = GameState.current_phase == GameState.Phase.QUAKE and not GameState.took_cover_in_quake
	if quake_alert == null:
		quake_alert = _build_quake_alert()
		$HUD.add_child(quake_alert)
	quake_alert.visible = urgent
	objective_label.visible = not urgent
	# In bed the way out is [E]; once up, the protective action is crouching.
	if _player_is_in_bed():
		quake_hint.text = GameText.format("objective.quake_leave_bed_hint", [InputLabels.for_action(&"interact")])
	else:
		quake_hint.text = GameText.format("objective.quake_crouch_hint", [InputLabels.for_action(&"crouch")])


func _player_is_in_bed() -> bool:
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_method(&"is_in_bed") and bed.call(&"is_in_bed"):
			return true
	return false


## A centered column: the instruction (large, red) and the crouch key hint (small).
func _build_quake_alert() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: Label = _make_alert_label(GameText.get_text("objective.quake_take_cover"), 44, Color(1.0, 0.15, 0.15))
	var hint: Label = _make_alert_label(
			GameText.format("objective.quake_crouch_hint", [InputLabels.for_action(&"crouch")]), 22, Color(1.0, 0.15, 0.15))
	box.add_child(title)
	box.add_child(hint)
	quake_hint = hint
	return box


func _make_alert_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 12 if font_size > 30 else 6)
	label.add_theme_font_size_override("font_size", font_size)
	return label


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
