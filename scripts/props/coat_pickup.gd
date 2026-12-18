class_name CoatPickup
extends Interactable
## The charcoal coat on the clothes rack. The player takes it and puts it on:
## it leaves the rack, the first-person sleeves appear under the camera and
## GameState records it (review text only, no points).

const SLEEVES_SCENE: PackedScene = preload("res://scenes/player/coat_sleeves.tscn")
const SLEEVES_NODE_NAME: String = "CoatSleeves"


func _ready() -> void:
	var worn: bool = GameState.wore_coat
	if worn:
		_remove_from_rack()


func get_prompt() -> String:
	return GameText.get_text("prompt.coat.wear")


func interact(interactor: Node) -> void:
	var worn: bool = GameState.wore_coat
	if worn:
		return
	GameState.put_on_coat()
	_remove_from_rack()
	_attach_sleeves()
	super.interact(interactor)


func _remove_from_rack() -> void:
	visible = false
	collision_layer = 0
	collision_mask = 0


func _attach_sleeves() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.has_node(SLEEVES_NODE_NAME):
		return
	var sleeves: Node3D = SLEEVES_SCENE.instantiate() as Node3D
	sleeves.name = SLEEVES_NODE_NAME
	camera.add_child(sleeves)
