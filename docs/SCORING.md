# Scoring & Item Data (Screens 06, 07, 20)

> **Status: DRAFT.** Items, sizes, categories, and point values are a first proposal.
> Agree them with the Screen 06 (bag packing) owner before building UI on top.

| File | Role |
|---|---|
| `scripts/core/item_definition.gd` (`ItemDefinition`) | Typed data for one item: ID, English name, width × height, hidden category |
| `assets/data/item_catalog.gd` (`ItemCatalog`) | The list of all items. IDs are stored in `GameState.packed_items` |
| `scripts/core/scoring.gd` (`Scoring`) | Shared score logic and **all weights** (pure functions, no UI, no `GameState`) |
| `assets/data/score_texts.gd` (`ScoreTexts`) | Player-facing English feedback, looked up by item ID / feedback key |

## Items (5 × 6 bag = 30 cells)

Category is **hidden** from the packing UI (Screen 06). It is only used for scoring and feedback.

| ID | Name | Size (W×H) | Category |
|---|---|---|---|
| `water_2l` | Water (2L) | 2×2 | Essential |
| `emergency_food` | Emergency Food | 2×1 | Essential |
| `flashlight` | Flashlight | 1×2 | Essential |
| `first_aid` | First Aid Kit | 2×1 | Essential |
| `portable_toilet` | Portable Toilet Bags | 1×1 | Essential |
| `mobile_battery` | Mobile Battery | 1×1 | Essential |
| `radio` | Hand-Crank Radio | 2×1 | Useful |
| `work_gloves` | Work Gloves | 1×1 | Useful |
| `cash_coins` | Cash and Coins | 1×1 | Useful |
| `id_copies` | ID Copies | 1×1 | Useful |
| `whistle` | Whistle | 1×1 | Useful |
| `face_masks` | Face Masks | 1×1 | Useful |
| `rain_poncho` | Rain Poncho | 2×1 | Useful |
| `emergency_blanket` | Emergency Blanket | 1×1 | Useful |
| `wet_wipes` | Wet Wipes | 1×1 | Useful |
| `game_console` | Game Console | 2×1 | Unnecessary |
| `photo_album` | Photo Album | 2×2 | Unnecessary |
| `hair_dryer` | Hair Dryer | 2×2 | Unnecessary |
| `manga_books` | Manga Books | 2×2 | Unnecessary |

Note: all Essential + Useful items together cover 23 cells, so they all fit in the bag.
If the puzzle should force trade-offs, make some items bigger.

## Preparation Score (0–100)

| Category | Points per distinct item |
|---|---|
| Essential | 12 (6 items = 72) |
| Useful | 4 (9 items = 36) |
| Unnecessary | 0 (it only wastes space) |

Total is capped at 100. Duplicate and unknown IDs add nothing.
Feedback: each missing Essential item and each packed Unnecessary item gets one line from `ScoreTexts`.

## Response Score (0–100)

| Action | Points |
|---|---|
| Took cover during the quake | 30 |
| Evacuated by the stairs | 40 |
| Shut off the gas | 15 |
| Turned off the breaker | 15 |

**Urgent evacuation rule:** when the run requires leaving immediately (fire, smoke, collapse risk),
skipping the gas and breaker is the correct choice and earns their points; stopping to do them
earns 0 for that action. `urgent_evacuation` is not tracked in `GameState` yet (ask the team before adding it).

Elevator entrapment and quake hazard impact are Game Over outcomes, so they are not scored here.

## Overall evaluation (Preparation + Response, 0–200)

| Rank | Total |
|---|---|
| S | 180+ |
| A | 140–179 |
| B | 100–139 |
| C | 0–99 |

## Usage from a result screen

```gdscript
var record: Scoring.ResponseRecord = Scoring.ResponseRecord.new()
record.took_cover = GameState.took_cover_in_quake
record.gas_shut_off = GameState.gas_shut_off
record.breaker_shut_off = GameState.breaker_shut_off
record.evacuated_by_stairs = true
var final_result: Scoring.FinalResult = Scoring.calculate_final(GameState.packed_items, record)
```

`Scoring` must never reference the `GameState` Autoload: the result screen copies the flags into a
`ResponseRecord`. This keeps scoring testable headless with `godot --headless --script <test>.gd`.
