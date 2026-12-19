extends "res://tests/unit_test_base.gd"
## Collection rules remain separate from packing and the global game state.


func test_one_held_item_and_backpack_gate() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(not inventory.has_backpack, "starts without backpack")
	check(inventory.collected_ids.is_empty(), "inventory starts empty")
	check(inventory.take_item("water_500ml"), "can hold one item before finding bag")
	check(not inventory.take_item("power_bank"), "cannot hold two items")
	check(not inventory.store_held_item(), "cannot store before finding bag")
	check_eq(inventory.held_id, "water_500ml", "item stays held")
	check(inventory.take_backpack(), "backpack picked up")
	check(not inventory.take_backpack(), "backpack only picked up once")
	check(inventory.store_held_item(), "held item stored")
	check_eq(inventory.held_id, "", "hand is free")
	check_eq(inventory.collected_ids, ids(["water_500ml"]), "only stored item collected")
	check(not inventory.take_item("water_500ml"), "cannot collect duplicate")
	check(inventory.take_item("power_bank"), "can take another item")
	inventory.free()


func test_grant_item_collects_without_backpack() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(inventory.grant_item("power_bank"), "granted item is collected")
	check(not inventory.grant_item("power_bank"), "duplicate grant rejected")
	check(not inventory.grant_item("not_an_item"), "unknown grant rejected")
	check_eq(inventory.collected_ids, ids(["power_bank"]), "only valid grant collected")
	check_eq(inventory.held_id, "", "grant does not occupy the hand")
	inventory.free()


func test_remove_item_undoes_a_grant() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	inventory.grant_item("book_03")
	check(inventory.remove_item("book_03"), "granted item can be removed")
	check(not inventory.remove_item("book_03"), "removing twice does nothing")
	check(inventory.collected_ids.is_empty(), "inventory is empty again")
	inventory.free()


func test_invalid_item_and_empty_hand() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(not inventory.take_item("not_an_item"), "unknown item rejected")
	inventory.take_backpack()
	check(not inventory.store_held_item(), "empty hand cannot be stored")
	inventory.free()


func test_only_one_book_fits_in_the_bag() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(not inventory.blocks_item("book_03"), "an empty bag takes a book")
	check(inventory.grant_item("book_03"), "first book goes in")
	check(inventory.blocks_item("book_12"), "a different book is blocked")
	check(not inventory.grant_item("book_12"), "a second book is refused")
	check(not inventory.blocks_item("power_bank"), "other items are not affected")
	check_eq(inventory.collected_ids, ids(["book_03"]), "only the first book is collected")
	inventory.free()


func test_item_added_is_emitted_once_per_new_item() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	var added: Array[String] = []
	inventory.item_added.connect(func(id: String) -> void: added.append(id))
	inventory.grant_item("power_bank")
	inventory.grant_item("power_bank")
	inventory.grant_item("towel")
	check_eq(added, ids(["power_bank", "towel"]), "added ids")
	inventory.free()
