extends "res://tests/unit_test_base.gd"
## BagGrid (#30).


func item(id: String) -> ItemDefinition:
	return ItemCatalog.get_item(id)


func test_empty_bag() -> void:
	var bag: BagGrid = BagGrid.new()
	check_eq(bag.used_cells(), 0, "used")
	check_eq(bag.free_cells(), 40, "free")
	check(bag.packed_item_ids().is_empty(), "no ids")


func test_rejects_out_of_bounds() -> void:
	var bag: BagGrid = BagGrid.new()
	check(not bag.can_place(item("guitar"), Vector2i(4, 0), false), "2x3 at column 4")
	check(not bag.can_place(item("guitar"), Vector2i(3, 6), false), "2x3 at row 6")
	check(not bag.can_place(item("whistle"), Vector2i(-1, 0), false), "negative cell")
	check(not bag.can_place(item("whistle"), Vector2i(5, 0), false), "column 5")
	check(not bag.can_place(item("whistle"), Vector2i(0, 8), false), "row 8")
	check(bag.can_place(item("guitar"), Vector2i(3, 5), false), "2x3 in the bottom-right corner")
	check(not bag.can_place(null, Vector2i.ZERO, false), "null item")


func test_rejects_overlap_but_allows_touching() -> void:
	var bag: BagGrid = BagGrid.new()
	check(bag.place(item("cup_noodles"), Vector2i(0, 0), false), "place 2x2")
	check(not bag.can_place(item("whistle"), Vector2i(1, 1), false), "overlap")
	check(bag.can_place(item("whistle"), Vector2i(2, 0), false), "touching on the right")
	check(bag.can_place(item("whistle"), Vector2i(0, 2), false), "touching below")


func test_rejects_duplicate_item() -> void:
	var bag: BagGrid = BagGrid.new()
	check(bag.place(item("water_500ml"), Vector2i(0, 0), false), "first place")
	check(not bag.place(item("water_500ml"), Vector2i(3, 3), false), "second place of the same id")
	check_eq(bag.packed_item_ids(), ids(["water_500ml"]), "ids")


func test_rotation() -> void:
	var bag: BagGrid = BagGrid.new()
	check_eq(BagGrid.footprint(item("guitar"), true), Vector2i(3, 2), "rotated footprint")
	check(bag.place(item("water_500ml"), Vector2i(2, 0), false), "place 1x2")
	check(bag.rotate("water_500ml"), "rotate to 2x1")
	var placement: BagGrid.Placement = bag.get_placement("water_500ml")
	check(placement.rotated and placement.size == Vector2i(2, 1), "rotated state")
	check(bag.place(item("power_bank"), Vector2i(2, 1), false), "block the cell below")
	check(not bag.rotate("water_500ml"), "rotation blocked")
	check(bag.get_placement("water_500ml").rotated, "blocked rotation changes nothing")
	check(not bag.rotate("not_in_bag"), "rotate an item not in the bag")


func test_remove() -> void:
	var bag: BagGrid = BagGrid.new()
	bag.place(item("whistle"), Vector2i(0, 0), false)
	check(bag.remove("whistle"), "remove")
	check(not bag.remove("whistle"), "remove twice")
	check_eq(bag.used_cells(), 0, "used after remove")


func test_used_cells_match_placements_and_never_exceed_capacity() -> void:
	var bag: BagGrid = BagGrid.new()
	for definition: ItemDefinition in ItemCatalog.all_items():
		var placed: bool = false
		for y: int in BagGrid.ROWS:
			for x: int in BagGrid.COLUMNS:
				for rotated: bool in [false, true]:
					if not placed and bag.place(definition, Vector2i(x, y), rotated):
						placed = true
		check(bag.used_cells() <= BagGrid.CAPACITY, "over capacity after " + definition.id)
		var occupied: int = 0
		for y: int in BagGrid.ROWS:
			for x: int in BagGrid.COLUMNS:
				if bag.item_at(Vector2i(x, y)) != "":
					occupied += 1
		check_eq(bag.used_cells(), occupied, "used vs occupied after " + definition.id)
	# Catalog order is not an optimal packing, so the greedy fill may leave a cell or two free.
	check(bag.used_cells() >= BagGrid.CAPACITY - 2, "greedy fill nearly reaches capacity")


func test_returned_placements_are_copies() -> void:
	var bag: BagGrid = BagGrid.new()
	bag.place(item("whistle"), Vector2i(4, 0), false)
	bag.get_placement("whistle").cell = Vector2i(0, 5)
	bag.placements()[0].size = Vector2i(5, 6)
	check_eq(bag.get_placement("whistle").cell, Vector2i(4, 0), "cell unchanged")
	check_eq(bag.used_cells(), 1, "used unchanged")
