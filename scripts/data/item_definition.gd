class_name ItemDefinition
extends Resource
## Typed data for one of the 29 candidate disaster items (Screens 04, 06, 07, 20).
## Pure data: no UI, packing, or scoring logic. The full list lives in
## scripts/data/item_catalog.gd and is documented in docs/ITEMS.md.

## Hidden priority category. Used only by scoring and result feedback;
## never show it in the exploration or packing UI (Screens 04, 06).
enum Priority {
	TOP_PRIORITY,	# Correct ①: needed in every evacuation; missing one costs the most.
	SEMI_ESSENTIAL,	# Correct ②: clearly helpful, but can be left out when space runs short.
	TRAP,			# Incorrect: looks useful or tempting but fails in a disaster (no power,
					# no gas, too heavy or bulky, or dangerous); packing it is penalised.
}

## Stable snake_case ID. This is what GameState.packed_items stores; never rename one.
@export var id: String = ""
## Player-facing English name.
@export var display_name: String = ""
## Footprint in bag cells: x = width (columns), y = height (rows). Bag is 5 × 8.
@export var size: Vector2i = Vector2i.ONE
@export var priority: Priority = Priority.SEMI_ESSENTIAL
## Optional short, neutral English description of what the item is.
## Must not hint at its priority or say why it is (not) useful.
@export_multiline var description: String = ""


func _init(
	p_id: String = "",
	p_display_name: String = "",
	p_size: Vector2i = Vector2i.ONE,
	p_priority: Priority = Priority.SEMI_ESSENTIAL,
	p_description: String = ""
) -> void:
	id = p_id
	display_name = p_display_name
	size = p_size
	priority = p_priority
	description = p_description


## Number of bag cells the item covers.
func get_area() -> int:
	return size.x * size.y
