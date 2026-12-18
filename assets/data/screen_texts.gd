class_name ScreenTexts
extends RefCounted
## Central place for player-facing text of full-screen messages.
## Keep gameplay logic out of here; look texts up by key.

const MESSAGES: Dictionary = {
	&"mission1_intro": {
		"title": "Mission 1: Prepare",
		"body": "You live alone in a small apartment in Tokyo.\nSearch the room for disaster supplies and prepare your emergency bag.",
	},
	# Screen 10 (#11): the result of the quake. Which one shows depends on whether the
	# player took cover (ScreenFlow._message_key).
	&"quake_avoided": {
		"title": "Well done",
		"body": "You appear to be uninjured.",
	},
	&"quake_hit": {
		"title": "Minor injury",
		"body": "You were hit by something.\nYou appear to be slightly injured.",
	},
}


static func has_message(key: StringName) -> bool:
	return MESSAGES.has(key)


static func get_title(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("title", ""))


static func get_body(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("body", ""))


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
	&"MITIGATION": "Mission 2: Prepare to Evacuate\nShut off the gas and the breaker if it is safe, then get ready to leave.",
	&"EVACUATION": "Mission 2: Prepare to Evacuate\nLeave the apartment through the entrance door.",
}

const GUIDE_TITLE: String = "How to Play"
const GUIDE_MOUSE_NOTE: String = "Click the game window once to look around with the mouse."
