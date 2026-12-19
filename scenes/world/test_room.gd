extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var bag_layer: CanvasLayer = $BagLayer
@onready var bag_ui: Control = $BagLayer/MockBagUI
@onready var debrief_layer: CanvasLayer = $DebriefLayer
@onready var debrief_ui: DebriefUI = $DebriefLayer/DebriefUI
@onready var screen_flow: ScreenFlow = $ScreenFlow
@onready var debug_label: Label = %DebugStatusLabel

const GO_HOME_FONT_SIZE: int = 30
const GO_HOME_COLOR: Color = Color(1.0, 0.82, 0.25)
const GO_HOME_OUTLINE: int = 9
@onready var objective_label: Label = %ObjectiveLabel
var gas_puzzle: Control
var breaker_puzzle: BreakerPuzzle
var quake_alert: VBoxContainer
var quake_hint: Label
## The game starts outside the building: until the player walks into their flat (HomeArrival),
## the PREP objective says "go to your home" (small, top left). Local to this controller.
var home_reached: bool = true


func _ready() -> void:
	GameState.reset_run()
	var inventory: PackingInventory = PackingInventory.new()
	inventory.player = player
	add_child(inventory)
	var pickups: PackingPickupSpawner = PackingPickupSpawner.new()
	add_child(pickups)
	GameState.bag_packing_requested.connect(_on_bag_packing_requested)
	GameState.evacuation_completed.connect(_on_evacuation_completed)
	GameState.state_changed.connect(_on_state_changed)
	if is_instance_valid(bag_ui):
		bag_ui.packing_finished.connect(_on_bag_packing_finished)
	screen_flow.elevator_trap_finished.connect(_show_debrief)
	var elevator: Node = get_node_or_null("Props/Exterior/Elevator")
	if elevator != null and elevator.has_signal(&"entrapment_triggered"):
		elevator.connect(&"entrapment_triggered", _on_elevator_trapped)
	debrief_ui.play_again_requested.connect(_on_play_again_requested)
	debrief_ui.return_to_title_requested.connect(_on_return_to_title_requested)
	# Beds are ready before this node: the hint under the quake text depends on being in bed.
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_signal(&"woke_up"):
			bed.connect(&"woke_up", _update_quake_alert)
	# The gym doors open without a phase change once the phase is EVACUATION already.
	for gym_door: Node in get_tree().get_nodes_in_group(GymDoor.GROUP):
		gym_door.connect(&"opened", _on_state_changed)
	_connect_home_arrival()
	_on_state_changed()
	# Layer 10 (like BagLayer): the 2D mini-games. Only one of them is open at a time.
	var puzzle_layer: CanvasLayer = CanvasLayer.new()
	puzzle_layer.name = "PuzzleLayer"
	puzzle_layer.layer = 10
	add_child(puzzle_layer)
	gas_puzzle = preload("res://scenes/ui/gas_valve_puzzle.tscn").instantiate()
	puzzle_layer.add_child(gas_puzzle)
	gas_puzzle.finished.connect(_on_gas_puzzle_finished)
	breaker_puzzle = preload("res://scenes/ui/breaker_puzzle.tscn").instantiate() as BreakerPuzzle
	puzzle_layer.add_child(breaker_puzzle)
	breaker_puzzle.finished.connect(_on_breaker_puzzle_finished)
	# The gas valve and the breaker ask for their mini-game; this controller opens it.
	for prop: Node in get_tree().get_nodes_in_group(ToggleInteractable.GROUP):
		prop.connect(&"shut_off_requested", _on_shut_off_requested)


## HomeArrival (the flat's hallway) tells us when the player is home. Without one (another
## level) there is no way home to show, so the normal objective shows from the start.
func _connect_home_arrival() -> void:
	var arrival: HomeArrival = get_tree().get_first_node_in_group(HomeArrival.GROUP) as HomeArrival
	if arrival == null:
		return
	home_reached = arrival.reached
	arrival.arrived.connect(_on_home_arrived)


func _on_home_arrived() -> void:
	home_reached = true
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
	# "Go to your home" sits in the top-left corner, larger and amber so it stands out;
	# the other objectives are centred in the normal style.
	var going_home: bool = _going_home()
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if going_home \
			else HORIZONTAL_ALIGNMENT_CENTER
	_style_objective(going_home)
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
			if _going_home():
				return GameText.get_text("objective.go_home")
			return GameText.get_text("objective.prep")
		GameState.Phase.QUAKE:
			if GameState.took_cover_in_quake:
				return GameText.get_text("objective.quake_in_cover")
			return GameText.get_text("objective.quake_take_cover")
		GameState.Phase.MITIGATION:
			return GameText.get_text("objective.mitigation")
		GameState.Phase.EVACUATION:
			if _gym_doors_open():
				return GameText.get_text("objective.enter_gym")
			return GameText.get_text("objective.evacuation")
	return ""


## The go-home objective is bigger and amber with a thick outline; the others use the
## label's own style from apartment_1k.tscn.
func _style_objective(going_home: bool) -> void:
	if going_home:
		objective_label.add_theme_font_size_override("font_size", GO_HOME_FONT_SIZE)
		objective_label.add_theme_color_override("font_color", GO_HOME_COLOR)
		objective_label.add_theme_constant_override("outline_size", GO_HOME_OUTLINE)
	else:
		objective_label.remove_theme_font_size_override("font_size")
		objective_label.remove_theme_color_override("font_color")
		objective_label.add_theme_constant_override("outline_size", 5)


## F3 (debug builds only) shows or hides the DebugUI phase/status readout (hidden by default).
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3 or key.physical_keycode == KEY_F3:
		var debug_ui: CanvasLayer = get_node_or_null(^"DebugUI") as CanvasLayer
		if debug_ui != null:
			debug_ui.visible = not debug_ui.visible


func _going_home() -> bool:
	return HomeArrival.go_home_pending(GameState.current_phase, home_reached)


## True once the gym doors are open: the last step is walking into the hall (GymShelterGoal).
func _gym_doors_open() -> bool:
	for gym_door: Node in get_tree().get_nodes_in_group(GymDoor.GROUP):
		if gym_door is GymDoor and (gym_door as GymDoor).is_open:
			return true
	return false


func _on_bag_packing_requested() -> void:
	bag_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Screen 15 (#16): the gas valve dials. The player is frozen while it is open.
func _open_gas_puzzle() -> void:
	if not player.can_move or gas_puzzle.visible:
		return
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	gas_puzzle.start_puzzle()


func _on_gas_puzzle_finished(success: bool) -> void:
	if success:
		GameState.set_gas_shut_off(true)
	_resume_after_puzzle()


## Screen 14 (#15): E on the gas valve opens Screen 15, E on the breaker opens Screen 16.
func _on_shut_off_requested(target_flag: String) -> void:
	if target_flag == "gas":
		_open_gas_puzzle()
	elif target_flag == "breaker":
		_open_breaker_puzzle()


## Screen 16 (#17): the breaker panel. The player is frozen while it is open.
func _open_breaker_puzzle() -> void:
	if not player.can_move or breaker_puzzle.is_open():
		return
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	breaker_puzzle.start_puzzle()


## Success records the breaker once (GameState ignores a repeat); cancel changes nothing.
## Either way the player gets control back in the same phase.
func _on_breaker_puzzle_finished(success: bool) -> void:
	if success:
		GameState.set_breaker_shut_off(true)
	_resume_after_puzzle()


func _resume_after_puzzle() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# One frame later, so the key that closed the puzzle is not also handled by the player.
	await get_tree().process_frame
	player.can_move = true


func _on_bag_packing_finished() -> void:
	bag_layer.visible = false
	# Screen 07: ScreenFlow shows the Preparation Score, then gives control back.
	screen_flow.show_preparation_result()


func _on_evacuation_completed() -> void:
	# A finished run (e.g. Game Over in the elevator) cannot continue or be cleared.
	if GameState.run_outcome != ResponseRecord.Outcome.IN_PROGRESS:
		return
	# Reaching the exit ends the run as a Game Clear, so the finished run cannot continue.
	GameState.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	_show_debrief()


## Screen 18 (#19): the elevator stopped with the player inside. The choice and the Game Over
## are recorded first, so Screen 20 and the scoring see them.
func _on_elevator_trapped() -> void:
	GameState.choose_evacuation_route(ResponseRecord.Route.ELEVATOR)
	GameState.end_run(ResponseRecord.Outcome.GAME_OVER_ELEVATOR)
	player.can_move = false
	screen_flow.show_elevator_trap()


func _show_debrief() -> void:
	# Screen 20: the scores come from the recorded run data through the shared Scoring code.
	var packed: Array[String] = GameState.packed_items
	var record: ResponseRecord = GameState.get_response_record()
	debrief_ui.show_result(Scoring.calculate_final(packed, record), record.outcome)
	debrief_layer.visible = true
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Play Again: a new run straight from Screen 03 (Mission 1 introduction), without the title.
func _on_play_again_requested() -> void:
	ScreenFlow.skip_title_on_next_load()
	_start_new_run()


## Return to Title: a new run that starts at Screen 01 (ScreenFlow's first step).
func _on_return_to_title_requested() -> void:
	_start_new_run()


func _start_new_run() -> void:
	# Clear every flag, packed item and route so nothing from this run leaks into the next.
	GameState.reset_run()
	get_tree().reload_current_scene()
