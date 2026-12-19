class_name BagGrid
extends RefCounted
## Pure-logic model of the 5 × 8 emergency bag (issue #30). The packing UI (Screen 06)
## sits on top of it; this class has no UI or node dependencies.
##
## Single source of truth: the list of placements (item ID + top-left cell + rotated
## flag). Cell occupancy and the used-cell count are always derived from it, so they
## can never disagree with the placements.
##
## Item priority is deliberately ignored here: it is only for scoring.
##
## Usage:
##   var bag: BagGrid = BagGrid.new()
##   var item: ItemDefinition = ItemCatalog.get_item("water_500ml")
##   if bag.can_place(item, Vector2i(0, 0), false):
##       bag.place(item, Vector2i(0, 0), false)
##   GameState.complete_bag_packing(bag.packed_item_ids())

## Emitted after any successful place, remove, rotate, or clear.
signal changed

const COLUMNS: int = 5
const ROWS: int = 8
const CAPACITY: int = COLUMNS * ROWS


## One item in the bag. Cells are (column, row) with (0, 0) at the top-left.
class Placement:
	extends RefCounted
	var item_id: String = ""
	var cell: Vector2i = Vector2i.ZERO
	var rotated: bool = false
	## Footprint after rotation (width × height in cells).
	var size: Vector2i = Vector2i.ONE

	func _init(p_item_id: String = "", p_cell: Vector2i = Vector2i.ZERO, p_rotated: bool = false, p_size: Vector2i = Vector2i.ONE) -> void:
		item_id = p_item_id
		cell = p_cell
		rotated = p_rotated
		size = p_size

	func covers(target: Vector2i) -> bool:
		return Rect2i(cell, size).has_point(target)

	func duplicate_placement() -> Placement:
		return Placement.new(item_id, cell, rotated, size)


## Placements in the order they were added.
var _placements: Array[Placement] = []


## Footprint of an item: rotating swaps width and height.
static func footprint(item: ItemDefinition, rotated: bool) -> Vector2i:
	if rotated:
		return Vector2i(item.size.y, item.size.x)
	return item.size


## True if the item can go at `cell` (its top-left corner): it is not already in the
## bag, stays inside the 5 × 8 grid, and overlaps no other item.
func can_place(item: ItemDefinition, cell: Vector2i, rotated: bool) -> bool:
	if item == null or item.id == "" or is_placed(item.id):
		return false
	return _fits(Rect2i(cell, footprint(item, rotated)), "")


## Places the item. Returns false and changes nothing if can_place() is false.
func place(item: ItemDefinition, cell: Vector2i, rotated: bool) -> bool:
	if not can_place(item, cell, rotated):
		return false
	_placements.append(Placement.new(item.id, cell, rotated, footprint(item, rotated)))
	changed.emit()
	return true


## Removes the item. Returns false if it was not in the bag.
func remove(item_id: String) -> bool:
	var index: int = _index_of(item_id)
	if index == -1:
		return false
	_placements.remove_at(index)
	changed.emit()
	return true


## Rotates a placed item in place, keeping its top-left cell. Returns false and
## changes nothing if it is not in the bag or the rotated footprint does not fit.
func rotate(item_id: String) -> bool:
	var index: int = _index_of(item_id)
	if index == -1:
		return false
	var current: Placement = _placements[index]
	var new_size: Vector2i = Vector2i(current.size.y, current.size.x)
	if not _fits(Rect2i(current.cell, new_size), item_id):
		return false
	current.rotated = not current.rotated
	current.size = new_size
	changed.emit()
	return true


func clear() -> void:
	if _placements.is_empty():
		return
	_placements.clear()
	changed.emit()


func is_placed(item_id: String) -> bool:
	return _index_of(item_id) != -1


## A copy of the item's placement, or null if it is not in the bag.
func get_placement(item_id: String) -> Placement:
	var index: int = _index_of(item_id)
	if index == -1:
		return null
	return _placements[index].duplicate_placement()


## Copies of all placements, in the order they were added.
func placements() -> Array[Placement]:
	var result: Array[Placement] = []
	for placement: Placement in _placements:
		result.append(placement.duplicate_placement())
	return result


## The ID of the item covering `cell`, or "" if the cell is empty or outside the bag.
func item_at(cell: Vector2i) -> String:
	for placement: Placement in _placements:
		if placement.covers(cell):
			return placement.item_id
	return ""


## Number of occupied cells (0–30), derived from the placements.
func used_cells() -> int:
	var total: int = 0
	for placement: Placement in _placements:
		total += placement.size.x * placement.size.y
	return total


func free_cells() -> int:
	return CAPACITY - used_cells()


## Packed item IDs in the order they were added: what goes in GameState.packed_items.
func packed_item_ids() -> Array[String]:
	var ids: Array[String] = []
	for placement: Placement in _placements:
		ids.append(placement.item_id)
	return ids


func _index_of(item_id: String) -> int:
	for i: int in _placements.size():
		if _placements[i].item_id == item_id:
			return i
	return -1


## True if `rect` is inside the bag and overlaps no placement except `ignore_id`.
func _fits(rect: Rect2i, ignore_id: String) -> bool:
	if rect.size.x < 1 or rect.size.y < 1:
		return false
	if not Rect2i(0, 0, COLUMNS, ROWS).encloses(rect):
		return false
	for placement: Placement in _placements:
		if placement.item_id == ignore_id:
			continue
		if Rect2i(placement.cell, placement.size).intersects(rect):
			return false
	return true
