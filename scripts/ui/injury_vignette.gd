class_name InjuryVignette
extends CanvasLayer
## Red, bloody screen border shown while the player's head is hurt.
## Pure presentation: the level controller calls set_injured(); no GameState reads.

const FLASH_INTENSITY: float = 1.0
const SETTLED_INTENSITY: float = 0.38
const FLASH_TIME: float = 0.4
const SETTLE_TIME: float = 0.6
const PULSE_PERIOD: float = 2.5

var _injured: bool = false
var _tween: Tween
var _pulse_time: float = 0.0

var _rect: ColorRect
var _material: ShaderMaterial


func _ready() -> void:
	_bind()
	_rect.visible = false
	set_process(false)


## Looks up the border nodes; also called before _ready when a caller is early.
func _bind() -> void:
	if _rect != null:
		return
	_rect = get_node("Border") as ColorRect
	_material = _rect.material as ShaderMaterial


func is_injured() -> bool:
	return _injured


func set_injured(on: bool, animate: bool = true) -> void:
	if on == _injured:
		return
	_bind()
	_injured = on
	if _tween != null:
		_tween.kill()
		_tween = null
	if not on:
		_rect.visible = false
		set_process(false)
		_set_intensity(0.0)
		return
	_pulse_time = 0.0
	_rect.visible = true
	set_process(true)
	if not animate:
		_set_intensity(SETTLED_INTENSITY)
		return
	_set_intensity(0.0)
	_tween = create_tween()
	_tween.tween_method(_set_intensity, 0.0, FLASH_INTENSITY, FLASH_TIME * 0.4)
	_tween.tween_interval(FLASH_TIME * 0.6)
	_tween.tween_method(_set_intensity, FLASH_INTENSITY, SETTLED_INTENSITY, SETTLE_TIME).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	_pulse_time += delta
	_material.set_shader_parameter("pulse", 0.5 + 0.5 * sin(_pulse_time * TAU / PULSE_PERIOD))


func _set_intensity(value: float) -> void:
	_material.set_shader_parameter("intensity", value)
