class_name MonologueTexts
extends RefCounted
## Player-facing hitorigoto (the character muttering to themselves) shown in the Monologue box.
## Plain Latin letters, digits and common punctuation only (the web build's built-in font).
## DRAFT WORDING: these hint lines touch on safety actions, so the education member must
## review them before they are merged (docs/ITEMS.md says safety text must not be invented).
## Logic stays out of here except the tiny pure helpers at the bottom (tested in
## tests/test_monologue.gd).

## Name shown on the tag when no name was entered (GameState.character_name is empty).
const DEFAULT_NAME: String = "Me"

## After a time slip: the scenario starts over.
const REDO: Array[String] = [
	"Wait... it is before the fire again. I can still fix this.",
]

## Entering the apartment building: one line, picked at random, once per run.
const ENTER_BUILDING: Array[String] = [
	"Quiet tonight. Everyone must be asleep.",
	"Long day. I just want to get home.",
	"The elevator is slow at this hour...",
]

## What to do next. Keys follow the order in next_hint_key().
const NEXT_HINTS: Dictionary[StringName, String] = {
	&"breaker": "The breaker... I should cut the power before I leave.",
	&"gas": "Did I shut off the gas? I should close the valve.",
	&"bag": "My emergency bag. I should not leave without it.",
}

## Running toward the school and looking around: the neighbours are rushing too.
const SCHOOL_CROWD: Array[String] = [
	"Everyone is running the same way... to the school.",
	"People are rushing out of their homes. Keep going.",
]


## The next thing worth muttering about during the fire phase, or &"" for nothing. The order
## is breaker, gas, bag; a step that is already done is skipped.
static func next_hint_key(is_mitigation: bool, breaker_off: bool, gas_off: bool,
		bag_packed: bool) -> StringName:
	if not is_mitigation:
		return &""
	if not breaker_off:
		return &"breaker"
	if not gas_off:
		return &"gas"
	if not bag_packed:
		return &"bag"
	return &""


## The name for the tag: what the player typed, or DEFAULT_NAME.
static func tag_name(character_name: String) -> String:
	var trimmed: String = character_name.strip_edges()
	return trimmed if not trimmed.is_empty() else DEFAULT_NAME


## True once the player has walked into the building from the street: on the ground floor
## (y under -10, the flat is on 6F) and past the building's front wall (z, metres).
static func is_inside_building(position: Vector3) -> bool:
	return position.y < GROUND_FLOOR_MAX_Y and position.z >= BUILDING_FRONT_Z


## The 6F flat is at about y +0.1, the street and lobby at about -14.9.
const GROUND_FLOOR_MAX_Y: float = -10.0
## The tower body's front wall (ground_lobby.tscn: centre z -0.04, depth 7.38).
const BUILDING_FRONT_Z: float = -3.7
