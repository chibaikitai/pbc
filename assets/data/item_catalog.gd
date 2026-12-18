class_name ItemCatalog
extends RefCounted
## Central list of emergency bag items (DRAFT: agree final items and sizes with
## the Screen 06 bag packing owner before building UI on top of this).
## IDs are stable and are what GameState.packed_items stores.
## Display names are player-facing English text.

const C := ItemDefinition.Category

## id: [display name, width, height, category]
const ITEMS: Dictionary = {
	# Essential
	"water_2l": ["Water (2L)", 2, 2, C.ESSENTIAL],
	"emergency_food": ["Emergency Food", 2, 1, C.ESSENTIAL],
	"flashlight": ["Flashlight", 1, 2, C.ESSENTIAL],
	"first_aid": ["First Aid Kit", 2, 1, C.ESSENTIAL],
	"portable_toilet": ["Portable Toilet Bags", 1, 1, C.ESSENTIAL],
	"mobile_battery": ["Mobile Battery", 1, 1, C.ESSENTIAL],
	# Useful
	"radio": ["Hand-Crank Radio", 2, 1, C.USEFUL],
	"work_gloves": ["Work Gloves", 1, 1, C.USEFUL],
	"cash_coins": ["Cash and Coins", 1, 1, C.USEFUL],
	"id_copies": ["ID Copies", 1, 1, C.USEFUL],
	"whistle": ["Whistle", 1, 1, C.USEFUL],
	"face_masks": ["Face Masks", 1, 1, C.USEFUL],
	"rain_poncho": ["Rain Poncho", 2, 1, C.USEFUL],
	"emergency_blanket": ["Emergency Blanket", 1, 1, C.USEFUL],
	"wet_wipes": ["Wet Wipes", 1, 1, C.USEFUL],
	# Unnecessary
	"game_console": ["Game Console", 2, 1, C.UNNECESSARY],
	"photo_album": ["Photo Album", 2, 2, C.UNNECESSARY],
	"hair_dryer": ["Hair Dryer", 2, 2, C.UNNECESSARY],
	"manga_books": ["Manga Books", 2, 2, C.UNNECESSARY],
}


static func has_item(id: String) -> bool:
	return ITEMS.has(id)


## Returns null for an unknown ID.
static func get_item(id: String) -> ItemDefinition:
	if not ITEMS.has(id):
		return null
	var row: Array = ITEMS[id]
	return ItemDefinition.new(id, row[0], row[1], row[2], row[3])


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in ITEMS:
		ids.append(id)
	return ids


static func get_ids_in_category(category: ItemDefinition.Category) -> Array[String]:
	var ids: Array[String] = []
	for id: String in ITEMS:
		if ITEMS[id][3] == category:
			ids.append(id)
	return ids
