class_name PainFlash
extends CanvasLayer
## A short red flash over the screen when the player is hurt (stepping on glass). Layer 1, like the
## other notices; it frees itself when it has faded out.

const FLASH_COLOR: Color = Color(0.85, 0.02, 0.02, 0.55)
const HOLD_SECONDS: float = 0.15
const FADE_SECONDS: float = 0.7

@onready var _rect: ColorRect = %FlashRect


func _ready() -> void:
	_rect.color = FLASH_COLOR
	var tween: Tween = create_tween()
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(_rect, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)
