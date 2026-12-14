extends Node

@export var player: CharacterBody3D
@export var quake_duration: float = 4.0
@export var shake_intensity: float = 0.08

var _elapsed: float = 0.0
var _is_shaking: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F5 or event.physical_keycode == KEY_F5):
		trigger_quake()


func trigger_quake() -> void:
	if _is_shaking or GameState.current_phase != GameState.Phase.PREP:
		return
	_is_shaking = true
	_elapsed = 0.0
	GameState.set_phase(GameState.Phase.QUAKE)


func _process(delta: float) -> void:
	if not _is_shaking:
		return

	_elapsed += delta
	if is_instance_valid(player):
		if player.has_method("apply_camera_shake"):
			player.apply_camera_shake(shake_intensity)
		if "in_cover_zone" in player and "is_crouching" in player:
			if player.in_cover_zone and player.is_crouching:
				GameState.set_took_cover_in_quake(true)

	if _elapsed >= quake_duration:
		_is_shaking = false
		GameState.set_phase(GameState.Phase.MITIGATION)
