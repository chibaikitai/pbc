class_name LightSwitch
extends Interactable
## Wall light switch controlling an apartment light and its emissive fixture mesh; disabled
## when the main breaker is shut off.

@export var light_name: String = "Light"
@export var target_light: Node3D
@export var target_tube: MeshInstance3D
@export var is_on: bool = false


func _ready() -> void:
	GameState.state_changed.connect(_sync_light)
	_sync_light()


func get_prompt() -> String:
	if GameState.breaker_shut_off:
		return GameText.get_text("prompt.switch.no_power")
	return GameText.format("prompt.switch.turn_off" if is_on else "prompt.switch.turn_on", [light_name])


func interact(interactor: Node) -> void:
	is_on = not is_on
	_sync_light()
	super.interact(interactor)


func _sync_light() -> void:
	var lit : bool = is_on and not GameState.breaker_shut_off
	if is_instance_valid(target_light):
		target_light.visible = lit
	if is_instance_valid(target_tube):
		var mat := target_tube.get_surface_override_material(0) as StandardMaterial3D
		if mat == null:
			mat = target_tube.get_active_material(0) as StandardMaterial3D
		if mat:
			ShaderKeyUnify.set_glow(mat, lit)
			mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0) if lit else Color(0.68, 0.70, 0.72, 1.0)
