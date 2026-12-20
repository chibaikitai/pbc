class_name ScreenTexts
extends RefCounted
## Central place for player-facing text of full-screen messages.
## Keep gameplay logic out of here; look texts up by key.
## Bodies, goals and Profile missions mark the words that explain a cause or the next action
## with [kw]...[/kw] (KeywordText, #185); they are shown in KeywordLabels. Titles, labels and
## headings stay plain.

const MESSAGES: Dictionary = {
	# Mission 1-1 (Game Start): go home. Mission 1-2 has its own screen, a step into the flat.
	&"mission1_intro": {
		"label": "MISSION 1-1",
		"title": "Go Home",
		"body": "You live alone in a small apartment in Tokyo (Room 601, 6F).\nYou are on your way home.",
		"goal": "[kw]Go home[/kw] (Room 601, 6F).",
	},
	# Mission 1-2: opens when the player has walked a step into the flat.
	&"mission1_2_intro": {
		"label": "MISSION 1-2",
		"title": "Prepare for the Earthquake",
		"body": "You are home.\nSearch the room for [kw]disaster supplies[/kw].\nPrepare your [kw]emergency bag[/kw].",
		"goal": "Pack your [kw]emergency bag[/kw].",
	},
	# Screen 13 (#14): the Mission 2 briefing after the fire announcement. Its prompt says
	# "Start" (docs/content/missions.md); Continue opens Screen 14, the evacuation exploration.
	&"mission2_intro": {
		"label": "MISSION 2",
		"title": "Evacuate from the Building",
		"body": "A [kw]fire[/kw] has started near your building.\nIt is not safe to stay here.\nGet ready to leave, and find a [kw]safe way out[/kw] of the building.\nDon't leave anything behind that could start a [kw]second disaster[/kw].",
		"goal": "[kw]Get out[/kw] of the building.",
		"prompt_key": "screen.start_prompt",
	},
	# Mission 3: opens when the player steps out of the building (Mission 2 done); [M] shows it again.
	&"mission3_intro": {
		"label": "MISSION 3",
		"title": "Evacuate to the Shelter",
		"body": "You are out of the building.\nFollow the [kw]evacuation signs[/kw] to the Sakura Elementary School gym.\nStay safe and keep away from [kw]walls[/kw] and [kw]power lines[/kw].",
		"goal": "Go to the [kw]school gym[/kw].",
		"prompt_key": "screen.start_prompt",
	},
	# Screen 18 (#19): the player took the elevator down after the quake. Its prompt opens the
	# final result (Screen 20).
	&"elevator_trap": {
		"title": "GAME OVER",
		"heading": "TRAPPED IN ELEVATOR!",
		"title_color": Color(1.0, 0.18, 0.18),
		"title_size": 120,
		"title_outline": 10,
		"body": "The shaking stopped the [kw]elevator[/kw] between floors.\nThe doors will not open.",
		"prompt_key": "screen.results_prompt",
	},
	# After the time slip (the player saw their own apartment burn): the mission names what to
	# prevent. It does not say how.
	&"mission_prevent_breaker": {
		"label": "MISSION 2+",
		"title": "Prevent the Electrical Leak",
		"prompt_key": "screen.start_prompt",
	},
	&"mission_prevent_gas": {
		"label": "MISSION 2+",
		"title": "Prevent the Gas Leak",
		"prompt_key": "screen.start_prompt",
	},
	&"mission_prevent_both": {
		"label": "MISSION 2+",
		"title": "Prevent the Electrical and Gas Leaks",
		"prompt_key": "screen.start_prompt",
	},
	# After the elevator time slip.
	&"mission_no_elevator": {
		"label": "MISSION",
		"title": "Get Out Without the Elevator",
		"prompt_key": "screen.start_prompt",
	},
	# Screen 10 (#11): the result of the quake. Which one shows depends on whether the
	# player took cover (ScreenFlow._message_key).
	&"quake_avoided": {
		"title": "Well done",
		"body": "You appear to be uninjured.",
	},
	&"quake_hit": {
		"title": "Head injury",
		"body": "You did not take cover under the desk.\n[kw]Something fell on your head[/kw]. You feel dizzy and will move more slowly.",
	},
}


static func has_message(key: StringName) -> bool:
	return MESSAGES.has(key)


## GameText key for the prompt line of a message ("[E] Continue" unless it sets its own).
static func get_prompt_key(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("prompt_key", "screen.continue_prompt"))


## One text field of a message in the current language: the Japanese one when GameText's language
## is Japanese and ScreenTextsJa has it, otherwise the English one ("" if the message has none).
static func _field(key: StringName, field: String) -> String:
	if GameText.language() == "ja":
		var ja: Dictionary = ScreenTextsJa.MESSAGES.get(key, {})
		if ja.has(field):
			return str(ja[field])
	return str(MESSAGES.get(key, {}).get(field, ""))


## Small heading above the title ("MISSION 2"), or "" when the message has none.
static func get_label(key: StringName) -> String:
	return _field(key, "label")


## The one thing to do, shown in a highlighted box, or "" when the message has none (plain
## text; get_style() keeps the [kw] tags for the MessageScreen).
static func get_goal(key: StringName) -> String:
	return KeywordText.strip(_field(key, "goal"))


static func get_title(key: StringName) -> String:
	return _field(key, "title")


## Optional look of a message (label, goal, heading line, title colour/size/outline); empty if it has none.
## The goal keeps its [kw] key-word tags.
static func get_style(key: StringName) -> Dictionary:
	var data: Dictionary = MESSAGES.get(key, {})
	var style: Dictionary = {}
	for name: String in ["label", "goal", "heading", "title_color", "title_size", "title_outline"]:
		if data.has(name):
			style[name] = data[name]
	for name: String in ["label", "goal", "heading"]:
		if data.has(name):
			style[name] = _field(key, name)
	return style


## The body as plain text (no key-word tags).
static func get_body(key: StringName) -> String:
	return KeywordText.strip(get_marked_body(key))


## The body with its [kw] key-word tags, for the MessageScreen.
static func get_marked_body(key: StringName) -> String:
	return _field(key, "body")


## Profile overlay text (draft; confirm the evacuation-area wording with the team).
const PROFILE: Dictionary = {
	"title": "Profile",
	"about_heading": "About You",
	"about": "You are an international student who lives alone in Tokyo.\nYou live in an apartment on the 6th floor of a building with an elevator and stairs.",
	"mission_heading": "Current Mission",
	"area_heading": "Evacuation Area",
	"area": "No evacuation area has been announced yet.\nStay alert for information.",
}

const PROFILE_MISSIONS: Dictionary = {
	&"PREP": "Mission 1: Prepare\nSearch the room for [kw]disaster supplies[/kw] and prepare your [kw]emergency bag[/kw].",
	&"QUAKE": "Protect yourself\n[kw]Take cover[/kw] until the shaking stops.",
	&"MITIGATION": "Mission 2: Evacuate from the Building\nGet ready to leave your apartment, then find a [kw]safe way out[/kw] of the building.",
	&"EVACUATION": "Mission 2: Evacuate from the Building\nLeave the apartment through the [kw]entrance door[/kw].",
}

## The Profile overlay's mission after a time slip, by what is still on (HomeFire). It names what
## to prevent, never how.
const PROFILE_LEAK_MISSIONS: Dictionary = {
	&"ELEVATOR": "Mission 2: Get Out Without the Elevator\nThe [kw]elevator[/kw] stopped between floors. Find [kw]another way out[/kw] of the building.",
	&"BREAKER": "Mission 2+: Prevent the Electrical Leak\nYour apartment [kw]caught fire[/kw] after you left. Do not let it happen again.",
	&"GAS": "Mission 2+: Prevent the Gas Leak\nYour apartment [kw]caught fire[/kw] after you left. Do not let it happen again.",
	&"BOTH": "Mission 2+: Prevent the Electrical and Gas Leaks\nYour apartment [kw]caught fire[/kw] after you left. Do not let it happen again.",
}

const GUIDE_TITLE: String = "How to Play"
const GUIDE_MOUSE_NOTE: String = "Click the game window once to look around with the mouse."


## The Profile overlay's texts, the phase missions and the guide title in the current language.
## PROFILE / PROFILE_MISSIONS / PROFILE_LEAK_MISSIONS / GUIDE_* above are the English tables.
static func profile(field: String) -> String:
	return _table(ScreenTextsJa.PROFILE, PROFILE).get(field, "")


static func profile_mission(phase_key: StringName) -> String:
	return str(_table(ScreenTextsJa.PROFILE_MISSIONS, PROFILE_MISSIONS).get(phase_key, ""))


static func leak_mission(leak_key: StringName) -> String:
	return str(_table(ScreenTextsJa.PROFILE_LEAK_MISSIONS, PROFILE_LEAK_MISSIONS).get(leak_key, ""))


static func guide_title() -> String:
	return ScreenTextsJa.GUIDE_TITLE if GameText.language() == "ja" else GUIDE_TITLE


static func guide_mouse_note() -> String:
	return ScreenTextsJa.GUIDE_MOUSE_NOTE if GameText.language() == "ja" else GUIDE_MOUSE_NOTE


static func _table(ja: Dictionary, en: Dictionary) -> Dictionary:
	if GameText.language() != "ja":
		return en
	var merged: Dictionary = en.duplicate()
	merged.merge(ja, true)
	return merged
