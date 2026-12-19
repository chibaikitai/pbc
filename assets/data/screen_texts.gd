class_name ScreenTexts
extends RefCounted
## Central place for player-facing text of full-screen messages.
## Keep gameplay logic out of here; look texts up by key.

const MESSAGES: Dictionary = {
	# Mission 1-1 (Game Start): go home. Mission 1-2 has its own screen, a step into the flat.
	&"mission1_intro": {
		"label": "MISSION 1-1",
		"title": "Go Home",
		"body": "You live alone in a small apartment in Tokyo (Room 601, 6F).\nYou are on your way home.",
		"goal": "Go home (Room 601, 6F).",
	},
	# Mission 1-2: opens when the player has walked a step into the flat.
	&"mission1_2_intro": {
		"label": "MISSION 1-2",
		"title": "Prepare for the Earthquake",
		"body": "You are home.\nSearch the room for disaster supplies.\nPrepare your emergency bag.",
		"goal": "Pack your emergency bag.",
	},
	# Screen 13 (#14): the Mission 2 briefing after the fire announcement. Its prompt says
	# "Start" (docs/content/missions.md); Continue opens Screen 14, the evacuation exploration.
	&"mission2_intro": {
		"label": "MISSION 2",
		"title": "Evacuate from the Building",
		"body": "A fire has started near your building.\nIt is not safe to stay here.\nGet ready to leave, and find a safe way out of the building.\nDon't leave anything behind that could start a second disaster.",
		"goal": "Get out of the building.",
		"prompt_key": "screen.start_prompt",
	},
	# Mission 3: opens when the player steps out of the building (Mission 2 done); [M] shows it again.
	&"mission3_intro": {
		"label": "MISSION 3",
		"title": "Evacuate to the Shelter",
		"body": "You are out of the building.\nFollow the evacuation signs to the Sakura Elementary School gym.\nStay safe and keep away from walls and power lines.",
		"goal": "Go to the school gym.",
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
		"body": "The shaking stopped the elevator between floors.\nThe doors will not open.",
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
	# Crouch tutorial (#183): right before the player goes to bed (and the quake starts), on the
	# first run of the session. {crouch} / {interact} become key names (ScreenTexts.with_keys).
	# Only the crouch key closes it (continue_action), so the player presses it once.
	&"crouch_tutorial": {
		"label": "BEFORE YOU SLEEP",
		"title": "If an Earthquake Hits",
		"body": "Get low at once: press and hold [{crouch}] to crouch.\nTake cover under something sturdy, like a desk or a table, if one is near.\nProtect your head and keep away from windows and tall furniture.\nIn bed when it starts? Press [{interact}] to get up first, then crouch.",
		"goal": "Crouch as soon as the shaking starts.",
		"prompt_key": "screen.crouch_prompt",
		"continue_action": &"crouch",
	},
	&"quake_hit": {
		"title": "Minor injury",
		"body": "You were hit by something.\nYou appear to be slightly injured.",
	},
}


static func has_message(key: StringName) -> bool:
	return MESSAGES.has(key)


## GameText key for the prompt line of a message ("[E] Continue" unless it sets its own).
static func get_prompt_key(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("prompt_key", "screen.continue_prompt"))


## Small heading above the title ("MISSION 2"), or "" when the message has none.
static func get_label(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("label", ""))


## The one thing to do, shown in a highlighted box, or "" when the message has none.
static func get_goal(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("goal", ""))


static func get_title(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("title", ""))


## Optional look of a message (label, goal, heading line, title colour/size/outline); empty if it has none.
static func get_style(key: StringName) -> Dictionary:
	var data: Dictionary = MESSAGES.get(key, {})
	var style: Dictionary = {}
	for name: String in ["label", "goal", "heading", "title_color", "title_size", "title_outline"]:
		if data.has(name):
			style[name] = data[name]
	return style


static func get_body(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("body", ""))


## The input action that closes the message ([E] interact unless it sets its own).
static func get_continue_action(key: StringName) -> StringName:
	return StringName(MESSAGES.get(key, {}).get("continue_action", &"interact"))


## Replaces {action} placeholders ({crouch}, {interact}) with the key names from the InputMap,
## so the text follows any rebinding.
static func with_keys(text: String) -> String:
	return text.format({
		"crouch": InputLabels.for_action(&"crouch"),
		"interact": InputLabels.for_action(&"interact"),
	})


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
	&"PREP": "Mission 1: Prepare\nSearch the room for disaster supplies and prepare your emergency bag.",
	&"QUAKE": "Protect yourself\nTake cover until the shaking stops.",
	&"MITIGATION": "Mission 2: Evacuate from the Building\nGet ready to leave your apartment, then find a safe way out of the building.",
	&"EVACUATION": "Mission 2: Evacuate from the Building\nLeave the apartment through the entrance door.",
}

## The Profile overlay's mission after a time slip, by what is still on (HomeFire). It names what
## to prevent, never how.
const PROFILE_LEAK_MISSIONS: Dictionary = {
	&"ELEVATOR": "Mission 2: Get Out Without the Elevator\nThe elevator stopped between floors. Find another way out of the building.",
	&"BREAKER": "Mission 2+: Prevent the Electrical Leak\nYour apartment caught fire after you left. Do not let it happen again.",
	&"GAS": "Mission 2+: Prevent the Gas Leak\nYour apartment caught fire after you left. Do not let it happen again.",
	&"BOTH": "Mission 2+: Prevent the Electrical and Gas Leaks\nYour apartment caught fire after you left. Do not let it happen again.",
}

const GUIDE_TITLE: String = "How to Play"
const GUIDE_MOUSE_NOTE: String = "Click the game window once to look around with the mouse."
