class_name ScreenTexts
extends RefCounted
## Central place for player-facing text of full-screen messages.
## Keep gameplay logic out of here; look texts up by key.

const MESSAGES: Dictionary = {
	&"mission1_intro": {
		"title": "Mission 1: Prepare",
		"body": "You live alone in a small apartment in Tokyo.\nSearch the room for disaster supplies and prepare your emergency bag.",
	},
	&"prep_time_up": {
		"title": "Time's Up",
		"body": "Preparation time is over.\nAnything you did not pack stays behind.",
	},
}


static func has_message(key: StringName) -> bool:
	return MESSAGES.has(key)


static func get_title(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("title", ""))


static func get_body(key: StringName) -> String:
	return str(MESSAGES.get(key, {}).get("body", ""))
