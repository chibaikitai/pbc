class_name BookshelfProp
extends Interactable
## Bookshelf whose plush, photo frame and a few books can be taken out and put back.
##
## At runtime every mesh named in `pickable_items` (node name -> display name) is wrapped in a
## `ShelfItemProp`; the rest of the shelf stays decoration. The shelf itself is only
## targetable while an item is held, to put it back. An incoming phase change returns the
## held item so it never gets stuck in the player's hand.

@export var pickable_items: Dictionary[String, String] = {
	"PlushDino": "Dinosaur Plush",
	"PhotoFrame": "Photo Frame",
	"Book_03": "Book",
	"Book_12": "Book",
	"Book_13": "Book",
	"Book_14": "Book",
	"Book_15": "Book",
	"Book_16": "Book",
	"Book_21": "Book",
	"Book_28": "Book",
	"Book_29": "Book",
}
@export var take_prompt: String = "[E] Take Out %s"
@export var put_back_prompt: String = "[E] Put Back %s"
@export var model_path: NodePath = ^"Model"


func _ready() -> void:
	var model: Node = get_node_or_null(model_path)
	if model == null:
		return
	for node_name: String in pickable_items:
		var mesh := model.find_child(node_name, true, false) as MeshInstance3D
		if mesh == null:
			push_warning("BookshelfProp: no mesh named %s" % node_name)
			continue
		var item := ShelfItemProp.new()
		item.setup(mesh, pickable_items[node_name], take_prompt, put_back_prompt)
	GameState.phase_changed.connect(_on_phase_changed)


func get_prompt() -> String:
	if ShelfItemProp.held != null and GameState.current_phase == GameState.Phase.PREP:
		return put_back_prompt % ShelfItemProp.held.item_name
	return ""


func interact(interactor: Node) -> void:
	if ShelfItemProp.held != null:
		ShelfItemProp.held.return_to_shelf()
	super.interact(interactor)


func _on_phase_changed(_new_phase: GameState.Phase) -> void:
	if ShelfItemProp.held != null:
		ShelfItemProp.held.return_to_shelf()
