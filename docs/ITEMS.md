# Candidate Items (28) — Room Exploration & Bag Packing

Team specification for the items found during room exploration (Screen 04) and packed in the
bag puzzle (Screen 06), and scored on Screens 07 and 20.

- **Code:** `scripts/data/item_catalog.gd` (`ItemCatalog`) builds `ItemDefinition` resources
  (`scripts/data/item_definition.gd`). Keep this table and `ITEM_TABLE` in sync.
- **Bag:** 5 columns × 8 rows = 40 cells.
- **Size** is width × height in cells, as `Vector2i(width, height)`.
- **Priority is hidden:** never show it, or the reasons below, in the exploration or packing UI.
- **2D bag icons:** every item that has a 3D prop has a bag icon (`assets/images/bag_items/<id>.png`) that is a transparent render of its item scene (3/4 view from the front and above, longest side 512 px), so the picture in the bag looks like the object in the room. The item with several props (`no_cook_food`) shows them together. Redo the render when an item model changes.
- **IDs are stable:** `GameState.packed_items` stores them, so never rename one.
- The correct items were selected from the essential emergency bag checklist by the Asobi Bosai Project.

## Scoring

The points below are final (team decision), including **-5 for each trap item**.
The item data does not store points: the rules and the scaling to 100 live in
`scripts/data/scoring.gd`, which is the source of truth if this table and the code ever differ.

## Correct ①: Top Priority (`TOP_PRIORITY`) — 5 items, 10 pts each = 50 pts

| # | ID | Name | Size | Pts |
|---|---|---|---|---|
| 1 | `water_500ml` | Water (500 ml plastic bottle) | 1×2 | 10 |
| 2 | `no_cook_food` | Food (no-cook items like energy bars, pull-tab cans) | 1×2 | 10 |
| 3 | `power_bank` | Portable charger (power bank) | 1×2 | 10 |
| 4 | `portable_toilet` | Portable toilet (with black trash bag set) | 1×2 | 10 |
| 5 | `valuables` | Valuables (cash: coins & 1,000-yen bills, ID) | 1×2 | 10 |

## Correct ②: Semi-Essential (`SEMI_ESSENTIAL`) — 13 items, 3–4 pts each = 50 pts

| # | ID | Name | Size | Pts |
|---|---|---|---|---|
| 7 | `first_aid` | First aid kit | 2×2 | 4 |
| 8 | `regular_medication` | Regular medication | 1×2 | 4 |
| 9 | `clothing` | Clothing (underwear, socks) | 2×2 | 4 |
| 10 | `aluminum_blanket` | Emergency foil blanket | 1×2 | 4 |
| 10b | `raincoat` | Raincoat | 1×2 | 4 |
| 10c | `heat_pack` | Hand warmers | 1×1 | 3 |
| 11 | `portable_radio` | Portable radio | 1×2 | 4 |
| 12 | `work_gloves` | Work gloves | 1×2 | 4 |
| 13 | `toiletries` | Toiletries (toothbrush, wet wipes) | 1×2 | 4 |
| 14 | `toilet_paper` | Toilet paper | 2×2 | 4 |
| 15 | `towel` | Towel | 1×2 | 4 |
| 16 | `whistle` | Whistle | 1×1 | 4 |
| 17 | `pen_notebook` | Pen & notebook | 1×2 | 3 |

## Incorrect: Point Deduction / Traps (`TRAP`) — 10 items

| # | ID | Name | Size | Why it is a trap |
|---|---|---|---|---|
| 18 | `canned_food_needs_opener` | Canned food requiring a can opener | 1×2 | Can't be opened without a can opener |
| 19 | `microwave_rice` | Microwavable rice pack / uncooked rice | 1×2 | Can't be heated with power and gas out |
| 20 | `cup_noodles` | Cup noodles *(deceptively useful)* | 2×2 | Can't boil water |
| 21 | `water_2l` | Case of 2 L water bottles *(deceptively useful)* | 2×3 | Too heavy to carry while evacuating |
| 22 | `scented_candles` | Scented candles *(deceptively useful)* | 1×1 | Fire hazard if knocked over by aftershocks |
| 23 | `guitar` | Guitar *(bulky / personal)* | 2×3 | Too huge; essential items won't fit |
| 24 | `game_console` | Home game console *(bulky / personal)* | 2×2 | Useless in a blackout and heavy |
| 25 | `manga_stack` | Stack of thick manga *(bulky / personal)* | 2×2 | Heavy and slows down evacuation |
| 26 | `glass_mug` | Glass mug *(bulky / personal)* | 1×2 | Dangerous if it shatters while moving |
| 27 | `photo_album` | Thick graduation photo album *(bulky / personal)* | 2×2 | Paper stacks are extremely heavy |

## Bookshelf items — 11 items (provisional `TRAP`)

Objects on the apartment bookshelf that the player can take with [E] and store with [T]. They are
**not** part of the team's item specification: the priority below is a placeholder and needs
the research member's decision. They are never given automatically (see `ItemCatalog.SHELF_ITEM_IDS`).
Each of the nine books on the shelf is its own item, numbered in the order of `BookshelfProp.pickable_items`.

| ID | Name | Size | Priority |
|---|---|---|---|
| `dinosaur_plush` | Dinosaur plush | 2×2 | `TRAP` (provisional) |
| `photo_frame` | Photo frame | 1×2 | `TRAP` (provisional) |
| `book_03` … `book_29` | Book 1 … Book 9 (shelf meshes `Book_03`, `Book_12`, `Book_13`, `Book_14`, `Book_15`, `Book_16`, `Book_21`, `Book_28`, `Book_29`) | 1×2 each | `TRAP` (provisional) |

They have no feedback line yet (`docs/content/item_feedback.md`): the education member must write one from an official source before they are scored with feedback.
Their 2D images in `assets/images/bag_items/` are simple placeholders to be replaced by the graphics member (the plush and the photo frame are renders of the shelf models; the books are still placeholders).
Only **one book** fits in the bag, whichever it is (`PackingInventory.blocks_item`).

## Space check

All 18 correct items together need exactly **40 cells** (Top Priority 10 + Semi-Essential 30): taking every correct item fills the 40-cell bag and scores 100, so nothing else is needed to fill it.

## ID notes

- `first_aid` keeps the ID already used by `scripts/ui/mock_bag_ui.gd`.
- `flashlight`, `charging_cables` and `cashless_card_case` were removed from the catalog (no 3D model: the phone light replaces the flashlight). The preparation score is still scaled to 100 (`PREPARATION_BEST_RAW` is now 100: the correct items add up to exactly 100 points).
- `rain_cold_gear` was split into `aluminum_blanket`, `raincoat` and `heat_pack` (each has its own 3D prop and bag icon); an old ID must not be reused.
- Sizes of `power_bank`, `regular_medication` and `pen_notebook` were raised to 1×2 so that the correct items fill the bag exactly. Bread and Calorie Friends are both `no_cook_food`: once one is taken the other disappears from the room until the first is put back (`ItemProp.vanish_when_kind_taken`).
- `water_2l` also keeps its existing ID, but under this spec a 2 L case is **item 23 (a trap)**.
  The drinking water to pack is `water_500ml`. The mock bag still packs `water_2l` until the real
  packing UI replaces it.
