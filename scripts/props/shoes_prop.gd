class_name ShoesProp
extends Interactable
## The player's shoes at the genkan. They are not there while the player wears them; walking
## into the flat takes them off (GameState.shoes_off), and they stay on the floor. After the
## quake [E] on them puts them on again, so broken glass no longer hurts.

const NOTICE_SCENE: PackedScene = preload("res://scenes/ui/coat_notice.tscn")
const NOTICE_NODE_NAME: String = "ShoesNotice"

@onready var _shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	GameState.state_changed.connect(_refresh)
	_refresh()


## Visible while the shoes are off; only the quake and what follows lets the player take them.
func _refresh() -> void:
	visible = GameState.shoes_off
	if _shape != null:
		_shape.disabled = not _can_wear()


func _can_wear() -> bool:
	var phase: GameState.Phase = GameState.current_phase
	return GameState.shoes_off and (phase == GameState.Phase.MITIGATION or phase == GameState.Phase.EVACUATION)


func get_prompt() -> String:
	return GameText.get_text("prompt.shoes.wear") if _can_wear() else ""


func interact(interactor: Node) -> void:
	if not _can_wear():
		return
	GameState.put_on_shoes()
	show_notice(interactor, "notice.shoes.on")
	super.interact(interactor)


## A short line at the bottom of the screen (the coat notice scene with another text).
static func show_notice(host_hint: Node, key: String) -> void:
	var host: Node = host_hint if host_hint != null else (Engine.get_main_loop() as SceneTree).current_scene
	if host == null:
		return
	var old: Node = host.get_node_or_null(NOTICE_NODE_NAME)
	if old != null:
		old.queue_free()
	var notice: CoatNotice = NOTICE_SCENE.instantiate() as CoatNotice
	notice.name = NOTICE_NODE_NAME
	notice.text_key = key
	host.add_child(notice)
