class_name SoundDirector
extends Node
## Plays the game's sound effects at the right moments (GameSounds builds them, SoundRules decides
## when). ScreenFlow creates one in code. Continuous sounds (city sound outside, heartbeat, quake rumble,
## fire and street siren, stairs footsteps) are looping AudioStreamPlayers that fade in and out; one-shots
## (elevator bell, bag pickup, time rewind) go through GameSounds.play_once().
## Everything is plain 2D audio on the master bus: no 3D audio nodes, no threads.

## Seconds a loop takes to fade in or out.
const FADE_SECONDS: float = 1.0
const SILENT_DB: float = -60.0
## The street side of the entrance when the scene has no EntranceExitTrigger.
const DEFAULT_ENTRANCE_Z: float = -11.3

var player: Node3D
## Returns true while the title screen is open (set by ScreenFlow).
var title_open: Callable = Callable()

var _loops: Dictionary = {}
var _wanted: Dictionary = {}
var _entrance_z: float = DEFAULT_ENTRANCE_Z
var _fire: bool = false
## True once the player has reached the gym (the run is over): heartbeat and sirens end.
var _finished: bool = false
var _stairs: bool = false
var _had_backpack: bool = false
var _had_held: bool = false
var _had_count: int = 0


func _ready() -> void:
	for id: StringName in [&"city", &"heartbeat", &"quake", &"siren", &"stairs"]:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = GameSounds.stream(id)
		p.volume_db = SILENT_DB
		add_child(p)
		_loops[id] = p
		_wanted[id] = false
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
	_wanted[&"city"] = SoundRules.city_on(outside, title)
	_wanted[&"heartbeat"] = SoundRules.heartbeat_on(phase, _finished) and not title
	_wanted[&"quake"] = SoundRules.quake_on(phase)
	_wanted[&"siren"] = (_fire or SoundRules.street_siren_on(phase, outside, _finished)) and not title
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


## The burning home is in view: a fire engine siren from afar, until the clock runs back.
func set_fire(on: bool) -> void:
	_fire = on


## The time rewind screen starts: the siren ends and the rewind sound plays.
func play_rewind() -> void:
	_fire = false
	GameSounds.play_once(self, &"rewind")


func _on_run_finished() -> void:
	_finished = true
	_fire = false


## A new run starts in PREP: the sounds start over.
func _on_phase_changed(new_phase: GameState.Phase) -> void:
	if new_phase == GameState.Phase.PREP:
		_finished = false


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
