class_name StoveBurner
extends Interactable
## One gas burner. The knob body is this node; [E] turns the knob and lights/extinguishes a blue flame ring.
## It only lights while the gas is on (GameState.gas_shut_off == false) and goes out when the gas is shut off.

@export var knob_pivot: Node3D
@export var flame_anchor: Node3D
@export var knob_turn_deg: float = -90.0
@export var ignite_prompt_key: String = "prompt.stove.ignite"
@export var extinguish_prompt_key: String = "prompt.stove.extinguish"
@export var no_gas_prompt_key: String = "prompt.stove.no_gas"

const FLAME_COUNT: int = 14
const RING_RADIUS: float = 0.034

var lit: bool = false
var _flames: Node3D = null
var _flame_nodes: Array[MeshInstance3D] = []
var _time: float = 0.0
var _tween: Tween = null
var _click: AudioStreamPlayer3D = null


func _ready() -> void:
	_build_flames()
	_click = ProcAudio.player_for(ProcAudio.click(), self, -4.0)
	GameState.state_changed.connect(_on_state_changed)
	set_process(false)


func get_prompt() -> String:
	if lit:
		return GameText.get_text(extinguish_prompt_key)
	if GameState.gas_shut_off:
		return GameText.get_text(no_gas_prompt_key)
	return GameText.get_text(ignite_prompt_key)


func interact(interactor: Node) -> void:
	if not lit and GameState.gas_shut_off:
		return
	set_lit(not lit)
	super.interact(interactor)


func set_lit(value: bool) -> void:
	lit = value
	if _flames != null:
		_flames.visible = lit
	set_process(lit)
	if _click != null:
		_click.play()
	if is_instance_valid(knob_pivot):
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(knob_pivot, "rotation:z", deg_to_rad(knob_turn_deg) if lit else 0.0, 0.15)


func _on_state_changed() -> void:
	if lit and GameState.gas_shut_off:
		set_lit(false)


func _process(delta: float) -> void:
	_time += delta
	for i in _flame_nodes.size():
		var flick: float = 0.8 + 0.25 * sin(_time * 17.0 + float(i) * 1.7) + 0.12 * sin(_time * 31.0 + float(i) * 0.9)
		_flame_nodes[i].scale = Vector3(1.0, flick, 1.0)
		_flame_nodes[i].position.y = 0.0125 * flick


func _build_flames() -> void:
	if not is_instance_valid(flame_anchor):
		return
	_flames = Node3D.new()
	_flames.name = "Flames"
	_flames.visible = false
	flame_anchor.add_child(_flames)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.35, 0.55, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.55, 1.0)
	mat.emission_energy_multiplier = 1.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.0055
	mesh.height = 0.025
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.material = mat
	for i in FLAME_COUNT:
		var a: float = TAU * float(i) / float(FLAME_COUNT)
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(cos(a) * RING_RADIUS, 0.0125, sin(a) * RING_RADIUS)
		_flames.add_child(m)
		_flame_nodes.append(m)
