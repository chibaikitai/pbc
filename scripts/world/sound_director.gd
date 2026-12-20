class_name SoundDirector
extends Node
## Plays the phase-based ambience and interaction sounds using plain 2D audio players.

## Seconds a loop takes to fade in or out.
const FADE_SECONDS: float = 1.0
const SILENT_DB: float = -60.0
## The street side of the entrance when the scene has no EntranceExitTrigger.
const DEFAULT_ENTRANCE_Z: float = -11.3
const FIRST_SIREN_DELAY: float = 0.35
const SIREN_PAUSE_MIN: float = 2.2
const SIREN_PAUSE_MAX: float = 5.0
const INDOOR_SIREN_DAMPING_DB: float = 7.0

var player: Node3D
## Returns true while the title screen is open (set by ScreenFlow).
var title_open: Callable = Callable()

var _loops: Dictionary = {}
var _wanted: Dictionary = {}
var _entrance_z: float = DEFAULT_ENTRANCE_Z
var _siren: AudioStreamPlayer
var _siren_gap: float = FIRST_SIREN_DELAY
var _next_ambulance: bool = false
var _rewinding: bool = false
## True once the player has reached the gym (the run is over): heartbeat and sirens end.
var _finished: bool = false
var _stairs: bool = false
var _had_backpack: bool = false
var _had_held: bool = false
var _had_count: int = 0


func _ready() -> void:
	for id: StringName in [&"heartbeat", &"quake", &"stairs"]:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = GameSounds.stream(id)
		p.volume_db = SILENT_DB
		add_child(p)
		_loops[id] = p
		_wanted[id] = false
	_siren = AudioStreamPlayer.new()
	add_child(_siren)
	GameState.evacuation_completed.connect(_on_run_finished)
	GameState.phase_changed.connect(_on_phase_changed)
	_connect_props.call_deferred()


## The scene's props load after ScreenFlow, so they are found one frame later.
func _connect_props() -> void:
	var entrance: Node3D = get_tree().get_first_node_in_group(EntranceExitTrigger.GROUP) as Node3D
	if entrance != null:
		_entrance_z = entrance.global_position.z
	var elevator: ElevatorController = get_tree().get_first_node_in_group(ElevatorController.GROUP) \
			as ElevatorController
	if elevator != null and not elevator.floor_changed.is_connected(_on_elevator_arrived):
		elevator.floor_changed.connect(_on_elevator_arrived)
	var stairs: EmergencyStairs = get_tree().get_first_node_in_group(EmergencyStairs.GROUP) \
			as EmergencyStairs
	if stairs != null:
		if not stairs.descent_started.is_connected(_on_descent_started):
			stairs.descent_started.connect(_on_descent_started)
		if not stairs.descent_finished.is_connected(_on_descent_finished):
			stairs.descent_finished.connect(_on_descent_finished)
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") \
			as PackingInventory
	if inventory != null and not inventory.changed.is_connected(_on_bag_changed.bind(inventory)):
		_remember_bag(inventory)
		inventory.changed.connect(_on_bag_changed.bind(inventory))


func _process(delta: float) -> void:
	var phase: int = GameState.current_phase
	var outside: bool = is_instance_valid(player) \
			and SoundRules.is_outside(player.global_position, _entrance_z)
	var title: bool = title_open.is_valid() and bool(title_open.call())
	_wanted[&"heartbeat"] = SoundRules.heartbeat_on(phase, _finished) and not title
	_wanted[&"quake"] = SoundRules.quake_on(phase)
	_update_siren(delta, SoundRules.sirens_on(phase, _finished) and not title and not _rewinding, outside)
	_wanted[&"stairs"] = _stairs
	for id: StringName in _loops:
		_fade(_loops[id] as AudioStreamPlayer, id, delta)


func _fade(p: AudioStreamPlayer, id: StringName, delta: float) -> void:
	var on: bool = _wanted[id]
	var target: float = float(GameSounds.VOLUME_DB[id]) if on else SILENT_DB
	if on and not p.playing:
		p.volume_db = SILENT_DB
		p.play()
	if not p.playing:
		return
	var speed: float = absf(float(GameSounds.VOLUME_DB[id]) - SILENT_DB) / FADE_SECONDS
	p.volume_db = move_toward(p.volume_db, target, speed * delta)
	if not on and p.volume_db <= SILENT_DB + 0.1:
		p.stop()


func _update_siren(delta: float, active: bool, outside: bool) -> void:
	if not active:
		if _siren.playing:
			_siren.stop()
		_siren_gap = FIRST_SIREN_DELAY
		return

	var id: StringName = &"ambulance_siren" if _next_ambulance else &"siren"
	if _siren.playing:
		var playing_id: StringName = &"siren" if _next_ambulance else &"ambulance_siren"
		var volume: float = float(GameSounds.VOLUME_DB[playing_id]) - (0.0 if outside else INDOOR_SIREN_DAMPING_DB)
		_siren.volume_db = move_toward(_siren.volume_db, volume, 12.0 * delta)
		return

	_siren_gap -= delta
	if _siren_gap > 0.0:
		return
	_siren.stream = GameSounds.stream(id)
	_siren.volume_db = float(GameSounds.VOLUME_DB[id]) - (0.0 if outside else INDOOR_SIREN_DAMPING_DB)
	_siren.pitch_scale = randf_range(0.94, 1.06)
	_siren.play()
	_next_ambulance = not _next_ambulance
	_siren_gap = randf_range(SIREN_PAUSE_MIN, SIREN_PAUSE_MAX)


## Let a passing vehicle be heard promptly when the burning home comes into view.
func cue_fire_siren() -> void:
	_siren_gap = minf(_siren_gap, FIRST_SIREN_DELAY)


func play_rewind() -> void:
	_rewinding = true
	_siren.stop()
	GameSounds.play_once(self, &"rewind")


## Place the first pass near the start of the post-slip briefing, even when the player is indoors.
func finish_rewind() -> void:
	_rewinding = false
	_siren_gap = FIRST_SIREN_DELAY


func _on_run_finished() -> void:
	_finished = true


func _on_phase_changed(new_phase: GameState.Phase) -> void:
	if new_phase == GameState.Phase.PREP:
		_finished = false
		_rewinding = false
		_next_ambulance = false


func _on_elevator_arrived(_floor_num: int) -> void:
	GameSounds.play_once(self, &"bell")


func _on_descent_started() -> void:
	_stairs = true


func _on_descent_finished() -> void:
	_stairs = false


func _remember_bag(inventory: PackingInventory) -> void:
	_had_backpack = inventory.has_backpack
	_had_held = not inventory.held_id.is_empty()
	_had_count = inventory.collected_ids.size()


func _on_bag_changed(inventory: PackingInventory) -> void:
	var has_held: bool = not inventory.held_id.is_empty()
	var count: int = inventory.collected_ids.size()
	if SoundRules.pickup_happened(_had_backpack, _had_held, _had_count, inventory.has_backpack,
			has_held, count):
		GameSounds.play_once(self, &"pickup")
	_remember_bag(inventory)
