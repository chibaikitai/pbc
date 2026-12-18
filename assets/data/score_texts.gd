class_name ScoreTexts
extends RefCounted
## Player-facing English feedback for Screen 07 and Screen 20.
## Keep scoring rules out of here (see scripts/core/scoring.gd).

## Why each essential item matters (shown when it was left out).
const MISSING_ESSENTIAL: Dictionary = {
	"water_2l": "Water: tap water may stop for days. Plan for about 3 liters per person per day.",
	"emergency_food": "Emergency food: shops may be closed or empty. Pack food that needs no cooking.",
	"flashlight": "Flashlight: power often goes out after a big earthquake, especially at night.",
	"first_aid": "First aid kit: broken glass and falling objects cause many small injuries.",
	"portable_toilet": "Portable toilet bags: toilets may not flush when water and sewage pipes are damaged.",
	"mobile_battery": "Mobile battery: your phone is your link to alerts, maps, and family.",
}

## Why an unnecessary item was a poor choice (shown when it was packed).
const UNNECESSARY_PACKED: Dictionary = {
	"game_console": "Game console: it is heavy for what it does and needs power you should save for your phone.",
	"photo_album": "Photo album: it takes a lot of space. Keep digital copies of important photos instead.",
	"hair_dryer": "Hair dryer: it needs electricity, which is often out after an earthquake.",
	"manga_books": "Manga books: they are heavy and bulky. Use the space for water or food.",
}

const RESPONSE_FEEDBACK: Dictionary = {
	"took_cover": "You took cover under a sturdy table. Protecting your head first is the most important step.",
	"no_cover": "You did not take cover. During shaking, get under a sturdy table and protect your head.",
	"gas_done": "You shut off the gas after the shaking stopped, which lowers the risk of fire.",
	"gas_missed": "The gas was left on. When it is safe, shut it off to prevent fires.",
	"breaker_done": "You turned off the breaker. This prevents electrical fires when power comes back.",
	"breaker_missed": "The breaker was left on. Damaged wires can start a fire when power returns.",
	"urgent_skipped_utilities": "You left right away. When there is fire or danger, evacuate first and skip the gas and breaker.",
	"urgent_stopped_for_utilities": "You stopped for the gas or breaker in an emergency. When there is fire or danger, evacuate immediately.",
	"evacuated_by_stairs": "You used the stairs. Elevators can stop and trap you after an earthquake.",
}

const RANK_COMMENT: Dictionary = {
	"S": "Excellent! You are well prepared for an earthquake.",
	"A": "Great job! A few small improvements will make you even safer.",
	"B": "Good start. Review the advice below and try again.",
	"C": "Keep learning. Check the advice below and try again.",
}

const PREPARATION_ALL_ESSENTIALS: String = "You packed every essential item. Well done!"
const PREPARATION_NO_UNNECESSARY: String = "You avoided items that waste space."


static func get_missing_essential(id: String) -> String:
	return str(MISSING_ESSENTIAL.get(id, ""))


static func get_unnecessary_packed(id: String) -> String:
	return str(UNNECESSARY_PACKED.get(id, ""))


static func get_response_feedback(key: String) -> String:
	return str(RESPONSE_FEEDBACK.get(key, ""))


static func get_rank_comment(rank: String) -> String:
	return str(RANK_COMMENT.get(rank, ""))
