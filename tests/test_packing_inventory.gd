extends "res://tests/unit_test_base.gd"
## Collection rules remain separate from packing and the global game state.


func test_one_held_item_and_backpack_gate() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(not inventory.has_backpack, "starts without backpack")
	check(inventory.collected_ids.is_empty(), "inventory starts empty")
	check(inventory.take_item("water_500ml"), "can hold one item before finding bag")
	check(not inventory.take_item("flashlight"), "cannot hold two items")
	check(not inventory.store_held_item(), "cannot store before finding bag")
	check_eq(inventory.held_id, "water_500ml", "item stays held")
	check(inventory.take_backpack(), "backpack picked up")
	check(not inventory.take_backpack(), "backpack only picked up once")
	check(inventory.store_held_item(), "held item stored")
	check_eq(inventory.held_id, "", "hand is free")
	check_eq(inventory.collected_ids, ids(["water_500ml"]), "only stored item collected")
	check(not inventory.take_item("water_500ml"), "cannot collect duplicate")
	check(inventory.take_item("flashlight"), "can take another item")
	inventory.free()


func test_grant_item_collects_without_backpack() -> void:
	var inventory: PackingInventory = PackingInventory.new()
	check(inventory.grant_item("flashlight"), "granted item is collected")
	check(not inventory.grant_item("flashlight"), "duplicate grant rejected")
	check(not inventory.grant_item("not_an_item"), "unknown grant rejected")
	check_eq(inventory.collected_ids, ids(["flashlight"]), "only valid grant collected")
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
