class_name ItemCatalog
extends RefCounted
## The single catalog of the 29 candidate items plus 11 bookshelf items, in the team specification's order.
## Kept as code (not 29 .tres files) so the list is easy to review and merge in a PR.
## Spec and reasons for each item: docs/ITEMS.md.
##
## Usage:
##   var item: ItemDefinition = ItemCatalog.get_item("flashlight")
##   for item: ItemDefinition in ItemCatalog.all_items(): ...
##
## Returned ItemDefinition objects are shared: treat them as read-only.

const BAG_COLUMNS: int = 5
const BAG_ROWS: int = 8

const P := ItemDefinition.Priority

## [id, display name, size (width × height), priority, description]
const ITEM_TABLE: Array = [
	# Correct ①: Top Priority
	["water_500ml", "Water (500 ml Bottle)", Vector2i(1, 2), P.TOP_PRIORITY,
		"A 500 ml plastic bottle of drinking water."],
	["no_cook_food", "No-Cook Food", Vector2i(1, 2), P.TOP_PRIORITY,
		"Energy bars and pull-tab cans."],
	["flashlight", "Flashlight", Vector2i(1, 2), P.TOP_PRIORITY,
		"A battery-powered flashlight."],
	["power_bank", "Power Bank", Vector2i(1, 1), P.TOP_PRIORITY,
		"A charged portable battery for a phone."],
	["portable_toilet", "Portable Toilet Set", Vector2i(1, 2), P.TOP_PRIORITY,
		"Emergency toilet bags with black trash bags."],
	["valuables", "Valuables (Cash and ID)", Vector2i(1, 2), P.TOP_PRIORITY,
		"Coins, 1,000-yen bills, and an ID card."],
	# Correct ②: Semi-Essential
	["first_aid", "First Aid Kit", Vector2i(2, 2), P.SEMI_ESSENTIAL,
		"Bandages, gauze, and disinfectant."],
	["regular_medication", "Regular Medication", Vector2i(1, 1), P.SEMI_ESSENTIAL,
		"Medicine you take every day."],
	["clothing", "Spare Clothes", Vector2i(2, 2), P.SEMI_ESSENTIAL,
		"Underwear and socks."],
	["rain_cold_gear", "Rain and Cold Gear", Vector2i(2, 2), P.SEMI_ESSENTIAL,
		"An emergency foil blanket and hand warmers."],
	["portable_radio", "Portable Radio", Vector2i(1, 2), P.SEMI_ESSENTIAL,
		"A small battery-powered radio."],
	["work_gloves", "Work Gloves", Vector2i(1, 2), P.SEMI_ESSENTIAL,
		"Thick cotton work gloves."],
	["toiletries", "Toiletries", Vector2i(1, 2), P.SEMI_ESSENTIAL,
		"A toothbrush and wet wipes."],
	["toilet_paper", "Toilet Paper", Vector2i(2, 2), P.SEMI_ESSENTIAL,
		"A few rolls of toilet paper."],
	["towel", "Towel", Vector2i(1, 2), P.SEMI_ESSENTIAL,
		"A face towel."],
	["whistle", "Whistle", Vector2i(1, 1), P.SEMI_ESSENTIAL,
		"A small plastic whistle."],
	["pen_notebook", "Pen and Notebook", Vector2i(1, 1), P.SEMI_ESSENTIAL,
		"A ballpoint pen and a small notebook."],
	# Incorrect: Traps
	["cashless_card_case", "Cashless Card Case", Vector2i(1, 1), P.TRAP,
		"A case with credit cards and e-money cards."],
	["canned_food_needs_opener", "Canned Food (Needs Opener)", Vector2i(1, 2), P.TRAP,
		"Canned food without a pull tab."],
	["microwave_rice", "Microwavable Rice", Vector2i(1, 2), P.TRAP,
		"Microwavable rice packs and uncooked rice."],
	["charging_cables", "Charging Cables", Vector2i(1, 1), P.TRAP,
		"A bundle of phone charging cables."],
	["cup_noodles", "Cup Noodles", Vector2i(2, 2), P.TRAP,
		"Instant cup noodles."],
	["water_2l", "Case of 2 L Water Bottles", Vector2i(2, 3), P.TRAP,
		"A case of 2-liter water bottles."],
	["scented_candles", "Scented Candles", Vector2i(1, 1), P.TRAP,
		"Decorative scented candles."],
	["guitar", "Guitar", Vector2i(2, 3), P.TRAP,
		"An acoustic guitar."],
	["game_console", "Home Game Console", Vector2i(2, 2), P.TRAP,
		"A home video game console."],
	["manga_stack", "Stack of Thick Manga", Vector2i(2, 2), P.TRAP,
		"A tall stack of thick manga volumes."],
	["glass_mug", "Glass Mug", Vector2i(1, 2), P.TRAP,
		"A favorite glass mug."],
	["photo_album", "Graduation Photo Album", Vector2i(2, 2), P.TRAP,
		"A thick graduation photo album."],
	# Bookshelf items: taken from the shelf in the apartment, not placed as pickups.
	# Priority is provisional (TRAP) until the research member confirms it (docs/ITEMS.md).
	["dinosaur_plush", "Dinosaur Plush", Vector2i(2, 2), P.TRAP,
		"A soft dinosaur toy from the bookshelf."],
	["photo_frame", "Photo Frame", Vector2i(1, 2), P.TRAP,
		"A framed photo from the bookshelf."],
	["book_03", "Book 1", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_12", "Book 2", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_13", "Book 3", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_14", "Book 4", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_15", "Book 5", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_16", "Book 6", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_21", "Book 7", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_28", "Book 8", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
	["book_29", "Book 9", Vector2i(1, 2), P.TRAP,
		"A book from the bookshelf."],
]

## Items the player takes from the bookshelf (see BookshelfProp). They have no pickup spot and
## are never auto-given, so PackingPickupSpawner skips them.
const SHELF_ITEM_IDS: Array[String] = [
	"dinosaur_plush", "photo_frame",
	"book_03", "book_12", "book_13", "book_14", "book_15", "book_16", "book_21", "book_28", "book_29",
]

static var _items: Array[ItemDefinition] = []
static var _by_id: Dictionary[String, ItemDefinition] = {}


## All items (the 29 candidates, then the bookshelf items), in specification order.
static func all_items() -> Array[ItemDefinition]:
	_ensure_built()
	return _items.duplicate()


## Returns null (and warns) for an unknown ID.
static func get_item(id: String) -> ItemDefinition:
	_ensure_built()
	if not _by_id.has(id):
		push_warning("ItemCatalog: unknown item ID '%s'." % id)
		return null
	return _by_id[id]


static func has_item(id: String) -> bool:
	_ensure_built()
	return _by_id.has(id)


static func all_ids() -> Array[String]:
	_ensure_built()
	var ids: Array[String] = []
	for item: ItemDefinition in _items:
		ids.append(item.id)
	return ids


static func items_with_priority(priority: ItemDefinition.Priority) -> Array[ItemDefinition]:
	_ensure_built()
	var result: Array[ItemDefinition] = []
	for item: ItemDefinition in _items:
		if item.priority == priority:
			result.append(item)
	return result


static func _ensure_built() -> void:
	if not _items.is_empty():
		return
	for row: Array in ITEM_TABLE:
		var item: ItemDefinition = ItemDefinition.new(row[0], row[1], row[2], row[3], row[4])
		if _by_id.has(item.id):
			push_error("ItemCatalog: duplicate item ID '%s'." % item.id)
			continue
		if item.size.x < 1 or item.size.y < 1 or item.size.x > BAG_COLUMNS or item.size.y > BAG_ROWS:
			push_error("ItemCatalog: item '%s' size %s does not fit the %d × %d bag." % [item.id, item.size, BAG_COLUMNS, BAG_ROWS])
		_items.append(item)
		_by_id[item.id] = item
