class_name BagContentsOverlay
extends PlaceholderOverlay
## The Bag overlay ([B]): lists what the player has put in the bag so far.
##
## Stand-in until the real bag screen exists; it reads the shelf items recorded by
## `ShelfItemProp` and does not touch GameState.

@export var empty_text: String = "The bag is empty."
@export var line_format: String = "- %s"
@export var count_line_format: String = "- %s x%d"


func _on_opening() -> void:
	body_label.text = _contents_text()


func _contents_text() -> String:
	if ShelfItemProp.bag_contents.is_empty():
		return empty_text
	var counts: Dictionary[String, int] = {}
	for item: ShelfItemProp in ShelfItemProp.bag_contents:
		counts[item.item_name] = counts.get(item.item_name, 0) + 1
	var lines: PackedStringArray = PackedStringArray()
	for item_name: String in counts:
		var count: int = counts[item_name]
		lines.append(line_format % item_name if count == 1 else count_line_format % [item_name, count])
	return "\n".join(lines)
