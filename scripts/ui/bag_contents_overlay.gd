class_name BagContentsOverlay
extends PlaceholderOverlay
## The Bag overlay ([B]): lists the candidate items found in the room so far
## (`GameState.discovered_items`, Screen 04, #5), then what the player has put in the bag.
##
## Stand-in until the real bag screen (Screen 06, #7) exists. It only reads GameState and the
## shelf items recorded by `ShelfItemProp`; it never changes them. Text comes from GameText
## (`screen.bag.*`).


func _on_opening() -> void:
	body_label.text = _found_text() + "\n\n" + _contents_text()


func _found_text() -> String:
	var found: Array[String] = GameState.discovered_items
	if found.is_empty():
		return GameText.get_text("screen.bag.found_none")
	var lines: PackedStringArray = PackedStringArray()
	lines.append(GameText.format("screen.bag.found_heading", [found.size()]))
	for item_id: String in found:
		var item: ItemDefinition = ItemCatalog.get_item(item_id)
		if item != null:
			lines.append(GameText.format("screen.bag.line", [item.display_name]))
	return "\n".join(lines)


func _contents_text() -> String:
	if ShelfItemProp.bag_contents.is_empty():
		return GameText.get_text("screen.bag.empty")
	var counts: Dictionary[String, int] = {}
	for item: ShelfItemProp in ShelfItemProp.bag_contents:
		counts[item.item_name] = counts.get(item.item_name, 0) + 1
	var lines: PackedStringArray = PackedStringArray()
	lines.append(GameText.get_text("screen.bag.contents_heading"))
	for item_name: String in counts:
		var count: int = counts[item_name]
		if count == 1:
			lines.append(GameText.format("screen.bag.line", [item_name]))
		else:
			lines.append(GameText.format("screen.bag.line_count", [item_name, count]))
	return "\n".join(lines)
