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
	"power_bank": "Power bank: your phone is how you get news and contact family. It may be days before you can charge it.",
	"portable_toilet": "Portable toilet: in an apartment building, flushing a toilet may push dirty water into homes below if the pipes are damaged.",
	"valuables": "Cash and ID: card payments may not work during a blackout. Keep coins too, and bring your ID or a copy of it.",
	"first_aid": "First aid kit: broken glass and fallen objects cause many small injuries.",
	"regular_medication": "Medication: it may be hard to see a doctor or get medicine for days.",
	"clothing": "Spare clothes: clean underwear and socks help you stay healthy while you are away from home.",
	"aluminum_blanket": "Foil blanket: it is very light and keeps body heat in if you wait outside or in a cold shelter.",
	"raincoat": "Raincoat: rain and wind take your body heat fast, and wet clothes make an evacuation harder.",
	"heat_pack": "Hand warmers: cheap, light and quick to warm up when the night is cold.",
	"portable_radio": "Radio: it gives you official news even when the internet and power are down.",
	"work_gloves": "Work gloves: they protect your hands from broken glass and sharp debris.",
	"toiletries": "Toiletries: you may not be able to take a bath. Wet wipes help you stay clean.",
	"towel": "Towel: in smoke, cover your mouth and nose with it. It also keeps you dry and warm.",
	"whistle": "Whistle: if you are trapped, a whistle lets people know where you are.",
	"pen_notebook": "Pen and notebook: write down important information and leave messages when phones do not work.",
	"canned_food_needs_opener": "Canned food without a pull tab: you cannot open it without a can opener. Choose pull-tab cans.",
	"microwave_rice": "Microwavable rice: you cannot heat it when the power and gas are off.",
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


## True when the game is in Japanese: the lookups below try ScoreTextsJa first and fall back to
## the English text for anything it does not have.
static func _ja() -> bool:
	return GameText.language() == "ja"


## A single string (one of the constants above, by its name) in the current language.
## The screens read the constants through this, not directly.
static func text(name: String) -> String:
	if _ja() and ScoreTextsJa.STRINGS.has(name):
		return ScoreTextsJa.STRINGS[name]
	return str((load("res://assets/data/score_texts.gd") as GDScript).get_script_constant_map()[name])


## Feedback for an item, or "" when it has none (toilet_paper, unknown IDs).
static func get_item_feedback(item_id: String) -> String:
	if _ja() and ScoreTextsJa.ITEM_FEEDBACK.has(item_id):
		return ScoreTextsJa.ITEM_FEEDBACK[item_id]
	return ITEM_FEEDBACK.get(item_id, "")


static func get_summary(key: String) -> String:
	if _ja() and ScoreTextsJa.SUMMARY.has(key):
		return ScoreTextsJa.SUMMARY[key]
	return SUMMARY.get(key, "")


# --- Screen 20: Final Result and Education Review (#21) ---------------------
# From docs/content/education_review.md (keys review_*) and learn_more.md (keys learn_*).

const RESULT_SCORE_FORMAT: String = "%d / %d"
const RANK_FORMAT: String = "Rank %s"
const DETAILS_BUTTON: String = "Details"
const LEARN_MORE_TITLE: String = "Learn More"
const CLOSE_BUTTON: String = "Close"
const BAG_HEADING: String = "Your emergency bag"
## How long the run took (#187): minutes and seconds, e.g. "Time: 4:32".
const TIME_FORMAT: String = "Time: %d:%02d"
## Score details (#188): one line per scored point, e.g. "-5: Guitar" or "+30: Took cover".
const SCORE_DETAILS_HEADING: String = "Score details"
const DETAIL_LINE_FORMAT: String = "%s: %s"
## Shown when no packed item changed the Preparation Score.
const DETAIL_NO_ITEMS: String = "No items packed"
## The right side of the result screen before a card is chosen, and for a card without a note.
const DETAIL_PICK_HINT: String = "Choose an item on the left to see why it matters."
const DETAIL_NO_NOTE: String = "No extra note for this item."
## Preparation card of an item the player left out (0 points).
const DETAIL_LEFT_OUT_FORMAT: String = "Left out: %s"

## Labels of the Response Score lines, by "<Scoring line subject>.<done|missed|urgent>".
## Lines without a label (the coat, which gives no points) are not listed.
const DETAIL_LABELS: Dictionary[String, String] = {
	"took_cover.done": "Took cover",
	"took_cover.missed": "Did not take cover",
	"gas.done": "Shut off the gas",
	"gas.missed": "Left the gas on",
	"gas.urgent": "Gas: left right away (danger)",
	"breaker.done": "Turned off the breaker",
	"breaker.missed": "Left the breaker on",
	"breaker.urgent": "Breaker: left right away (danger)",
	"route.done": "Used the stairs",
	"route.missed": "Did not use the stairs",
	"coat.done": "Put on a coat",
	"time.done": "Clear time",
	"shoes.done": "Put your shoes back on",
	"glass.missed": "Stepped on broken glass",
}

const REVIEW: Dictionary[String, String] = {
	"review_title_clear": "GAME CLEAR!",
	"review_title_game_over": "GAME OVER",
	"review_preparation": "Preparation Score",
	"review_response": "Response Score",
	"review_overall": "Overall Evaluation",
	"review_learn": "What to remember",
	"review_play_again": "Play Again",
	"review_return_title": "Return to Title",
	"review_cover_done": "You took cover. When the shaking starts, your safety comes first. Get under a strong table, or move to a place where nothing can fall on you, fall over onto you, or slide into you. Stay there until the shaking stops.",
	"review_cover_missed": "You did not take cover. When the shaking starts, protect yourself first. Get under a strong table, or move to a place where nothing can fall on you, fall over onto you, or slide into you. Stay there until the shaking stops.",
	"review_no_rush": "Do not run outside during or right after the shaking. Roof tiles, window glass and signs can fall from buildings.",
	"review_gas_breaker_done": "You turned off the breaker and closed the gas before you left. Well done. Many earthquake fires are caused by electricity, including fires that start when the power comes back on. Turning off the breaker helps prevent them.",
	"review_gas_breaker_missed": "Before you evacuate, turn off the breaker and close the gas valve. Many earthquake fires are caused by electricity, including fires that start when the power comes back on.",
	"review_urgent": "Your life comes first. If a fire is coming close, or you feel you are in danger, do not stop for the gas or breaker. Leave right away and go to a safe place.",
	"review_stairs_done": "You used the stairs. Well done. In strong shaking, elevators stop automatically, and they may stay stopped until they are checked. People can be trapped inside.",
	"review_elevator_trap": "You were trapped in the elevator. In strong shaking, elevators stop automatically, and they may stay stopped until they are checked. Use the stairs when you evacuate. If you are ever in an elevator when shaking starts, press all the floor buttons and get off at the first floor where it stops. If you are trapped, use the intercom to call for help.",
	"review_late_gas_breaker": "You closed it, but only after the fire sent you back in time. Close the gas valve and turn off the breaker before you leave, so the fire never starts. Many earthquake fires are caused by electricity, including fires that start when the power comes back on.",
	"review_late_stairs": "You took the stairs, but only after the elevator stopped and sent you back in time. In strong shaking, elevators stop automatically, and people can be trapped inside. Use the stairs the first time.",
	"review_time": "A fast evacuation matters. The time runs from the earthquake until you reach the shelter. You get full points for finishing in 6 minutes or less, and the points fall to 0 at 15 minutes.",
	"review_shoes_on": "You put your shoes back on before you left. Good thinking. After an earthquake the floor is covered with broken glass, so wear shoes with thick soles before you walk around.",
	"review_glass_cut": "You stepped on broken glass without shoes. Broken glass cuts feet badly, and a cut makes it hard to evacuate. Put your shoes on before you walk around.",
	"review_coat_on": "You put on a coat before you left. Good thinking. After an earthquake you may wait outside or in a cold shelter for a long time, and long sleeves also protect your arms from broken glass.",
}

## Key phrases of the explanations on the result screen: DebriefUI.mark_keywords() wraps them in
## [kw] tags (KeywordText), so they are light yellow with a dotted underline like the key words in
## the subtitles and missions. Each phrase
## must occur in a text (a test checks it, and that every text has at least one).
const KEY_PHRASES: Array[String] = [
	"Get under a strong table",
	"your safety comes first",
	"protect yourself first",
	"Do not run outside",
	"turn off the breaker",
	"close the gas valve",
	"turned off the breaker and closed the gas",
	"caused by electricity",
	"Your life comes first",
	"Leave right away",
	"elevators stop automatically",
	"Use the stairs",
	"use the intercom",
	"long sleeves",
	"shoes with thick soles",
	"Put your shoes on",
	"before you leave",
	"6 minutes or less",
	"fall to 0 at 15 minutes",
	"may not be able to boil any",
	"water supply may stop",
	"need no cooking",
	"get news and contact family",
	"dirty water into homes below",
	"card payments may not work",
	"broken glass and fallen objects",
	"hard to see a doctor",
	"clean underwear and socks",
	"keeps body heat in",
	"take your body heat",
	"quick to warm up",
	"official news",
	"protect your hands",
	"wet wipes",
	"cover your mouth and nose",
	"lets people know where you are",
	"leave messages",
	"without a can opener",
	"cannot heat it",
	"too heavy to carry",
	"start a fire",
	"far too big",
	"does not work in a blackout",
	"heavy and slows you down",
	"can break while you move",
	"very heavy",
	"Keep digital copies",
]

## Details panel sections, in order: [key, title, body].
const LEARN_MORE: Array[Array] = [
	["learn_shindo", "The shindo scale", "Japan measures how strongly the ground shakes at each place with the JMA seismic intensity scale, called shindo. It has 10 levels: 0, 1, 2, 3, 4, 5 Lower, 5 Upper, 6 Lower, 6 Upper and 7. In this game, the shaking was 5 Upper.\n4: Most people are startled. Unstable ornaments may fall.\n5 Lower: Many people feel they need to hold onto something. Unsecured furniture may move.\n5 Upper: Walking is difficult without holding onto something. TVs may fall, and unsecured furniture may topple over.\n6 Lower: It is difficult to remain standing. Doors may become stuck.\n6 Upper: You cannot stand or move without crawling.\n7: Most unsecured furniture moves and topples over, or may even be thrown through the air.\nShaking on the upper floors of a building can be much stronger than on the ground."],
	["learn_after_shaking", "After strong shaking", "At about shindo 5 Lower or more, gas meters with safety devices stop the gas by themselves, and the water and power may stop. At about shindo 4 or more, trains and highways may stop for safety checks. For several days after a disaster, the things you need may not reach the shops."],
	["learn_furniture", "Fix your furniture", "In recent earthquakes, 30 to 50% of injuries were caused by furniture that fell, toppled over or moved. Keep less furniture in the rooms where you live and sleep, and do not block doors or hallways. The surest way to stop furniture from falling is to screw it to the wall with L-shaped metal brackets."],
	["learn_contact", "Contacting your family", "After a disaster, phone calls are hard to get through. In Japan, the Disaster Emergency Message Dial (171) lets you record and listen to voice messages, and the web171 message board works on the internet. Mobile phone companies also run disaster message boards. Learn how to use them, and agree with your family on how to contact each other and where to meet."],
	["learn_prepare", "Prepare at home", "Keep the food, water and daily goods you need to live at home for several days. Keep an emergency bag where you can grab it quickly. Put slippers or sneakers near your bed, so you can walk on broken glass during a blackout at night."],
	["learn_elevator", "If you are in an elevator", "Press the buttons for all floors, and get off at the first floor where the elevator stops. If you are trapped, use the intercom or emergency call button to call for help."],
	["learn_smoke", "Moving through smoke", "Smoke from fires often kills. Cover your mouth and nose with a handkerchief or towel, and keep low as you move, because smoke rises."],
	["learn_where_to_go", "Where to go", "If a big fire threatens your area and you feel in danger, go to a temporary gathering place or an evacuation site. Check where they are before a disaster, for example on the Tokyo Disaster Prevention Map."],
]


static func get_review(key: String) -> String:
	if _ja() and ScoreTextsJa.REVIEW.has(key):
		return ScoreTextsJa.REVIEW[key]
	return REVIEW.get(key, "")


## Label for a Response Score detail line, or "" when the key has none.
static func get_detail_label(key: String) -> String:
	if _ja() and ScoreTextsJa.DETAIL_LABELS.has(key):
		return ScoreTextsJa.DETAIL_LABELS[key]
	return DETAIL_LABELS.get(key, "")


## The Details panel sections of the current language: [key, title, body].
static func learn_more() -> Array[Array]:
	return ScoreTextsJa.LEARN_MORE if _ja() else LEARN_MORE


## The key phrases of the current language (see KEY_PHRASES).
static func key_phrases() -> Array[String]:
	return ScoreTextsJa.KEY_PHRASES if _ja() else KEY_PHRASES
