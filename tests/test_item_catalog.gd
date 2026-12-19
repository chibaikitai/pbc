extends "res://tests/unit_test_base.gd"
## ItemCatalog / ItemDefinition (#29).


func test_has_28_items_plus_11_shelf_items() -> void:
	check_eq(ItemCatalog.all_items().size(), 39, "item count")


func test_ids_are_unique_snake_case() -> void:
	var snake: RegEx = RegEx.create_from_string("^[a-z0-9]+(_[a-z0-9]+)*$")
	var seen: Dictionary[String, bool] = {}
	for item: ItemDefinition in ItemCatalog.all_items():
		check(not seen.has(item.id), "duplicate id " + item.id)
		check(snake.search(item.id) != null, "not snake_case: " + item.id)
		seen[item.id] = true


func test_ids_used_in_code_are_kept() -> void:
	for id: String in ["water_2l", "power_bank", "first_aid"]:
		check(ItemCatalog.has_item(id), "missing kept id " + id)


func test_every_item_fits_the_bag() -> void:
	for item: ItemDefinition in ItemCatalog.all_items():
		check(item.size.x >= 1 and item.size.y >= 1, "empty size: " + item.id)
		check(item.size.x <= BagGrid.COLUMNS and item.size.y <= BagGrid.ROWS, "too big for bag: " + item.id)
	check_eq(ItemCatalog.get_item("first_aid").size, Vector2i(2, 2), "first aid size")


func test_every_item_has_text() -> void:
	for item: ItemDefinition in ItemCatalog.all_items():
		check(item.display_name != "", "no display name: " + item.id)
		check(item.description != "", "no description: " + item.id)


func test_priority_counts() -> void:
	check_eq(ItemCatalog.items_with_priority(ItemDefinition.Priority.TOP_PRIORITY).size(), 5, "top priority")
	check_eq(ItemCatalog.items_with_priority(ItemDefinition.Priority.SEMI_ESSENTIAL).size(), 13, "semi-essential")
	check_eq(ItemCatalog.items_with_priority(ItemDefinition.Priority.TRAP).size(), 21, "traps")


func test_lookup() -> void:
	var guitar: ItemDefinition = ItemCatalog.get_item("guitar")
	check(guitar != null, "guitar found")
	if guitar != null:
		check_eq(guitar.size, Vector2i(2, 3), "guitar size")
		check_eq(guitar.priority, ItemDefinition.Priority.TRAP, "guitar priority")
	check(ItemCatalog.get_item("not_an_item") == null, "unknown id returns null")


func test_spec_order() -> void:
	var all_ids: Array[String] = ItemCatalog.all_ids()
	check_eq(all_ids[0], "water_500ml", "first item")
	check_eq(all_ids[27], "photo_album", "last item")


func test_callers_cannot_change_the_list() -> void:
	ItemCatalog.all_items().clear()
	check_eq(ItemCatalog.all_items().size(), 39, "catalog size after clearing a copy")


func test_shelf_items_are_in_the_catalog() -> void:
	for id: String in ItemCatalog.SHELF_ITEM_IDS:
		check(ItemCatalog.has_item(id), "%s is in the catalog" % id)
		check(ResourceLoader.exists("res://assets/images/bag_items/%s.png" % id), "%s has a 2D image" % id)


func test_shelf_item_ids_match_the_bookshelf() -> void:
	var shelf: BookshelfProp = BookshelfProp.new()
	var mapped: Array = shelf.catalog_ids.values()
	check_eq(mapped.size(), ItemCatalog.SHELF_ITEM_IDS.size(), "every shelf object has a catalog ID")
	for id: String in ItemCatalog.SHELF_ITEM_IDS:
		check(mapped.has(id), "%s is mapped to a shelf object" % id)
	for node_name: String in shelf.pickable_items:
		check(shelf.catalog_ids.has(node_name), "%s has a catalog ID" % node_name)
	shelf.free()
