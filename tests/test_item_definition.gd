extends "res://tests/unit_test_base.gd"
## ItemDefinition: constructor fields, defaults and footprint area.


func test_constructor_sets_fields() -> void:
	var item: ItemDefinition = ItemDefinition.new("flashlight", "Flashlight", Vector2i(1, 2), ItemDefinition.Priority.TOP_PRIORITY, "A torch.")
	check_eq(item.id, "flashlight", "id")
	check_eq(item.display_name, "Flashlight", "display_name")
	check_eq(item.size, Vector2i(1, 2), "size")
	check_eq(item.priority, ItemDefinition.Priority.TOP_PRIORITY, "priority")
	check_eq(item.description, "A torch.", "description")


func test_defaults() -> void:
	var item: ItemDefinition = ItemDefinition.new()
	check_eq(item.id, "", "default id is empty")
	check_eq(item.size, Vector2i.ONE, "default size is 1x1")
	check_eq(item.priority, ItemDefinition.Priority.SEMI_ESSENTIAL, "default priority")
	check_eq(item.get_area(), 1, "default area is 1")


func test_area_is_width_times_height() -> void:
	var item: ItemDefinition = ItemDefinition.new("x", "X", Vector2i(3, 4))
	check_eq(item.get_area(), 12, "3x4 area")
