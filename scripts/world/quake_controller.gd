extends Node
## Runs the earthquake. It starts when the player has been asleep in the bed for a few seconds
## (BedProp.sleep_finished; F5 is a debug shortcut). The shaking goes on until the player
## protects themselves, then the room calms down and the result screen follows. If the player
## never protects themselves, the shaking ends by itself after `quake_duration`.

@export var player: CharacterBody3D
## Longest the shaking lasts when the player takes no cover (seconds).
@export var quake_duration: float = 15.0
@export var shake_intensity: float = 0.08
## Only crouching inside a CoverZone (under the study desk) counts as taking cover. Off: crouching
## anywhere counts (kept for test rooms without a desk).
@export var require_cover_zone: bool = false
## Quiet time after the player takes cover, before the result screen (seconds).
@export var calm_delay: float = 1.5

var _elapsed: float = 0.0
var _is_shaking: bool = false


func _ready() -> void:
	# Deferred: the beds join the "bed" group in their own _ready, which may run after this one.
	_connect_beds.call_deferred()


func _connect_beds() -> void:
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_signal(&"sleep_finished"):
			bed.connect(&"sleep_finished", _on_bed_sleep_finished)


func _on_bed_sleep_finished() -> void:
	trigger_quake()


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F5 or event.physical_keycode == KEY_F5):
		trigger_quake()


func trigger_quake() -> void:
	if _is_shaking or GameState.current_phase != GameState.Phase.PREP:
		return
	_is_shaking = true
	_elapsed = 0.0
	GameState.set_phase(GameState.Phase.QUAKE)
	# Furniture that reacts to the shaking (the study desk's chair rolls away from the desk).
	get_tree().call_group(&"quake_furniture", &"on_quake_started")


func _process(delta: float) -> void:
	if not _is_shaking:
		return

	_elapsed += delta
	if is_instance_valid(player) and player.has_method("apply_camera_shake"):
		player.apply_camera_shake(shake_intensity)

	if _player_is_protected():
		_take_cover()
	elif _elapsed >= quake_duration:
		_end_quake()


## Protective action: crouching under the desk (inside a CoverZone, when `require_cover_zone`).
## Not while in bed.
func _player_is_protected() -> bool:
	if not is_instance_valid(player) or _player_is_in_bed():
		return false
	if not ("is_crouching" in player and player.is_crouching):
		return false
	var in_zone: bool = "in_cover_zone" in player and player.in_cover_zone
	return in_zone or not require_cover_zone


func _player_is_in_bed() -> bool:
	for bed: Node in get_tree().get_nodes_in_group(&"bed"):
		if bed.has_method(&"is_in_bed") and bed.call(&"is_in_bed"):
			return true
	return false


## The shaking stops now; the result screen follows after a short calm.
func _take_cover() -> void:
	_is_shaking = false
	GameState.record_quake_cover(_elapsed)
	get_tree().create_timer(calm_delay).timeout.connect(_end_quake)


func _end_quake() -> void:
	_is_shaking = false
	GameState.set_phase(GameState.Phase.MITIGATION)
