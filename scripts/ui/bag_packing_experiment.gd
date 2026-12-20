class_name BagPackingExperiment
extends OverlayScreen
## 5x8 backpack packing overlay (Screen 06, #7). Unlocked during PREP; opens read-only
## after the earthquake so the player can review what they packed without changing it.

signal packing_finished

## Collected items are listed three to a row, as big cards.
const ITEM_LIST_COLUMNS: int = 3
const ITEM_TILE_SIZE: float = 150.0

## "Are you sure?" box shown when the player ends packing (button or [E]); Yes finishes, No goes back.
var confirm_box: Control

## The preparation is over once the earthquake has started: the bag can still be opened to look
## at, but not changed (Mission 2). Only PREP lets the player pack.
static func is_locked_in_phase(phase: int) -> bool:
	return phase != GameState.Phase.PREP


class BagOpening extends Control:
	var rise: float = 0.0:
		set(value):
			rise = value
			queue_redraw()
	var zipper: float = 0.0:
		set(value):
			zipper = value
			queue_redraw()

	func _draw() -> void:
		var unit: float = minf(size.x / 1152.0, size.y / 648.0)
		var center: Vector2 = size * 0.5 + Vector2(0.0, (1.0 - rise) * 180.0 * unit)
		draw_set_transform(center, (1.0 - rise) * -0.08, Vector2.ONE * unit * lerpf(0.72, 1.0, rise))
		# The handle and straps sit behind the red fabric body.
		draw_arc(Vector2(0, -151), 48.0, PI, TAU, 24, Color("e8ab65"), 12.0, true)
		draw_line(Vector2(-105, -70), Vector2(-132, 95), Color("5f2526"), 20.0, true)
		draw_line(Vector2(105, -70), Vector2(132, 95), Color("5f2526"), 20.0, true)
		var body: StyleBoxFlat = StyleBoxFlat.new()
		body.bg_color = Color("aa3032")
		body.border_color = Color("edb26e")
		body.set_border_width_all(5)
		body.set_corner_radius_all(38)
		draw_style_box(body, Rect2(-125, -145, 250, 300))
		var pocket: StyleBoxFlat = StyleBoxFlat.new()
		pocket.bg_color = Color("812628")
		pocket.border_color = Color("d98452")
		pocket.set_border_width_all(3)
		pocket.set_corner_radius_all(20)
		draw_style_box(pocket, Rect2(-88, 16, 176, 100))
		draw_line(Vector2(-72, 37), Vector2(72, 37), Color("f1c082"), 3.0, true)
		# The dark opening grows as the zipper pull travels across the bag.
		draw_line(Vector2(-83, -91), Vector2(83, -91), Color("f4c184"), 6.0, true)
		if zipper > 0.0:
			draw_line(Vector2(-83, -91), Vector2(lerpf(-83.0, 83.0, zipper), -91), Color("321d22"), 10.0, true)
		var pull_x: float = lerpf(-83.0, 83.0, zipper)
		draw_line(Vector2(pull_x, -91), Vector2(pull_x, -75), Color("f5d6a3"), 5.0, true)
		draw_circle(Vector2(pull_x, -72), 5.0, Color("f5d6a3"))
		draw_set_transform(Vector2.ZERO)


class InventoryTile extends TextureButton:
	var item_id: String = ""
	## Read-only bag (after the preparation): no dragging.
	var locked: bool = false
	## The item picture, drawn inside the card with a margin.
	var icon_texture: Texture2D:
		set(value):
			icon_texture = value
			if _picture == null:
				_picture = TextureRect.new()
				_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				for side: String in ["left", "top", "right", "bottom"]:
					_picture.set("offset_" + side, 12.0 if side in ["left", "top"] else -12.0)
				add_child(_picture)
			_picture.texture = value
	var _picture: TextureRect = null

	func _draw() -> void:
		var card: StyleBoxFlat = StyleBoxFlat.new()
		card.bg_color = Color(0.17, 0.19, 0.22)
		card.set_corner_radius_all(14)
		if is_hovered() and not disabled:
			card.set_border_width_all(3)
			card.border_color = Color(0.95, 0.75, 0.30)
		draw_style_box(card, Rect2(Vector2.ZERO, size))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
			queue_redraw()

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if locked:
			return null
		var preview: TextureRect = TextureRect.new()
		preview.texture = icon_texture
		preview.custom_minimum_size = Vector2(96, 96)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		set_drag_preview(preview)
		return item_id


class BackpackGrid extends Control:
	signal cell_clicked(cell: Vector2i)
	signal item_dropped(item_id: String, cell: Vector2i)
	## The item under the cursor changed ("" when the cursor is over nothing).
	signal hovered_item_changed(item_id: String)
	var bag: BagGrid
	var icons: Dictionary = {}
	var rotated: bool = false
	var drag_started: bool = false
	## Read-only bag (after the preparation): no clicking, dragging or dropping.
	var locked: bool = false
	var hover_cell: Vector2i = Vector2i(-1, -1)
	var hover_size: Vector2i = Vector2i.ZERO
	var hover_valid: bool = false
	var _hovered_item: String = ""

	func _cell_size() -> float:
		return minf(size.x / float(BagGrid.COLUMNS), size.y / float(BagGrid.ROWS))

	func _cell_at(pos: Vector2) -> Vector2i:
		var unit: float = _cell_size()
		if unit <= 0.0:
			return Vector2i(-1, -1)
		return Vector2i(int(floor(pos.x / unit)), int(floor(pos.y / unit)))

	func _get_drag_data(pos: Vector2) -> Variant:
		if locked:
			return null
		var cell: Vector2i = _cell_at(pos)
		var id: String = bag.item_at(cell)
		if id.is_empty():
			return null
		var placement: BagGrid.Placement = bag.get_placement(id)
		var preview: TextureRect = TextureRect.new()
		preview.texture = icons.get(id) as Texture2D
		preview.custom_minimum_size = Vector2(72, 72)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		set_drag_preview(preview)
		drag_started = true
		return {"item_id": id, "offset": cell - placement.cell}

	func _drag_id(data: Variant) -> String:
		if data is String:
			return data
		if data is Dictionary:
			return str(data.get("item_id", ""))
		return ""

	func _target_cell(pos: Vector2, data: Variant) -> Vector2i:
		var offset: Vector2i = data.get("offset", Vector2i.ZERO) if data is Dictionary else Vector2i.ZERO
		return _cell_at(pos) - offset

	func _can_drop_data(pos: Vector2, data: Variant) -> bool:
		if locked:
			_clear_hover()
			return false
		var id: String = _drag_id(data)
		if not ItemCatalog.has_item(id):
			_clear_hover()
			return false
		var item: ItemDefinition = ItemCatalog.get_item(id)
		var existing: BagGrid.Placement = bag.get_placement(id)
		var is_rotated: bool = existing.rotated if existing != null else rotated
		var target: Rect2i = Rect2i(_target_cell(pos, data), BagGrid.footprint(item, is_rotated))
		hover_cell = target.position
		hover_size = target.size
		hover_valid = Rect2i(0, 0, BagGrid.COLUMNS, BagGrid.ROWS).encloses(target)
		for other: BagGrid.Placement in bag.placements():
			if other.item_id != id and Rect2i(other.cell, other.size).intersects(target):
				hover_valid = false
		queue_redraw()
		return hover_valid

	func _drop_data(pos: Vector2, data: Variant) -> void:
		drag_started = true
		item_dropped.emit(_drag_id(data), _target_cell(pos, data))
		_clear_hover()
		call_deferred("_reset_drag")

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_hover()
			call_deferred("_reset_drag")

	func _reset_drag() -> void:
		drag_started = false

	func _set_hovered_item(id: String) -> void:
		if id != _hovered_item:
			_hovered_item = id
			hovered_item_changed.emit(id)

	func _clear_hover() -> void:
		_set_hovered_item("")
		hover_cell = Vector2i(-1, -1)
		hover_size = Vector2i.ZERO
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			_set_hovered_item(bag.item_at(_cell_at(event.position)))
		if locked:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not drag_started:
			cell_clicked.emit(_cell_at(event.position))

	func _draw() -> void:
		if bag == null:
			return
		var unit: float = _cell_size()
		for y: int in range(BagGrid.ROWS):
			for x: int in range(BagGrid.COLUMNS):
				var rect: Rect2 = Rect2(Vector2(x, y) * unit, Vector2.ONE * unit).grow(-2.0)
				draw_rect(rect, Color(0.14, 0.32, 0.21) if bag.used_cells() == BagGrid.CAPACITY else Color(0.14, 0.10, 0.11))
				draw_rect(rect, Color(0.46, 0.72, 0.43) if bag.used_cells() == BagGrid.CAPACITY else Color(0.65, 0.38, 0.26), false, 2.0)
		for placement: BagGrid.Placement in bag.placements():
			var item_rect: Rect2 = Rect2(Vector2(placement.cell) * unit, Vector2(placement.size) * unit).grow(-2.0)
			draw_rect(item_rect, Color(0.31, 0.18, 0.16))
			draw_rect(item_rect, Color(0.88, 0.63, 0.39), false, 2.0)
			var texture: Texture2D = icons.get(placement.item_id) as Texture2D
			if texture == null:
				continue
			var center: Vector2 = (Vector2(placement.cell) + Vector2(placement.size) / 2.0) * unit
			var extent: Vector2 = Vector2(placement.size) * unit * 0.88
			if placement.rotated:
				draw_set_transform(center, PI / 2.0)
				draw_texture_rect(texture, Rect2(-Vector2(extent.y, extent.x) / 2.0, Vector2(extent.y, extent.x)), false)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(texture, Rect2(center - extent / 2.0, extent), false)
		if hover_size != Vector2i.ZERO:
			var preview_rect: Rect2 = Rect2(Vector2(hover_cell) * unit, Vector2(hover_size) * unit).grow(-2.0)
			draw_rect(preview_rect, Color(0.25, 0.8, 0.46, 0.5) if hover_valid else Color(0.95, 0.22, 0.18, 0.5))
			draw_rect(preview_rect, Color(0.56, 1.0, 0.65) if hover_valid else Color(1.0, 0.5, 0.4), false, 3.0)


var bag: BagGrid = BagGrid.new()
var rotated: bool = false
## True after the preparation (not PREP): the bag is shown but cannot be changed.
var _locked: bool = false
var selected_id: String = ""
var item_list: GridContainer
var grid: BackpackGrid
var icons: Dictionary = {}
var count_label: Label
var ready_button: Button
var status_label: Label
var content: MarginContainer
var opening: BagOpening
var opening_tween: Tween
var hover_panel: PanelContainer
var hover_label: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.04, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	content = margin
	var layout: VBoxContainer = VBoxContainer.new()
	margin.add_child(layout)
	var title: Label = Label.new()
	title.text = GameText.get_text("screen.bag.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	layout.add_child(title)
	status_label = Label.new()
	status_label.text = GameText.get_text("screen.bag.instruction")
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(status_label)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(columns)
	var inventory_panel: PanelContainer = PanelContainer.new()
	inventory_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grey: StyleBoxFlat = StyleBoxFlat.new()
	grey.bg_color = Color(0.24, 0.27, 0.30)
	inventory_panel.add_theme_stylebox_override("panel", grey)
	columns.add_child(inventory_panel)
	var inventory_layout: VBoxContainer = VBoxContainer.new()
	inventory_panel.add_child(inventory_layout)
	var inventory_title: Label = Label.new()
	inventory_title.text = GameText.get_text("screen.bag.inventory_title")
	inventory_layout.add_child(inventory_title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory_layout.add_child(scroll)
	item_list = GridContainer.new()
	item_list.columns = ITEM_LIST_COLUMNS
	item_list.add_theme_constant_override("h_separation", 12)
	item_list.add_theme_constant_override("v_separation", 12)
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(item_list)
	var backpack_panel: PanelContainer = PanelContainer.new()
	backpack_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var red: StyleBoxFlat = StyleBoxFlat.new()
	red.bg_color = Color(0.39, 0.07, 0.08)
	red.set_corner_radius_all(24)
	red.set_border_width_all(5)
	red.border_color = Color(0.76, 0.46, 0.20)
	backpack_panel.add_theme_stylebox_override("panel", red)
	columns.add_child(backpack_panel)
	var bag_layout: VBoxContainer = VBoxContainer.new()
	bag_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	backpack_panel.add_child(bag_layout)
	count_label = Label.new()
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bag_layout.add_child(count_label)
	grid = BackpackGrid.new()
	grid.bag = bag
	grid.clip_contents = true
	grid.custom_minimum_size = Vector2(280, 448)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bag_layout.add_child(grid)
	grid.cell_clicked.connect(_on_cell_pressed)
	grid.item_dropped.connect(_on_item_dropped)
	grid.mouse_exited.connect(grid._clear_hover)
	grid.hovered_item_changed.connect(_show_hover)
	for item: ItemDefinition in ItemCatalog.all_items():
		var path: String = "res://assets/images/bag_items/%s.png" % item.id
		if ResourceLoader.exists(path):
			icons[item.id] = load(path) as Texture2D
	grid.icons = icons
	ready_button = Button.new()
	ready_button.text = GameText.get_text("screen.bag.finish")
	ready_button.pressed.connect(_ask_finish)
	bag_layout.add_child(ready_button)
	bag.changed.connect(_refresh)
	opening = BagOpening.new()
	opening.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opening.mouse_filter = Control.MOUSE_FILTER_STOP
	opening.visible = false
	add_child(opening)
	_build_confirm()
	_build_hover_label()
	_refresh()


func _process(_delta: float) -> void:
	if is_instance_valid(hover_panel) and hover_panel.visible:
		_place_hover()


func _on_opening() -> void:
	_refresh()
	GameSounds.play_once(self, &"zip")
	if is_instance_valid(opening_tween):
		opening_tween.kill()
	content.visible = false
	opening.visible = true
	opening.modulate.a = 1.0
	opening.rise = 0.0
	opening.zipper = 0.0
	opening_tween = create_tween()
	opening_tween.tween_property(opening, "rise", 1.0, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	opening_tween.tween_property(opening, "zipper", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	opening_tween.tween_property(opening, "modulate:a", 0.0, 0.07)
	opening_tween.tween_callback(_finish_opening)


func _finish_opening() -> void:
	opening.visible = false
	content.visible = true


func close() -> void:
	_show_hover("")
	if is_instance_valid(opening_tween):
		opening_tween.kill()
	if is_instance_valid(confirm_box):
		confirm_box.visible = false
	super.close()


func _build_confirm() -> void:
	confirm_box = Control.new()
	confirm_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_box.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_box.visible = false
	add_child(confirm_box)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confirm_box.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confirm_box.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.13, 0.15)
	panel_style.set_border_width_all(3)
	panel_style.border_color = Color(0.76, 0.46, 0.20)
	panel_style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	margin.add_child(box)
	var question: Label = Label.new()
	question.text = GameText.get_text("screen.bag.confirm_question")
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_size_override("font_size", 28)
	box.add_child(question)
	var hint: Label = Label.new()
	hint.text = GameText.get_text("screen.bag.confirm_hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	var yes: Button = Button.new()
	yes.text = GameText.get_text("screen.bag.confirm_yes")
	yes.pressed.connect(_confirm_finish)
	buttons.add_child(yes)
	var no: Button = Button.new()
	no.text = GameText.get_text("screen.bag.confirm_no")
	no.pressed.connect(_cancel_finish)
	buttons.add_child(no)


func _ask_finish() -> void:
	if _locked:
		return
	confirm_box.visible = true


func _confirm_finish() -> void:
	confirm_box.visible = false
	_on_finish()


func _cancel_finish() -> void:
	confirm_box.visible = false


func _is_key(event: InputEvent, key: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and (event.keycode == key or event.physical_keycode == key)


func _input(event: InputEvent) -> void:
	if visible and is_instance_valid(confirm_box) and confirm_box.visible:
		# The E press that opened the box was consumed there; this runs on the next key event.
		if _is_key(event, KEY_E) or _is_key(event, KEY_ENTER) or _is_key(event, KEY_KP_ENTER):
			get_viewport().set_input_as_handled()
			_confirm_finish()
		elif _is_key(event, KEY_ESCAPE) or _is_key(event, KEY_BACKSPACE):
			get_viewport().set_input_as_handled()
			_cancel_finish()
		return
	if visible and not _locked and _is_key(event, KEY_E):
		get_viewport().set_input_as_handled()
		_ask_finish()
		return
	if visible and not _locked and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		rotated = not rotated
		grid.rotated = rotated
		var state_word: String = GameText.get_text("screen.bag.rotated_yes" if rotated else "screen.bag.rotated_no")
		status_label.text = GameText.format("screen.bag.status_rotated", [state_word])
		get_viewport().set_input_as_handled()


func _select_item(item_id: String) -> void:
	if _locked or not _has_collected(item_id):
		return
	selected_id = item_id
	rotated = false
	grid.rotated = false
	status_label.text = GameText.format("screen.bag.status_selected", [ItemCatalog.get_item(item_id).display_name])


func _on_cell_pressed(cell: Vector2i) -> void:
	if _locked:
		return
	if cell.x < 0 or cell.x >= BagGrid.COLUMNS or cell.y < 0 or cell.y >= BagGrid.ROWS:
		return
	var existing: String = bag.item_at(cell)
	if not existing.is_empty():
		bag.remove(existing)
		return
	if selected_id.is_empty():
		return
	if bag.place(ItemCatalog.get_item(selected_id), cell, rotated):
		selected_id = ""
		status_label.text = GameText.get_text("screen.bag.status_packed_next")
	else:
		status_label.text = GameText.get_text("screen.bag.status_no_fit")


func _on_item_dropped(item_id: String, cell: Vector2i) -> void:
	if _locked or not _has_collected(item_id):
		return
	var previous: BagGrid.Placement = bag.get_placement(item_id)
	var place_rotated: bool = previous.rotated if previous != null else rotated
	if previous != null:
		bag.remove(item_id)
	if bag.place(ItemCatalog.get_item(item_id), cell, place_rotated):
		selected_id = ""
		rotated = false
		grid.rotated = false
		status_label.text = GameText.get_text("screen.bag.status_moved" if previous != null else "screen.bag.status_packed")
	else:
		if previous != null:
			bag.place(ItemCatalog.get_item(item_id), previous.cell, previous.rotated)
		status_label.text = GameText.get_text("screen.bag.status_no_fit")


func _refresh() -> void:
	if not is_instance_valid(item_list):
		return
	_locked = is_locked_in_phase(GameState.current_phase)
	grid.locked = _locked
	if _locked:
		status_label.text = GameText.get_text("screen.bag.locked_status")
	_show_hover("")  # the tiles are rebuilt below
	for child: Node in item_list.get_children():
		child.queue_free()
	for placement: BagGrid.Placement in bag.placements():
		if not _has_collected(placement.item_id):
			bag.remove(placement.item_id)  # e.g. a shelf item taken back out of the bag
			return  # remove() re-runs _refresh through bag.changed
	for item: ItemDefinition in ItemCatalog.all_items():
		if not _has_collected(item.id) or bag.is_placed(item.id):
			continue
		var button: InventoryTile = InventoryTile.new()
		button.item_id = item.id
		button.icon_texture = icons.get(item.id) as Texture2D
		button.custom_minimum_size = Vector2(ITEM_TILE_SIZE, ITEM_TILE_SIZE)
		button.mouse_entered.connect(_show_hover.bind(item.id))
		button.mouse_exited.connect(_show_hover.bind(""))
		button.locked = _locked
		button.disabled = _locked
		button.pressed.connect(_select_item.bind(item.id))
		item_list.add_child(button)
	count_label.text = GameText.format("screen.bag.cell_count", [bag.used_cells(), BagGrid.CAPACITY])
	grid.queue_redraw()
	ready_button.disabled = _locked
	if _locked:
		ready_button.text = GameText.get_text("screen.bag.finished")
	else:
		ready_button.text = GameText.get_text("screen.bag.ready_to_sleep" if bag.used_cells() == BagGrid.CAPACITY else "screen.bag.finish")


## A big name label that follows the cursor and shows at once (a normal tooltip is small and
## slow), so the player can tell what every picture in the list and in the bag is.
func _build_hover_label() -> void:
	hover_panel = PanelContainer.new()
	hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_panel.visible = false
	hover_panel.z_index = 50
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.08, 0.96)
	style.set_corner_radius_all(12)
	style.set_border_width_all(3)
	style.border_color = Color(0.95, 0.75, 0.30)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	hover_panel.add_theme_stylebox_override("panel", style)
	hover_label = Label.new()
	hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_label.add_theme_font_size_override("font_size", 30)
	hover_panel.add_child(hover_label)
	add_child(hover_panel)


func _show_hover(item_id: String) -> void:
	if not is_instance_valid(hover_panel):
		return
	if item_id.is_empty() or not ItemCatalog.has_item(item_id):
		hover_panel.visible = false
		return
	var item: ItemDefinition = ItemCatalog.get_item(item_id)
	hover_label.text = GameText.format("screen.bag.tooltip", [item.display_name, item.size.x, item.size.y])
	hover_panel.reset_size()
	hover_panel.visible = true
	_place_hover()


func _place_hover() -> void:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var limit: Vector2 = get_viewport_rect().size - hover_panel.size - Vector2(8, 8)
	hover_panel.position = Vector2(minf(mouse.x + 24.0, limit.x), minf(mouse.y + 28.0, limit.y))


func _has_collected(item_id: String) -> bool:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	return inventory != null and inventory.collected_ids.has(item_id)


func _on_finish() -> void:
	if _locked:
		return
	GameState.complete_bag_packing(bag.packed_item_ids())
	visible = false
	packing_finished.emit()
