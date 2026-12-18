class_name GameText
extends RefCounted
## Central table of player-facing English text (#33, CLAUDE.md §5).
## Look text up by a stable key: GameText.get_text("objective.prep"), or
## GameText.format("prompt.elevator.call_to", [6]) for text with %s / %d slots.
## A missing key shows "[[key]]" and logs a warning, so missing text is easy to spot.
## A static class, not an autoload: it also works during --import and in unit tests.
##
## Key groups (the first part of each key):
##   objective.*  the objective banner (HUD, layer 1)
##   prompt.*     interaction prompts shown at the crosshair; prompt.<prop>.<state>
##   sign.*       text written on in-world signs and displays (autolock LCD)
##   screen.*     shared text of full-screen and overlay UI
##   notice.*     short messages that appear for a moment at the bottom of the screen
##   debrief.*, edu.*  reserved for result and learning text. For now that text is in
##                ScreenTexts (assets/data/screen_texts.gd) and ScoreTexts (the score
##                screens, #8/#21); it moves here once those PRs are merged.

const MISSING_FORMAT: String = "[[%s]]"

const TEXT: Dictionary[String, String] = {
	# Objective banner
	"objective.prep": "Prepare for an earthquake (pack your bag or explore)",
	"objective.quake_in_cover": "Stay under cover until the shaking stops!",
	"objective.quake_take_cover": "EARTHQUAKE! Protect yourself!",
	# Small hint under it. %s is the crouch key name from InputLabels.
	"objective.quake_crouch_hint": "[%s] Crouch",
	"objective.mitigation": "Shut off gas & breaker, pack your bag, then head to the exit",
	"objective.evacuation": "All safety checks done — evacuate through the exit door!",

	# Shared screen text. %s is a key name from InputLabels.
	"screen.continue_prompt": "[%s] Continue",
	"screen.close_hint": "Press [%s] again to close",
	# The hint bar during exploration: the Profile, Bag and Guide keys.
	"screen.shortcut_bar": "[%s] Profile    [%s] Bag    [%s] Guide",

	# Guide (How to Play) rows: what each key does.
	"screen.guide.move": "Move (forward / left / back / right)",
	"screen.guide.interact": "Interact / Continue",
	"screen.guide.crouch": "Crouch (hold)",
	"screen.guide.profile": "Profile",
	"screen.guide.bag": "Bag",
	"screen.guide.guide": "How to Play",

	# Emergency bag
	"prompt.bag.pack": "[E] Pack Emergency Bag",
	"prompt.bag.repack": "[E] Repack Emergency Bag",

	# Clothes rack jacket
	"prompt.jacket.wear": "[E] Put On Jacket",
	"notice.jacket.worn": "You put on the jacket.",

	# Apartment exit door
	"prompt.door.open": "[E] Open Door",
	"prompt.door.close": "[E] Close Door",
	"prompt.door.evacuate": "[E] Evacuate Apartment",
	"prompt.door.prep_first": "[Door] Complete preparation first",
	"prompt.door.no_exit_quake": "[Door] Take cover! Do not exit during quake",

	# Sliding glass door
	"prompt.sliding_door.open": "[E] Open Sliding Door",
	"prompt.sliding_door.close": "[E] Close Sliding Door",

	# Light switch. %s is the light's name.
	"prompt.switch.turn_on": "[E] Turn On %s",
	"prompt.switch.turn_off": "[E] Turn Off %s",
	"prompt.switch.no_power": "[Switch] No Power",

	# Autolock buttons
	"prompt.autolock.unlock": "[E] Unlock Autolock (Room 601 Key)",
	"prompt.autolock.open_exit": "[E] Open Autolock Door (Exit)",
	"prompt.autolock.door_open": "[Autolock] Door Open",

	# Elevator buttons. %d is a floor number; %s is a floor label.
	"prompt.elevator.seismic_stop": "[Elevator] Seismic Stop Active",
	"prompt.elevator.moving": "[Elevator] Moving... (%dF)",
	"prompt.elevator.open_doors_button": "[E] Open Elevator (< >)",
	"prompt.elevator.close_doors_button": "[E] Close Elevator (> <)",
	"prompt.elevator.current_floor": "[%dF] Current Floor",
	"prompt.elevator.go_to": "[E] Go to %s",
	"prompt.elevator.floor_lobby": "1F (Autolock Lobby)",
	"prompt.elevator.floor_apartment": "%dF (Apartment)",
	"prompt.elevator.open": "[E] Open Elevator",
	"prompt.elevator.close": "[E] Close Elevator",
	"prompt.elevator.call": "[E] Call Elevator",
	"prompt.elevator.call_to": "[E] Call Elevator to %dF",

	# In-world signs
	"sign.autolock.lcd_idle": "AUTOLOCK\nKEY / PIN",
	"sign.autolock.lcd_unlocked": "601 OK\nUNLOCKED",
	"sign.autolock.status_locked": "AUTOLOCK",
	"sign.autolock.status_unlocked": "UNLOCKED",
}


static func has_text(key: String) -> bool:
	return TEXT.has(key)


## The text for a key, or "[[key]]" (and a warning) when the key is missing.
static func get_text(key: String) -> String:
	if not TEXT.has(key):
		push_warning("GameText: missing text key '%s'" % key)
		return MISSING_FORMAT % key
	return TEXT[key]


## The text for a key with its %s / %d slots filled from args.
## A missing key returns "[[key]]" without formatting.
static func format(key: String, args: Array) -> String:
	if not TEXT.has(key):
		return get_text(key)
	return TEXT[key] % args
