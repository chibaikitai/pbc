class_name ScoreTexts
extends RefCounted
## Central player-facing text for the score result screens (Screen 07, #8; Screen 20, #21).
## Item lines come from docs/content/item_feedback.md (keys item_feedback.<item_id>);
## keep both in step. toilet_paper has no line on purpose (team decision).
## Never show item feedback in Screens 04 or 06: it reveals the hidden priority.

const PREP_RESULT_TITLE: String = "Preparation Score"
const SCORE_FORMAT: String = "%d / %d"
const FEEDBACK_HEADING: String = "Feedback"
const NEXT_BUTTON: String = "Next"
## Shown before a useful item the player left out.
const LEFT_OUT_PREFIX: String = "You left out: "
## Shown before a trap item the player packed.
const PACKED_PREFIX: String = "You packed: "

## Item feedback, by item ID.
const ITEM_FEEDBACK: Dictionary[String, String] = {
	"water_500ml": "Water: after a strong earthquake, the water supply may stop. Small bottles are light enough to carry.",
	"no_cook_food": "No-cook food: gas and electricity may stop, and shops may have no supplies for days. Energy bars and pull-tab cans need no cooking or tools.",
	"flashlight": "Flashlight: blackouts are common after strong shaking. You need light to move safely at night.",
	"power_bank": "Power bank: your phone is how you get news and contact family. It may be days before you can charge it.",
	"portable_toilet": "Portable toilet: in an apartment building, flushing a toilet may push dirty water into homes below if the pipes are damaged.",
	"valuables": "Cash and ID: card payments may not work during a blackout. Keep coins too, and bring your ID or a copy of it.",
	"first_aid": "First aid kit: broken glass and fallen objects cause many small injuries.",
	"regular_medication": "Medication: it may be hard to see a doctor or get medicine for days.",
	"clothing": "Spare clothes: clean underwear and socks help you stay healthy while you are away from home.",
	"rain_cold_gear": "Rain and cold gear: you may have to wait outside or in a cold shelter. A foil blanket and hand warmers keep you warm.",
	"portable_radio": "Radio: it gives you official news even when the internet and power are down.",
	"work_gloves": "Work gloves: they protect your hands from broken glass and sharp debris.",
	"toiletries": "Toiletries: you may not be able to take a bath. Wet wipes help you stay clean.",
	"towel": "Towel: in smoke, cover your mouth and nose with it. It also keeps you dry and warm.",
	"whistle": "Whistle: if you are trapped, a whistle lets people know where you are.",
	"pen_notebook": "Pen and notebook: write down important information and leave messages when phones do not work.",
	"cashless_card_case": "Cashless cards: credit cards and e-money may not work during a blackout. Bring cash instead.",
	"canned_food_needs_opener": "Canned food without a pull tab: you cannot open it without a can opener. Choose pull-tab cans.",
	"microwave_rice": "Microwavable rice: you cannot heat it when the power and gas are off.",
	"charging_cables": "Charging cables: without a power bank or electricity, cables cannot charge your phone.",
	"cup_noodles": "Cup noodles: you need hot water, and you may not be able to boil any.",
	"water_2l": "A case of 2-liter bottles: it is too heavy to carry while you evacuate. Small bottles are better.",
	"scented_candles": "Candles: aftershocks can knock them over and start a fire. Use a flashlight instead.",
	"guitar": "Guitar: it is far too big. It leaves no room for the things you need.",
	"game_console": "Game console: it does not work in a blackout, and it is heavy.",
	"manga_stack": "Manga: a stack of books is heavy and slows you down.",
	"glass_mug": "Glass mug: it can break while you move and cut you.",
	"photo_album": "Photo album: thick paper is very heavy. Keep digital copies of important photos.",
}

## Summary lines, by key.
const SUMMARY: Dictionary[String, String] = {
	"item_feedback.all_useful": "You packed many useful items. Well done!",
	"item_feedback.no_traps": "You did not pack any items that would slow you down.",
	"item_feedback.space_tip": "Your bag has limited space. Light, small, useful items help you the most.",
}


static func has_item_feedback(item_id: String) -> bool:
	return ITEM_FEEDBACK.has(item_id)


## Feedback for an item, or "" when it has none (toilet_paper, unknown IDs).
static func get_item_feedback(item_id: String) -> String:
	return ITEM_FEEDBACK.get(item_id, "")


static func get_summary(key: String) -> String:
	return SUMMARY.get(key, "")
