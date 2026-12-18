class_name BagContentsOverlay
extends PlaceholderOverlay
## The Bag overlay ([B]): an inventory grid showing what the player has put in the bag.
##
## One slot per item with its icon; hover a slot for the item's name. Stand-in until the real
## bag screen exists: it reads the shelf items recorded by `ShelfItemProp` and does not touch
## GameState.

@export var empty_text: String = "The bag is empty."
@export var columns: int = 9
@export var min_rows: int = 3
@export var slot_size: float = 52.0

var _grid: GridContainer = null


func _ready() -> void:
	super._ready()
	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.add_theme_constant_override("h_separation", 2)
	_grid.add_theme_constant_override("v_separation", 2)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: Node = body_label.get_parent()
	box.add_child(_grid)
	box.move_child(_grid, body_label.get_index())


func _on_opening() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	var items: Array[ShelfItemProp] = ShelfItemProp.bag_contents
	var slots: int = maxi(columns * min_rows, ceili(float(items.size()) / columns) * columns)
	for i: int in slots:
		_grid.add_child(_make_slot(items[i] if i < items.size() else null))
	body_label.text = empty_text
	body_label.visible = items.is_empty()


func _make_slot(item: ShelfItemProp) -> Control:
	var slot := Panel.new()
	slot.custom_minimum_size = Vector2(slot_size, slot_size)
	slot.add_theme_stylebox_override("panel", _slot_style())
	if item == null:
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return slot
	slot.tooltip_text = item.item_name
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	return slot


# Light-grey bevelled square: lighter top-left edge, darker bottom-right edge.
func _slot_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.36, 0.36, 0.38)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.14, 0.14, 0.16)
	return style
