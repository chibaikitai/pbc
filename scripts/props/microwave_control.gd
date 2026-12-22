class_name MicrowaveControl
extends Interactable
## Microwave start button. With the door closed, [E] runs the oven: the plate turns, the cavity glows,
## it hums, then beeps "pi-pi-pi". Opening the door (or pressing [E] again) stops it.

@export var door: CabinetDoor
@export var plate: Node3D
@export var glow: Node3D
## The green front display; it goes dark while the breaker is off (#89).
@export var display: MeshInstance3D
@export var heat_seconds: float = 8.0
@export var start_prompt_key: String = "prompt.microwave.start"
@export var stop_prompt_key: String = "prompt.microwave.stop"
@export var door_open_prompt_key: String = "prompt.microwave.door_open"

signal finished

var running: bool = false
var _remaining: float = 0.0
var _hum: AudioStreamPlayer3D = null
var _ding: AudioStreamPlayer3D = null
## Own copy of the display material, so the shared kitchen.glb material is not changed.
var _display_material: StandardMaterial3D = null
var _display_albedo: Color = Color.WHITE


func _ready() -> void:
	if is_instance_valid(glow):
		glow.visible = false
	_hum = ProcAudio.player_for(ProcAudio.hum_loop(), self, -18.0)
	_ding = ProcAudio.player_for(ProcAudio.ding(), self, -12.0)
	if is_instance_valid(door):
		door.opened.connect(_on_door_opened)
	GameState.state_changed.connect(_on_state_changed)
	_setup_display()
	set_process(false)


func get_prompt() -> String:
	if _no_power():
		return GameText.get_text("prompt.microwave.no_power")
	if running:
		return GameText.format("prompt.microwave.stop_remaining", [GameText.get_text(stop_prompt_key), ceili(_remaining)])
	if is_instance_valid(door) and door.is_open:
		return GameText.get_text(door_open_prompt_key)
	return GameText.get_text(start_prompt_key)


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
	_sync_display()


func _setup_display() -> void:
	if not is_instance_valid(display):
		return
	var shared: StandardMaterial3D = display.get_active_material(0) as StandardMaterial3D
	if shared == null:
		return
	_display_material = shared.duplicate() as StandardMaterial3D
	_display_albedo = _display_material.albedo_color
	display.set_surface_override_material(0, _display_material)
	_sync_display()


func _sync_display() -> void:
	if _display_material == null:
		return
	var powered: bool = not _no_power()
	ShaderKeyUnify.set_glow(_display_material, powered)
	_display_material.albedo_color = _display_albedo if powered else _display_albedo.darkened(0.75)


func _on_door_opened() -> void:
	if running:
		_stop(false)


func _process(delta: float) -> void:
	if is_instance_valid(plate):
		plate.rotation.y += delta * 1.6
	_remaining -= delta
	if _remaining <= 0.0:
		_stop(true)
