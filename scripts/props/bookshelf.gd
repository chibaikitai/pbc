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
}
## Shelf mesh name -> ItemCatalog ID (every pickable object is its own catalog item).
@export var catalog_ids: Dictionary[String, String] = {
	"PlushDino": "dinosaur_plush",
	"PhotoFrame": "photo_frame",
	"Book_03": "book_03",
	"Book_12": "book_12",
	"Book_13": "book_13",
	"Book_14": "book_14",
	"Book_15": "book_15",
	"Book_16": "book_16",
	"Book_21": "book_21",
	"Book_28": "book_28",
	"Book_29": "book_29",  # no longer on the shelf (see hidden_meshes), the catalog entry stays
}
## Shelf meshes that are not shown: the graduation album lies where the yellow book was.
@export var hidden_meshes: PackedStringArray = ["Book_29"]
@export var take_prompt_key: String = "prompt.item.take_out"
@export var put_back_prompt_key: String = "prompt.item.put_back"
@export var model_path: NodePath = ^"Model"
@export var holding_hint_key: String = "notice.item.holding"
@export var bagged_toast_key: String = "notice.item.bagged"
@export var already_bagged_toast_key: String = "notice.item.already_bagged"
@export var toast_seconds: float = 2.0

const HINT_LAYER: int = 3  # above the HUD, below the fade (5) and the bag UI (10)

var _hint: Label = null
var _toast_tween: Tween = null


func _ready() -> void:
	add_to_group(&"pickup_hud")  # other pickups (ItemProp) show their hints through this node
	ShelfItemProp.clear_bag()  # a fresh apartment is a fresh run
	_build_hint()
	var model: Node = get_node_or_null(model_path)
	if model == null:
		return
	for hidden_name: String in hidden_meshes:
		var hidden_mesh := model.find_child(hidden_name, true, false) as MeshInstance3D
		if hidden_mesh != null:
			hidden_mesh.visible = false
	for node_name: String in pickable_items:
		var mesh := model.find_child(node_name, true, false) as MeshInstance3D
		if mesh == null:
			push_warning("BookshelfProp: no mesh named %s" % node_name)
			continue
		var item := ShelfItemProp.new()
		item.setup(mesh, pickable_items[node_name], GameText.get_text(take_prompt_key), GameText.get_text(put_back_prompt_key), catalog_ids.get(node_name, ""))
		adopt(item)
	GameState.phase_changed.connect(_on_phase_changed)
	_bind_inventory.call_deferred()


func _bind_inventory() -> void:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null:
		inventory.changed.connect(_on_inventory_changed)


func _on_inventory_changed() -> void:
	if ShelfItemProp.held != null and not ShelfItemProp.busy:
		_on_item_taken()


## Shows the hold / bag hints for `item` (also for items that are not on this shelf).
func adopt(item: ShelfItemProp) -> void:
	item.taken.connect(_on_item_taken)
	item.put_back.connect(_hide_hint)
	item.bagged.connect(_on_item_bagged.bind(item.item_name))
	item.bag_refused.connect(_on_bag_refused.bind(item))


func get_prompt() -> String:
	if ShelfItemProp.held != null and GameState.current_phase == GameState.Phase.PREP \
			and ShelfItemProp.held.can_put_back() and not ShelfItemProp.busy:
		return GameText.format(put_back_prompt_key, [ShelfItemProp.held.item_name])
	return ""


func interact(interactor: Node) -> void:
	if ShelfItemProp.held != null and ShelfItemProp.held.can_put_back():
		ShelfItemProp.held.return_to_shelf()
	super.interact(interactor)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("bag_take_out") or event.is_echo():
		return
	if GameState.current_phase != GameState.Phase.PREP or ShelfItemProp.held != null or ShelfItemProp.busy:
		return
	if ShelfItemProp.bag_contents.is_empty():
		return
	get_viewport().set_input_as_handled()
	ShelfItemProp.bag_contents.back().take_out_of_bag()


func _exit_tree() -> void:
	ShelfItemProp.clear_bag()  # bagged items live outside the tree: free them with the scene


func _on_phase_changed(_new_phase: GameState.Phase) -> void:
	if ShelfItemProp.held != null:
		ShelfItemProp.held.return_to_shelf()


func _build_hint() -> void:
	var layer := CanvasLayer.new()
	layer.layer = HINT_LAYER
	add_child(layer)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -90.0
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.visible = false
	layer.add_child(_hint)


func _on_item_taken() -> void:
	_kill_toast()
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and not inventory.has_backpack:
		_hint.text = GameText.get_text("notice.pickup.shelf_need_bag")
	else:
		_hint.text = _hold_text()
	_hint.modulate.a = 1.0
	_hint.visible = true


func _hold_text() -> String:
	var text: String = GameText.format(holding_hint_key, ["T", InputLabels.for_action(&"interact")])
	var held: ShelfItemProp = ShelfItemProp.held
	if held != null and not held.use_label.is_empty():
		text += GameText.format("notice.item.holding_use", [InputLabels.for_action(&"item_use"), held.use_label])
	return text


## Re-reads the held item's [F] action (it changes: "Turn On Light" -> "Turn Off Light").
func refresh_hold_hint() -> void:
	if ShelfItemProp.held != null and _hint.visible and _toast_tween == null:
		_hint.text = _hold_text()


## Shows a short message on the hint line (e.g. "Phone fully charged"), then goes back to the
## hold hint if an item is still in the hand.
func notify(text: String) -> void:
	_kill_toast()
	_hint.text = text
	_hint.modulate.a = 1.0
	_hint.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(toast_seconds + 1.0)
	_toast_tween.tween_callback(func() -> void:
		_toast_tween = null
		if ShelfItemProp.held != null:
			_hint.text = _hold_text()
		else:
			_hint.hide())


func _hide_hint() -> void:
	_kill_toast()
	_hint.visible = false


func _on_item_bagged(item_name: String) -> void:
	_kill_toast()
	_hint.text = GameText.format(bagged_toast_key, [item_name, InputLabels.for_action(&"bag_take_out")])
	_hint.modulate.a = 1.0
	_hint.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(toast_seconds)
	_toast_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_hint.hide)


func _on_bag_refused(item: ShelfItemProp) -> void:
	_kill_toast()
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	if inventory != null and not inventory.collected_ids.has(item.catalog_id()):
		_hint.text = GameText.get_text("notice.item.one_book_only")  # a different book is already in the bag
	else:
		_hint.text = GameText.format(already_bagged_toast_key, [item.item_name.to_lower()])
	_hint.modulate.a = 1.0
	_hint.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(toast_seconds)
	_toast_tween.tween_callback(_on_item_taken)  # back to the holding hint


func _kill_toast() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = null
