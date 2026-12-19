class_name PackingInventory
extends Node
## Run-local collection state. Bag contents stay in the packing UI's BagGrid.

signal changed
## An item went into the bag (taken in the room, or put in from the hand).
signal item_added(id: String)

## Only one of the shelf books fits in the bag, whichever it is.
const BOOK_PREFIX: String = "book_"
const POPUP_SECONDS: float = 1.1

var has_backpack: bool = false
var held_id: String = ""
var collected_ids: Array[String] = []
var player: CharacterBody3D
var _held_sprite: Sprite3D
var _hint: Label
var _popup: Control
var _popup_icon: TextureRect
var _popup_label: Label
var _popup_tween: Tween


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
	_build_popup(layer)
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
	if blocks_item(id) or not ItemCatalog.has_item(id):
		return false
	collected_ids.append(id)
	changed.emit()
	item_added.emit(id)
	_show_popup(id)
	return true


## True when the bag cannot take this item: it already holds one of its kind (the catalog
## holds one of each), or it is a book and the bag already holds any book.
func blocks_item(id: String) -> bool:
	if collected_ids.has(id):
		return true
	if id.begins_with(BOOK_PREFIX):
		for other: String in collected_ids:
			if other.begins_with(BOOK_PREFIX):
				return true
	return false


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
	var stored: String = held_id
	collected_ids.append(stored)
	held_id = ""
	if is_instance_valid(_held_sprite):
		_held_sprite.visible = false
	changed.emit()
	item_added.emit(stored)
	_show_popup(stored)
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


## A big picture of the item's 2D bag icon pops up in the middle of the screen, so it is clear
## that the 3D object has become a 2D item in the bag.
func _build_popup(layer: CanvasLayer) -> void:
	_popup = Control.new()
	_popup.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.visible = false
	layer.add_child(_popup)
	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.15, 0.92)
	style.set_corner_radius_all(24)
	style.set_border_width_all(4)
	style.border_color = Color(0.95, 0.75, 0.30)
	style.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(-170.0, -250.0)
	card.size = Vector2(340.0, 380.0)
	_popup.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(column)
	_popup_icon = TextureRect.new()
	_popup_icon.custom_minimum_size = Vector2(290.0, 250.0)
	_popup_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_popup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_popup_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_popup_icon)
	_popup_label = Label.new()
	_popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_label.add_theme_font_size_override("font_size", 22)
	_popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_popup_label)


func _show_popup(id: String) -> void:
	if not is_instance_valid(_popup):
		return
	var item: ItemDefinition = ItemCatalog.get_item(id)
	if item == null:
		return
	_popup_icon.texture = load("res://assets/images/bag_items/%s.png" % id) as Texture2D
	_popup_label.text = GameText.format("notice.bag.added", [item.display_name])
	if _popup_tween != null and _popup_tween.is_valid():
		_popup_tween.kill()
	_popup.visible = true
	_popup.modulate.a = 1.0
	_popup.pivot_offset = Vector2.ZERO
	_popup.scale = Vector2(0.6, 0.6)
	_popup_tween = create_tween()
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popup_tween.tween_interval(POPUP_SECONDS)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.3)
	_popup_tween.tween_callback(_popup.hide)
