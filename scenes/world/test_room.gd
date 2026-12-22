extends Node3D
## Main level controller for `apartment_1k.tscn`. Wires `GameState`, `ScreenFlow`,
## `PackingInventory`, the HUD objective banner, the gas/breaker 2D puzzles, and `DebriefUI`.

@onready var player: CharacterBody3D = $Player
@onready var debrief_layer: CanvasLayer = $DebriefLayer
@onready var debrief_ui: DebriefUI = $DebriefLayer/DebriefUI
@onready var screen_flow: ScreenFlow = $ScreenFlow
@onready var debug_label: Label = %DebugStatusLabel

const INJURY_VIGNETTE_SCENE: PackedScene = preload("res://scenes/ui/injury_vignette.tscn")

## The mission strip (top left) copies the look of the mission message screens (message_screen.tscn):
## dark card, amber left edge, amber small chip, white text.
const MISSION_ACCENT: Color = Color(1.0, 0.72, 0.2)
const MISSION_CARD: Color = Color(0.09, 0.1, 0.13, 0.9)
const MISSION_CHIP_SIZE: int = 18
const MISSION_TEXT_SIZE: int = 22
@onready var objective_label: Label = %ObjectiveLabel
var gas_puzzle: Control
var breaker_puzzle: BreakerPuzzle
const QUAKE_ALERT_BOTTOM: float = 0.4 ## the quake alert uses the screen above this height (0..1)
var quake_alert: VBoxContainer
var quake_hint: Label
## The one-line mission strip at the top left: chip ("Mission 1-1") and the current objective.
var mission_panel: PanelContainer
var mission_chip: Label
var mission_text: KeywordLabel
## The game starts outside the building: until the player walks into their flat (HomeArrival),
## the PREP objective says "go to your home" (top left), then "pack your emergency bag" until the
## bag is packed; after that the banner is empty until the quake. Local to this controller.
var home_reached: bool = true
## True once the Mission 2 message screen (Screen 13) was shown; the top-left Mission 2 waits for it.
## It starts over with PREP (a new run, or the time slip).
var mission2_shown: bool = false
## True once the Mission 1-2 message screen was shown (a step into the flat); the top-left Mission 1-2
## waits for it, like Mission 2 does. Without a HomeArrival (another level) it starts true.
var mission12_shown: bool = false
## True once the Mission 1-1 message screen was shown (Game Start, after the title and the old lady);
## the top-left Mission 1-1 waits for it. A reloaded run that skips the title starts with it shown.
var mission11_shown: bool = false
## True once the player has stepped out of the building after the quake (TownEvacuation): Mission 3
## (go to the shelter) starts then, not when the breaker, gas and bag are done. Reset with PREP.
var stepped_out: bool = false
## Red border shown while the head is hurt (InjuryRules: the quake ended without desk cover).
var injury_vignette: InjuryVignette


func _ready() -> void:
	# Before the first 3D frame: fewer shader variants to compile in the browser (see the script).
	OneSidedMaterials.apply(self)
	MaterialTrim.apply(self)
	GameState.reset_run()
	injury_vignette = INJURY_VIGNETTE_SCENE.instantiate() as InjuryVignette
	add_child(injury_vignette)
	var inventory: PackingInventory = PackingInventory.new()
	inventory.player = player
	add_child(inventory)
	var pickups: PackingPickupSpawner = PackingPickupSpawner.new()
	add_child(pickups)
	add_child(QuakeAftermath.new())
	# After the pickups exist, before the first 3D frame: one shader for most materials.
	ShaderKeyUnify.apply(self)
	GameState.evacuation_completed.connect(_on_evacuation_completed)
	GameState.state_changed.connect(_on_state_changed)
	screen_flow.elevator_trap_finished.connect(_show_debrief)
	var elevator: Node = get_node_or_null("Props/Exterior/Elevator")
	if elevator != null and elevator.has_signal(&"entrapment_triggered"):
		elevator.connect(&"entrapment_triggered", _on_elevator_trapped)
	debrief_ui.play_again_requested.connect(_on_play_again_requested)
	debrief_ui.return_to_title_requested.connect(_on_return_to_title_requested)
	screen_flow.title_screen.language_changed.connect(_on_return_to_title_requested)
	# Beds are ready before this node: the hint under the quake text depends on being in bed.
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_signal(&"woke_up"):
			bed.connect(&"woke_up", _update_quake_alert)
	_connect_home_arrival()
	screen_flow.step_changed.connect(_on_step_changed)
	# "Play Again" starts straight at the Mission 1-1 screen, before this controller connected.
	mission11_shown = screen_flow.current_step == ScreenFlow.Step.MISSION1_INTRO
	# [M] inside Profile / Bag / Guide jumps to the mission screen.
	$ExplorationUI.mission_key_provider = _mission_screen_key
	var entrance: EntranceExitTrigger = get_tree().get_first_node_in_group(EntranceExitTrigger.GROUP) \
			as EntranceExitTrigger
	if entrance != null:
		entrance.player_exited.connect(_on_player_exited_entrance)
	_on_state_changed()
	# Layer 10: the 2D mini-games (gas valve and breaker). Only one of them is open at a time.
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
		mission12_shown = true
		return
	home_reached = arrival.reached
	arrival.arrived.connect(_on_home_arrived)


func _on_home_arrived() -> void:
	home_reached = true
	_on_state_changed()


func _on_step_changed(step: ScreenFlow.Step) -> void:
	if step == ScreenFlow.Step.MISSION1_INTRO and not mission11_shown:
		mission11_shown = true
		_on_state_changed()
	if step == ScreenFlow.Step.MISSION1_2_INTRO and not mission12_shown:
		mission12_shown = true
		_on_state_changed()
	if step == ScreenFlow.Step.MISSION2_INTRO and not mission2_shown:
		mission2_shown = true
		_on_state_changed()


func _on_player_exited_entrance() -> void:
	# Only walking out of the entrance with everything done (EVACUATION) completes Mission 2; with
	# the gas or the breaker still on (MITIGATION) it stays Mission 2 (the time slip follows).
	stepped_out = GameState.current_phase == GameState.Phase.EVACUATION
	_on_state_changed()


func _on_state_changed() -> void:
	if GameState.current_phase == GameState.Phase.PREP:
		mission2_shown = false
	if GameState.current_phase != GameState.Phase.EVACUATION:
		# Also after a time slip (back in MITIGATION): the way out starts over.
		stepped_out = false
	if MissionRules.should_start_evacuation(GameState.current_phase, GameState.bag_packed,
			GameState.gas_shut_off, GameState.breaker_shut_off):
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
	_update_injury()
	_update_mission_strip()
	_update_quake_alert()

	for light in get_tree().get_nodes_in_group("apartment_lights"):
		if light is Node3D:
			light.visible = not GameState.breaker_shut_off


## The head is hurt after a quake without desk cover (InjuryRules): the player slows down and the
## red border shows, for the rest of the run (time slips keep the cover flag).
func _update_injury() -> void:
	var hurt: bool = InjuryRules.is_head_injured(GameState.current_phase, GameState.took_cover_in_quake)
	if "injured" in player:
		player.set("injured", hurt)
	if injury_vignette != null:
		injury_vignette.set_injured(hurt)


## During the quake the instruction is shown large and red in the middle of the screen
## (until the player takes cover), so it cannot be missed. The top banner hides meanwhile.
func _update_quake_alert() -> void:
	var urgent: bool = GameState.current_phase == GameState.Phase.QUAKE and not GameState.took_cover_in_quake
	if quake_alert == null:
		quake_alert = _build_quake_alert()
		$HUD.add_child(quake_alert)
	quake_alert.visible = urgent
	objective_label.visible = not urgent and not debrief_layer.visible
	# In bed the way out is [E]. Once up there is no line here: aiming at the desk shows
	# "[E] Hide under the desk" in red next to the crosshair (DeskHide).
	quake_hint.visible = _player_is_in_bed()
	if quake_hint.visible:
		quake_hint.text = GameText.format("objective.quake_leave_bed_hint", [InputLabels.for_action(&"interact")])


func _player_is_in_bed() -> bool:
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_method(&"is_in_bed") and bed.call(&"is_in_bed"):
			return true
	return false


## A centered column: the instruction (large, red) and a small hint line (only in bed). It fills only
## the upper part of the screen so it stays clear of the interaction prompt under the crosshair.
func _build_quake_alert() -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.anchor_bottom = QUAKE_ALERT_BOTTOM
	box.offset_bottom = 0.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title: Label = _make_alert_label(GameText.get_text("objective.quake_take_cover"), 44, Color(1.0, 0.15, 0.15))
	var hint: Label = _make_alert_label("", 22, Color(1.0, 0.15, 0.15))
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
	# A mission (1-1, 1-2, 2, 3) shows in the top-left strip instead (_update_mission_strip).
	match GameState.current_phase:
		GameState.Phase.QUAKE:
			if GameState.took_cover_in_quake:
				return GameText.get_text("objective.quake_in_cover")
			return GameText.get_text("objective.quake_take_cover")
	return ""


## The mission screen [M] shows. In PREP it is always Mission 1's, even once the bag is packed.
func _mission_screen_key() -> StringName:
	var key: StringName = MissionRules.screen_key(_current_mission())
	if key == &"" and GameState.current_phase == GameState.Phase.PREP:
		return MissionRules.screen_key(MissionRules.ID_1_2 if home_reached else MissionRules.ID_1_1)
	return key


func _current_mission() -> String:
	# Nothing at the top left before the Mission 1-1 screen (title, old lady).
	if GameState.current_phase == GameState.Phase.PREP and not mission11_shown:
		return MissionRules.NONE
	# Mission 1-2 starts with its own screen, a step into the flat: until then it is still 1-1.
	return MissionRules.mission_id(GameState.current_phase, home_reached and mission12_shown, GameState.bag_packed,
			mission2_shown, stepped_out, _leak_cause(), _elevator_slip())


## What is still on after a time slip (HomeFire.Cause), so the mission becomes "Prevent the ... Leak".
func _leak_cause() -> int:
	return HomeFire.leak_cause_after_slip(GameState.time_slips, screen_flow.last_slip_by_elevator(),
			GameState.gas_shut_off, GameState.breaker_shut_off)


## True when the last time slip was the elevator one (until a new run).
func _elevator_slip() -> bool:
	return GameState.time_slips > 0 and screen_flow.last_slip_by_elevator()


## The mission strip: one line at the top left, "Mission 1-1" in an amber chip, then what to do
## now. Hidden when there is no mission (the quake, or the bag is packed).
func _update_mission_strip() -> void:
	if mission_panel == null:
		_build_mission_strip()
	var mission: String = _current_mission()
	# The result screen (Screen 20) hides the strip: it would show through the backdrop behind
	# the run time in the top-left corner.
	mission_panel.visible = mission != MissionRules.NONE and not debrief_layer.visible
	if not mission_panel.visible:
		return
	# "Mission 1-1: Go Home" -> the chip keeps only "Mission 1-1".
	mission_chip.text = GameText.get_text(MissionRules.title_key(mission)).split(":")[0]
	mission_text.set_marked_text(GameText.get_marked(MissionRules.objective_key(mission)))


func _build_mission_strip() -> void:
	mission_panel = PanelContainer.new()
	mission_panel.name = "MissionStrip"
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	mission_panel.offset_left = 24.0
	mission_panel.offset_top = 16.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = MISSION_CARD
	style.border_color = MISSION_ACCENT
	style.border_width_left = 6
	style.set_corner_radius_all(10)
	style.content_margin_left = 16.0
	style.content_margin_right = 18.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	mission_panel.add_theme_stylebox_override("panel", style)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	mission_panel.add_child(row)
	mission_chip = Label.new()
	mission_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_chip.add_theme_color_override("font_color", MISSION_ACCENT)
	mission_chip.add_theme_font_size_override("font_size", MISSION_CHIP_SIZE)
	row.add_child(mission_chip)
	mission_text = KeywordLabel.new()
	# One line, as wide as its text (the strip grows with it).
	mission_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	mission_text.set_font_size(MISSION_TEXT_SIZE)
	row.add_child(mission_text)
	$HUD.add_child(mission_panel)


## F3 (debug builds only) shows or hides the DebugUI phase/status readout (hidden by default).
func _unhandled_input(event: InputEvent) -> void:
	# [M]: read the current mission's screen again, and [M] again closes it (not only in debug
	# builds).
	if event.is_action_pressed(&"mission_review") and not event.is_echo():
		if screen_flow.is_reviewing_mission():
			get_viewport().set_input_as_handled()
			screen_flow.close_mission_review()
			return
		var key: StringName = _mission_screen_key()
		if key != &"" and screen_flow.can_review_mission():
			get_viewport().set_input_as_handled()
			screen_flow.review_mission(key)
		return
	if not OS.is_debug_build():
		return
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3 or key.physical_keycode == KEY_F3:
		var debug_ui: CanvasLayer = get_node_or_null(^"DebugUI") as CanvasLayer
		if debug_ui != null:
			debug_ui.visible = not debug_ui.visible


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


func _on_evacuation_completed() -> void:
	# A finished run (e.g. Game Over in the elevator) cannot continue or be cleared.
	if GameState.run_outcome != ResponseRecord.Outcome.IN_PROGRESS:
		return
	# Reaching the exit ends the run as a Game Clear, so the finished run cannot continue.
	GameState.end_run(ResponseRecord.Outcome.GAME_CLEAR)
	_show_debrief()


## The elevator stopped with the player inside after the quake. It is not a Game Over any more:
## the player is told why that was wrong and goes back in time (ScreenFlow.show_elevator_slip),
## like after the apartment fire. GameState.time_slips counts it.
func _on_elevator_trapped() -> void:
	player.can_move = false
	screen_flow.show_elevator_slip()


func _show_debrief() -> void:
	# Screen 20: the scores come from the recorded run data through the shared Scoring code.
	var packed: Array[String] = GameState.packed_items
	var record: ResponseRecord = GameState.get_response_record()
	# The time score runs from the start of the quake to the shelter; the screen shows the whole run.
	record.clear_seconds = screen_flow.quake_seconds()
	# The result screen is opaque: ScreenFlow stops drawing the 3D world behind it, and stops
	# the run clock, so the time shown is the final one.
	screen_flow.show_final_result_backdrop()
	debrief_ui.show_result(Scoring.calculate_final(packed, record), record.outcome,
			screen_flow.run_seconds())
	debrief_layer.visible = true
	_update_mission_strip()
	objective_label.visible = false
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
