class_name MicrowaveControl
extends Interactable
## Microwave start button. With the door closed, [E] runs the oven: the plate turns, the cavity glows,
## it hums, then rings "ding". Opening the door (or pressing [E] again) stops it.
## With the main breaker off it has no power: it does not start, and a running cycle stops (#35).

@export var door: CabinetDoor
@export var plate: Node3D
@export var glow: Node3D
@export var heat_seconds: float = 8.0
@export var start_prompt: String = "[E] Start Microwave"
@export var stop_prompt: String = "[E] Stop Microwave"
@export var door_open_prompt: String = "[Close the door first]"

signal finished

var running: bool = false
var _remaining: float = 0.0
var _hum: AudioStreamPlayer3D = null
var _ding: AudioStreamPlayer3D = null


func _ready() -> void:
	if is_instance_valid(glow):
		glow.visible = false
	_hum = ProcAudio.player_for(ProcAudio.hum_loop(), self, -16.0)
	_ding = ProcAudio.player_for(ProcAudio.ding(), self, -6.0)
	if is_instance_valid(door):
		door.opened.connect(_on_door_opened)
	GameState.state_changed.connect(_on_state_changed)
	set_process(false)


func get_prompt() -> String:
	if _no_power():
		return GameText.get_text("prompt.microwave.no_power")
	if running:
		return "%s (%d s)" % [stop_prompt, ceili(_remaining)]
	if is_instance_valid(door) and door.is_open:
		return door_open_prompt
	return start_prompt


func interact(interactor: Node) -> void:
	if running:
		_stop(false)
	elif not _no_power() and not (is_instance_valid(door) and door.is_open):
		_start()
	super.interact(interactor)


func _start() -> void:
	running = true
	_remaining = heat_seconds
	if is_instance_valid(glow):
		glow.visible = true
	_hum.play()
	set_process(true)


func _stop(completed: bool) -> void:
	running = false
	set_process(false)
	_hum.stop()
	if is_instance_valid(glow):
		glow.visible = false
	if completed:
		_ding.play()
		finished.emit()


func _no_power() -> bool:
	var off: bool = GameState.breaker_shut_off
	return off


## The breaker tripping mid-cycle stops the oven (no "done" sound: it did not finish).
func _on_state_changed() -> void:
	if running and _no_power():
		_stop(false)


func _on_door_opened() -> void:
	if running:
		_stop(false)


func _process(delta: float) -> void:
	if is_instance_valid(plate):
		plate.rotation.y += delta * 1.6
	_remaining -= delta
	if _remaining <= 0.0:
		_stop(true)
