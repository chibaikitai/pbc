class_name PackingInventory
extends Node
## Run-local collection state. Bag contents stay in the packing UI's BagGrid.

signal changed

var has_backpack: bool = false
var held_id: String = ""
var collected_ids: Array[String] = []
var player: CharacterBody3D
var _held_sprite: Sprite3D
var _hint: Label


func _ready() -> void:
	add_to_group(&"packing_inventory")
	if is_instance_valid(player):
		var camera: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
		if camera != null:
			_held_sprite = Sprite3D.new()
			_held_sprite.position = Vector3(0.32, -0.25, -0.75)
			_held_sprite.pixel_size = 0.0009
			_held_sprite.shaded = false
			_held_sprite.visible = false
			camera.add_child(_held_sprite)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -110.0
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_size_override("font_size", 20)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_hint.add_theme_constant_override("outline_size", 6)
	layer.add_child(_hint)
	_update_hint()


func take_backpack() -> bool:
	if has_backpack:
		return false
	has_backpack = true
	changed.emit()
	_update_hint()
	return true


func take_item(id: String) -> bool:
	if not held_id.is_empty() or collected_ids.has(id) or not ItemCatalog.has_item(id):
		return false
	if ShelfItemProp.held != null or ShelfItemProp.busy:
		return false
	held_id = id
	if is_instance_valid(_held_sprite):
		_held_sprite.texture = load("res://assets/images/bag_items/%s.png" % id) as Texture2D
		_held_sprite.visible = true
	changed.emit()
	_update_hint()
	return true


## Adds a catalog item straight to the collection, without holding it or needing the
## backpack. Used by the temporary fallback for items that have no placed spot yet.
func grant_item(id: String) -> bool:
	if collected_ids.has(id) or not ItemCatalog.has_item(id):
		return false
	collected_ids.append(id)
	changed.emit()
	return true


## Takes an item out of the collection again (a shelf item returned to the hand).
func remove_item(id: String) -> bool:
	if not collected_ids.has(id):
		return false
	collected_ids.erase(id)
	changed.emit()
	return true


func store_held_item() -> bool:
	if not has_backpack or held_id.is_empty():
		return false
	collected_ids.append(held_id)
	held_id = ""
	if is_instance_valid(_held_sprite):
		_held_sprite.visible = false
	changed.emit()
	_update_hint()
	return true


func _input(event: InputEvent) -> void:
	if not is_instance_valid(player) or not player.get("can_move"):
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_T or event.physical_keycode == KEY_T):
		if store_held_item():
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if is_instance_valid(_hint) and is_instance_valid(player):
		_hint.visible = not held_id.is_empty() and player.get("can_move")


func _update_hint() -> void:
	if not is_instance_valid(_hint):
		return
	_hint.visible = not held_id.is_empty()
	if not held_id.is_empty():
		var item: ItemDefinition = ItemCatalog.get_item(held_id)
		_hint.text = GameText.format("notice.pickup.held", [item.display_name]) if has_backpack else GameText.format("notice.pickup.need_bag", [item.display_name])
