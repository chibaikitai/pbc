class_name KitchenFaucet
extends Interactable
## Sink tap: [E] toggles a falling water stream, splash particles and running-water sound.

@export var stream: Node3D
@export var splash: CPUParticles3D
@export var on_prompt: String = "[E] Turn Off Water"
@export var off_prompt: String = "[E] Turn On Water"

var running: bool = false
var _audio: AudioStreamPlayer3D = null


func _ready() -> void:
	if is_instance_valid(stream):
		stream.visible = false
		_audio = ProcAudio.player_for(ProcAudio.water_loop(), stream, -14.0)
	if is_instance_valid(splash):
		splash.emitting = false


func get_prompt() -> String:
	return on_prompt if running else off_prompt


func interact(interactor: Node) -> void:
	set_running(not running)
	super.interact(interactor)


func set_running(value: bool) -> void:
	running = value
	if is_instance_valid(stream):
		stream.visible = running
	if is_instance_valid(splash):
		splash.emitting = running
	if _audio != null:
		if running:
			_audio.play()
		else:
			_audio.stop()
