class_name CoatPickup
extends Interactable
## The charcoal coat on the clothes rack. The player takes it and puts it on:
## it leaves the rack, a short notice appears and GameState records it (review text
## only, no points). The coat is then seen on the player's body in the washroom mirror
## (PlayerAvatar listens to GameState.state_changed); there are no first-person sleeves.

const NOTICE_SCENE: PackedScene = preload("res://scenes/ui/coat_notice.tscn")
const NOTICE_NODE_NAME: String = "CoatNotice"


func _ready() -> void:
	add_to_group(MissionGlow.GROUP)
	var worn: bool = GameState.wore_coat
	if worn:
		_remove_from_rack()


## Mission 2 glow (MissionGlow): only while the coat is still on the rack.
func set_mission_glow(on: bool) -> void:
	var worn: bool = GameState.wore_coat
	MissionGlow.apply(self, on and not worn)


func get_prompt() -> String:
	return GameText.get_text("prompt.coat.wear")


func interact(interactor: Node) -> void:
	var worn: bool = GameState.wore_coat
	if worn:
		return
	GameState.put_on_coat()
	_remove_from_rack()
	MissionGlow.apply(self, false)
	_show_notice(interactor)
	super.interact(interactor)


func _remove_from_rack() -> void:
	visible = false
	collision_layer = 0
	collision_mask = 0


func _show_notice(interactor: Node) -> void:
	var host: Node = interactor if interactor != null else get_tree().current_scene
	if host == null or host.has_node(NOTICE_NODE_NAME):
		return
	var notice: Node = NOTICE_SCENE.instantiate()
	notice.name = NOTICE_NODE_NAME
	host.add_child(notice)
