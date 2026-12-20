class_name CoatNotice
extends CanvasLayer
## "You put on the coat." shown for a moment at the bottom of the screen after
## CoatPickup. The coat itself is seen on the player's body in the mirror
## (PlayerAvatar); there are no first-person sleeves.

## GameText key of the line shown (set before the node enters the tree).
var text_key: String = "notice.coat.worn"

const NOTICE_SECONDS: float = 2.5
const FADE_SECONDS: float = 0.6

@onready var notice_label: Label = %NoticeLabel

var _tween: Tween


func _ready() -> void:
	notice_label.text = GameText.get_text(text_key)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(NOTICE_SECONDS)
	_tween.tween_property(notice_label, "modulate:a", 0.0, FADE_SECONDS)
	_tween.tween_callback(queue_free)
