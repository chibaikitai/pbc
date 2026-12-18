class_name ItemDefinition
extends RefCounted
## Typed data for one emergency bag item (Screen 06 packing, Screen 07/20 scoring).
## Holds facts about the item only. Score weights live in scripts/core/scoring.gd,
## and player-facing feedback lives in assets/data/score_texts.gd.

## Hidden priority category. Used by scoring only; never show it in the packing UI.
enum Category {
	ESSENTIAL,		# needed in almost every evacuation
	USEFUL,			# helps, but can be skipped when space is short
	UNNECESSARY,	# wastes space in an emergency bag
}

var id: String = ""
var display_name: String = ""
var width: int = 1
var height: int = 1
var category: Category = Category.USEFUL


func _init(p_id: String, p_display_name: String, p_width: int, p_height: int, p_category: Category) -> void:
	id = p_id
	display_name = p_display_name
	width = p_width
	height = p_height
	category = p_category


## Number of bag cells this item covers (5 x 6 grid = 30 cells total).
func get_area() -> int:
	return width * height
