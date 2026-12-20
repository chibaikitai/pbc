class_name GameText
extends RefCounted
## Central table of player-facing English text (#33, CLAUDE.md §5).
## Look text up by a stable key: GameText.get_text("objective.pack_bag"), or
## GameText.format("prompt.elevator.call_to", [6]) for text with %s / %d slots.
## A missing key shows "[[key]]" and logs a warning, so missing text is easy to spot.
## Key words that explain a cause or the next action are marked [kw]...[/kw] (KeywordText,
## #185): get_text() / format() return the plain text; get_marked() / format_marked() keep the
## tags for a KeywordLabel (subtitles, mission strip, phone chat).
## A static class, not an autoload: it also works during --import and in unit tests.
##
## Key groups (the first part of each key):
##   objective.*  the objective banner (HUD, layer 1)
##   mission.*    the mission banner (HUD, layer 1): title and objective per mission (MissionRules)
##   prompt.*     interaction prompts shown at the crosshair; prompt.<prop>.<state>
##   sign.*       text written on in-world signs and displays (autolock LCD)
##   screen.*     shared text of full-screen and overlay UI
##   notice.*     short messages that appear for a moment at the bottom of the screen
##   phone.*      the in-game smartphone (Screen 11, #12): app names, app pages, key hints
##   debrief.*, edu.*  reserved for result and learning text. For now that text is in
##                ScreenTexts (assets/data/screen_texts.gd) and ScoreTexts (the score
##                screens, #8/#21); it moves here once those PRs are merged.

const MISSING_FORMAT: String = "[[%s]]"

const TEXT: Dictionary[String, String] = {
	# Objective banner
	# The game starts outside the apartment building: shown (small, top left) until the player
	# walks into their flat.
	"objective.go_home": "Go to your home: Room 601, 6F",
	"objective.pack_bag": "Pack your emergency bag",
	"objective.quake_in_cover": "Stay under cover until the shaking stops!",
	"objective.quake_take_cover": "EARTHQUAKE! Protect yourself!",
	# Small hint under it (in bed only). %s is the key name from InputLabels. Aiming at the desk
	# shows "prompt.desk.hide" in red next to the crosshair instead.
	"objective.quake_leave_bed_hint": "[%s] Get out of bed",
	# Mission banner (large at the top centre when a mission starts, then top left)
	"mission.title.1_1": "Mission 1-1: Go Home",
	"mission.title.1_2": "Mission 1-2: Prepare for the Earthquake",
	"mission.title.2": "Mission 2: Evacuate from the Building",
	"mission.title.3": "Mission 3: Evacuate to the Shelter",
	"mission.title.2_no_elevator": "Mission 2: Get Out Without the Elevator",
	"mission.objective.2_no_elevator": "Get out of the building by the [kw]stairs[/kw]",
	"mission.title.2p_breaker": "Mission 2+: Prevent the Electrical Leak",
	"mission.title.2p_gas": "Mission 2+: Prevent the Gas Leak",
	"mission.title.2p_both": "Mission 2+: Prevent the Electrical and Gas Leaks",
	"mission.objective.2p_breaker": "Prevent the [kw]Electrical Leak[/kw]",
	"mission.objective.2p_gas": "Prevent the [kw]Gas Leak[/kw]",
	"mission.objective.2p_both": "Prevent the [kw]Electrical[/kw] and [kw]Gas Leaks[/kw]",
	"mission.objective.1_1": "Go to your home: Room 601, 6F",
	"mission.objective.1_2": "Pack your [kw]emergency bag[/kw]",
	"mission.objective.2": "[kw]Get out[/kw] of the building",
	"mission.objective.3": "Evacuate to the [kw]Sakura Elementary School gym[/kw]. Follow the [kw]signs[/kw]!",

	# Shared screen text. %s is a key name from InputLabels.
	"screen.continue_prompt": "[%s] Continue",
	"screen.start_prompt": "[%s] Start",
	"screen.goal_heading": "YOUR GOAL",
	"screen.results_prompt": "[%s] See Results",
	"screen.click_suffix": "   (or click)",
	"screen.close_hint": "Press [%s] again to close",
	# The hint bar during exploration: the Profile, Bag, Guide and Phone keys.
	"screen.shortcut_bar": "[%s] Profile    [%s] Bag    [%s] Guide    [%s] Mission    [%s] Phone",
	"screen.shortcut_bar_no_bag": "[%s] Profile    [%s] Guide    [%s] Mission    [%s] Phone",

	# Loading screen: shown after Game Start while the world is drawn for the first time.
	"screen.loading.label": "PLEASE WAIT",
	"screen.loading.title": "Loading...",
	"screen.loading.tip": "Preparing the town. This can take a while the first time.",
	"screen.loading.progress": "%d%%",

	# Title screen (Screen 01, #2). The hints take key names from InputLabels.
	"screen.title.label": "EARTHQUAKE SURVIVAL",
	"screen.title.title": "MOSHIMO",
	"screen.title.subtitle": "Survive a major earthquake in a small Tokyo apartment.",
	"screen.title.start": "Game Start",
	"screen.title.guide": "How to Play Guide",
	"screen.title.choose_hint": "[%s] [%s] Choose     [%s] Select     or click with the mouse",
	"screen.title.guide_back": "[%s] Back to Title",
	# The language button shows the current language; pressing it switches to the other one.
	"screen.title.language": "Language: English",

	# Guide (How to Play) rows: what each key does.
	"screen.guide.move": "Move (forward / left / back / right)",
	"screen.guide.interact": "Interact / Continue",
	"screen.guide.crouch": "Crouch (hold)",
	"screen.guide.profile": "Profile",
	"screen.guide.bag": "Bag",
	"screen.guide.guide": "How to Play",
	"screen.guide.phone": "Phone (arrow keys, Enter, Backspace)",

	# Emergency bag & room pickups
	"prompt.interact.default": "[E] Interact",
	"prompt.bag.pack": "[E] Pack Emergency Bag",
	"prompt.bag.repack": "[E] Repack Emergency Bag",
	"prompt.bag.pickup": "[E] Pick Up Backpack",
	"prompt.pickup.item": "[E] Pick Up %s",
	"notice.pickup.held": "Holding %s - [T] Store in inventory",
	"notice.pickup.need_bag": "Holding %s - find the backpack first",
	"notice.pickup.shelf_need_bag": "Find the backpack, or [E] put the item back",
	"prompt.item.take_out": "[E] Take Out %s",
	"prompt.item.take": "[E] Take %s",
	"prompt.item.put_back": "[E] Put Back %s",
	"prompt.item.use_light_on": "Turn On Light",
	"prompt.item.use_light_off": "Turn Off Light",
	"prompt.item.use_open": "Open",
	"prompt.item.use_close": "Close",
	"prompt.item.use_charge": "Charge Phone",
	"notice.item.holding": "[%s] Put in Bag   [%s] Put Back",
	"notice.item.holding_use": "   [%s] %s",
	"notice.item.bagged": "Put %s in the bag",
	"notice.item.already_bagged": "You already have a %s in the bag",
	"notice.item.one_book_only": "Only one book fits in the bag",
	"notice.bag.added": "%s\nAdded to the bag",
	"notice.item.first_aid_contents": "Inside: adhesive bandages, a bandage roll and antiseptic",
	"notice.item.phone_already_charged": "Your phone is already fully charged",
	"notice.item.phone_charging": "Charging your phone in the bag. It will be done in 5 minutes.",
	"notice.item.phone_charged": "Your phone is fully charged (100%)",

	# Bed
	"prompt.bed.wake": "[E] Get Up",

	# Clothes rack coat
	"prompt.coat.wear": "[E] Put On Coat",
	"notice.coat.worn": "You put on the coat.",

	# Shoes (taken off at the genkan, put on again after the quake) and broken glass
	"prompt.shoes.wear": "[E] Put On Shoes",
	"notice.shoes.off": "You took off your shoes.",
	"notice.shoes.on": "You put on your shoes.",
	"notice.glass.cut": "You stepped on broken glass! Put your shoes on first.",

	# Apartment exit door
	"prompt.door.open": "[E] Open Door",
	"prompt.door.close": "[E] Close Door",
	"prompt.door.evacuate": "[E] Evacuate Apartment",
	"prompt.door.prep_first": "[Door] Complete preparation first",
	"prompt.door.no_exit_quake": "[Door] Take cover! Do not exit during quake",
	"prompt.door.not_ready": "[Door] You are not ready to evacuate yet",
	# Emergency stairs (Screen 19, #20).
	"prompt.stairs.open": "[E] Open Emergency Stairs Door",
	"prompt.stairs.close": "[E] Close Emergency Stairs Door",
	"prompt.stairs.hint_crouch": "Stay low on the stairs! Press [%s] to go down.",
	"prompt.stairs.keep_low": "Keep low... hold the handrail.",
	"prompt.stairs.descending": "Going down. Stay low.",
	"prompt.stairs.floor": "%dF",
	"prompt.stairs.arrived": "You are on the ground floor. Head outside calmly.",

	# Sliding drawers, cabinets and kitchen appliances
	"prompt.drawer.open": "[E] Open Drawer",
	"prompt.drawer.close": "[E] Close Drawer",
	"prompt.cabinet.open": "[E] Open Cabinet",
	"prompt.cabinet.close": "[E] Close Cabinet",
	"prompt.freezer.open": "[E] Open Freezer",
	"prompt.freezer.close": "[E] Close Freezer",
	"prompt.fridge.open": "[E] Open Fridge",
	"prompt.fridge.close": "[E] Close Fridge",
	"prompt.microwave.open": "[E] Open Microwave",
	"prompt.microwave.close": "[E] Close Microwave",
	"prompt.microwave.start": "[E] Start Microwave",
	"prompt.microwave.stop": "[E] Stop Microwave",
	"prompt.microwave.stop_remaining": "%s (%d s)",
	"prompt.microwave.door_open": "[Close the door first]",
	"prompt.faucet.turn_on": "[E] Turn On Water",
	"prompt.faucet.turn_off": "[E] Turn Off Water",
	"prompt.stove.ignite": "[E] Ignite Burner",
	"prompt.stove.extinguish": "[E] Turn Off Burner",
	"prompt.stove.no_gas": "[Gas is shut off]",

	# Sliding glass door
	"prompt.sliding_door.open": "[E] Open Sliding Door",
	"prompt.sliding_door.close": "[E] Close Sliding Door",

	# Light switch. %s is the light's name.
	"prompt.switch.turn_on": "[E] Turn On %s",
	"prompt.switch.turn_off": "[E] Turn Off %s",
	"prompt.switch.no_power": "[Switch] No Power",
	"prompt.microwave.no_power": "[Microwave] No Power",

	# Gas valve (Screen 15) and main breaker (Screen 16): they can be shut off once the
	# shaking has stopped, and they stay off for the rest of the run.
	"prompt.gas.shut_off": "[E] Close Gas Valve",
	# Looking into the cabinet under the stove: aiming at the valve, then the view in front of it.
	"prompt.gas.inspect": "[E] Inspect inside",
	"prompt.gas.view_wait": "[E] Close it when an earthquake happens",
	"prompt.gas.view_close": "[E] Close the gas valve",
	"prompt.gas.step_back": "[E] Step back",
	# Hiding under the study desk instead of crouching.
	"prompt.desk.hide": "[E] Hide under the desk",
	"prompt.gas.done": "[Gas Valve] Closed",
	"prompt.gas.after_quake": "[Gas Valve] Close it after an earthquake",
	"prompt.breaker.shut_off": "[E] Turn Off Main Breaker",
	"prompt.breaker.done": "[Main Breaker] Off",
	"prompt.breaker.after_quake": "[Main Breaker] Turn it off after an earthquake",

	# Bag packing screen (Screen 06, #7)
	"screen.bag.title": "PACK YOUR EMERGENCY BAG",
	"screen.bag.instruction": "Drag items into or around the bag. Click to select or remove. R rotates. B closes.",
	"screen.bag.inventory_title": "INVENTORY - COLLECTED ITEMS",
	"screen.bag.finish": "FINISH PREPARATION",
	"screen.bag.ready_to_sleep": "READY TO SLEEP",
	"screen.bag.confirm_question": "Are you sure?",
	"screen.bag.confirm_hint": "Finish packing and go on? You cannot change the bag after this.",
	"screen.bag.confirm_yes": "Yes [E]",
	"screen.bag.confirm_no": "No [Esc]",
	"screen.bag.finished": "PREPARATION FINISHED",
	"screen.bag.locked_status": "The bag is packed. You cannot change it now.",
	"screen.bag.rotated_yes": "yes",
	"screen.bag.rotated_no": "no",
	"screen.bag.status_rotated": "Rotated: %s. Select a cell.",
	"screen.bag.status_selected": "Selected %s. Select a cell; press R to rotate.",
	"screen.bag.status_packed_next": "Item packed. Select another item.",
	"screen.bag.status_packed": "Item packed.",
	"screen.bag.status_moved": "Item moved.",
	"screen.bag.status_no_fit": "That item does not fit there. Try another cell or rotate it.",
	"screen.bag.tooltip": "%s (%d x %d)",
	"screen.bag.cell_count": "BACKPACK  %d / %d CELLS",

	# Shared mini-game completion & gas valve mini-game (Screen 15, #16)
	"screen.minigame.completed": "MISSION COMPLETED",
	"screen.gas.title": "GAS VALVE CONTROL",
	"screen.gas.intro.title": "HOW TO CLOSE THE GAS VALVE",
	"screen.gas.intro.goal": "Turn the valve clockwise until it is 100% closed.",
	"screen.gas.intro.step_1_title": "1  GRAB",
	"screen.gas.intro.step_1_body": "Press and hold the left mouse button on the wheel.",
	"screen.gas.intro.step_2_title": "2  TURN CLOCKWISE",
	"screen.gas.intro.step_2_body": "Follow the arrow and make several full turns.",
	"screen.gas.intro.step_3_title": "3  CLOSE",
	"screen.gas.intro.step_3_body": "At 100%, the wheel turns green and the gas stops.",
	"screen.gas.intro.demo_label": "WATCH HOW IT WORKS",
	"screen.gas.intro.start": "START",
	"screen.gas.intro.start_hint": "ENTER or click",
	"screen.gas.instruction_1": "Click and drag the wheel clockwise. Keep turning until it reaches 100%.",
	"screen.gas.instruction_2": "You can release and grab the wheel again to keep turning.",
	"screen.gas.back": "ESC  BACK",
	"screen.gas.completed_sub": "Gas valve closed",
	"screen.gas.flow_label": "GAS FLOW",
	"screen.gas.closed_state": "CLOSED",
	"screen.gas.drag_hint": "TURN CLOCKWISE",
	"screen.gas.rotate_guide": "Rotate!!!",

	# Breaker switchboard mini-game (Screen 16, #17). %s is a key name, %d is volts.
	"screen.breaker.title": "TURN OFF THE BREAKER",
	"screen.breaker.intro.title": "HOW TO TURN OFF THE BREAKER",
	"screen.breaker.intro.goal": "Cut every live line to the apartment. Each flip uses some power.",
	"screen.breaker.intro.step_1_title": "1  FOLLOW",
	"screen.breaker.intro.step_1_body": "Glowing lines carry power from the FEED to the APARTMENT.",
	"screen.breaker.intro.step_2_title": "2  FLIP",
	"screen.breaker.intro.step_2_body": "Click a switch to turn it OFF. Each flip uses power from the bar.",
	"screen.breaker.intro.step_3_title": "3  CUT ALL",
	"screen.breaker.intro.step_3_body": "No live line left means power off. Sparking switches are broken: cut around them.",
	"screen.breaker.intro.demo_label": "WATCH HOW IT WORKS",
	"screen.breaker.intro.demo_live": "POWER REACHES THE APARTMENT",
	"screen.breaker.intro.demo_still": "STILL POWERED - CUT THE OTHER ROUTE TOO",
	"screen.breaker.intro.start": "START",
	"screen.breaker.intro.start_hint": "ENTER or click",
	"screen.breaker.instruction": "Cut every live line to the apartment before the power comes back. Each flip uses power from the bar.",
	"screen.breaker.keys": "[Arrows] Move\n[%s] Flip (or click)\n[Esc] Back",
	"screen.breaker.feed_label": "FEED",
	"screen.breaker.apartment_label": "APARTMENT",
	"screen.breaker.bar_label": "POWER",
	"screen.breaker.meter_value": "%d V",
	"screen.breaker.on": "ON",
	"screen.breaker.off": "OFF",
	"screen.breaker.hint_start": "The glowing lines carry power from the FEED to the APARTMENT. Flip switches OFF to cut them.",
	"screen.breaker.hint_cut": "That line is dead, but power still reaches the apartment.",
	"screen.breaker.hint_restored": "Switch back ON. Power can flow through it again.",
	"screen.breaker.hint_arced": "Sparks! That switch is broken. Cut around it.",
	"screen.breaker.hint_burnt": "That switch is burnt out and cannot be cut. Cut around it.",
	"screen.breaker.hint_tripped": "Out of power: the circuit tripped and every switch reset.",
	"screen.breaker.success_title": "POWER OFF",
	"screen.breaker.success_body": "You cut the power to the apartment. When the power comes back after an earthquake, damaged wires and fallen heaters can start fires. Always turn off the main breaker before you leave.",
	"screen.breaker.completed_sub": "Breaker shut off",

	# Autolock buttons
	"prompt.autolock.unlock": "[E] Unlock Autolock (Room 601 Key)",
	"prompt.autolock.open_exit": "[E] Open Autolock Door (Exit)",
	"prompt.autolock.door_open": "[Autolock] Door Open",
	"prompt.item.put_in_bag": "[T] Put in Bag",

	# Elevator buttons. %d is a floor number; %s is a floor label.
	"prompt.elevator.seismic_stop": "[Elevator] Seismic Stop Active",
	"prompt.elevator.stopped": "[Elevator] Stopped. The doors will not open.",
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

	# Smartphone (Screen 11, #12). App names on the home screen.
	"phone.app.alerts": "Alerts",
	"phone.app.shindo": "Shindo",
	"phone.app.flashlight": "Flashlight",
	"phone.app.controls": "Controls",
	"phone.app.clips": "Clips",
	"phone.app.map": "Map",
	"phone.app.chat": "Chat App",
	# Chat App: the friend's messages (the first arrive in the lobby on the way home).
	"phone.chat.contact": "Yuki",
	"phone.chat.empty": "No messages yet.",
	"phone.chat.typing": "%s is typing...",
	"phone.chat.banner_label": "Chat App",
	"phone.chat.banner_title": "New message from %s",
	"phone.chat.msg_1": "Hey! Are you home yet?",
	"phone.chat.msg_2": "There have been a lot of earthquakes lately, so please be careful.",
	"phone.chat.msg_3": "Just in case, [kw]pack a bag[/kw] with the things you need, so you can evacuate quickly!",
	# Alerts app: the earthquake alert (docs/content/smartphone_alert.md, verbatim).
	"phone.alert.title": "EARTHQUAKE INFORMATION",
	"phone.alert.line_occurred": "An earthquake has occurred.",
	# The alert card: what happened, where and how big, the maximum intensity big, the tsunami
	# status, and what to do now.
	"phone.alert.location_label": "Location",
	"phone.alert.location_value": "Tokyo",
	"phone.alert.magnitude_label": "Magnitude",
	"phone.alert.magnitude_value": "5.8",
	"phone.alert.intensity_caption": "Maximum Seismic Intensity",
	"phone.alert.intensity_value": "5+",
	"phone.alert.tsunami_label": "Tsunami",
	"phone.alert.tsunami_value": "No tsunami warning has been issued.",
	"phone.alert.advice_1": "Check your surroundings.",
	"phone.alert.advice_2": "Be prepared for aftershocks.",
	# The small banner shown while the phone vibrates, before the Alerts app opens.
	"phone.alert.banner_label": "Emergency alert",
	# Before the earthquake (no alert received yet).
	"phone.alert.none_title": "No alerts",
	"phone.alert.none_body": "There are no emergency alerts right now. Earthquake alerts will appear here.",
	# Shindo app
	"phone.shindo.title": "What 5 Upper means",
	"phone.shindo.badge": "5 Upper",
	"phone.shindo.title_general": "The shindo scale",
	"phone.shindo.none": "No earthquake has been reported in your area.",
	"phone.shindo.scale_caption": "Shindo scale 0 - 7",
	"phone.shindo.scale": "Japan measures shaking with a scale from 0 to 7, called shindo.",
	"phone.shindo.move": "At 5 Upper, many people find it hard to move without holding onto something.",
	"phone.shindo.falls": "Things fall from shelves, and furniture that is not fixed may fall over.",
	# Flashlight app
	"phone.flashlight.on": "ON",
	"phone.flashlight.off": "OFF",
	"phone.flashlight.state_on": "The light is on",
	"phone.flashlight.state_off": "The light is off",
	# Controls app: what each phone key does.
	"phone.controls.take_out": "Take out the phone",
	"phone.controls.move": "Move the selection / scroll",
	"phone.controls.open": "Open an app / switch / like a clip",
	"phone.controls.back": "Back / put the phone away",
	# Key hints at the bottom of the phone. %s is a key name from InputLabels.
	"phone.hint.open": "[%s] Open",
	"phone.hint.back": "[%s] Back",
	"phone.hint.toggle": "[%s] Switch",
	"phone.hint.close": "[%s] Close",
	"phone.hint.like": "[%s] Like",
	"phone.hint.next": "[%s] Next",
	"phone.hint.zoom": "[%s/%s] Zoom",
	# Clips app (a made-up short-video feed; creators and numbers are not real).
	"phone.clips.tab_following": "Following",
	"phone.clips.tab_for_you": "For You",
	"phone.clips.handle": "@%s",
	"phone.clips.live": "LIVE",
	"phone.clips.ramen.user": "noodle.nomad",
	"phone.clips.ramen.caption": "3 a.m. ramen hits different. Tonkotsu, extra garlic, zero regrets. #ramen #tokyonights",
	"phone.clips.ramen.music": "Rainy Window - lofi beats",
	"phone.clips.bag.user": "prepared.pia",
	"phone.clips.bag.caption": "Packed my emergency bag in 10 minutes: water, light, radio, snacks, first aid. Do yours this weekend! #bousai #gobag",
	"phone.clips.bag.music": "Ready Set Go - original sound",
	"phone.clips.cat.user": "mochi.the.cat",
	"phone.clips.cat.caption": "We bought him a 20,000 yen cat tower. He chose the box. #catsofjapan",
	"phone.clips.cat.music": "Box Life - mochi.the.cat",
	"phone.clips.dance.user": "rina.moves",
	"phone.clips.dance.caption": "Learning the new dance in my tiny 1K. Sorry, downstairs neighbours. #dance #1Klife",
	"phone.clips.dance.music": "Neon Steps - Kirari",
	"phone.clips.shelf.user": "diy.daichi",
	"phone.clips.shelf.caption": "POV: you finally strapped your bookshelf to the wall. 5 minutes, 800 yen, way less worry. #DIY #earthquakeprep",
	"phone.clips.shelf.music": "Tighten Up - original sound",
	"phone.clips.onigiri.user": "snack.ranker",
	"phone.clips.onigiri.caption": "Ranking every onigiri at the konbini. Tuna mayo is still number one. Fight me. #konbini",
	"phone.clips.onigiri.music": "Snack Attack - 8-bit mix",
	"phone.clips.skyline.user": "city.lights",
	"phone.clips.skyline.caption": "Golden hour from the 6th floor balcony. Never gets old. #tokyosunset",
	"phone.clips.skyline.music": "Afterglow - Hana Strings",
	"phone.clips.drill.user": "safety.sensei",
	"phone.clips.drill.caption": "Earthquake drill at work today: Drop, Cover, Hold On. Stay away from windows! #drill #staysafe",
	"phone.clips.drill.music": "Calm Voice - safety.sensei",
	"phone.clips.quake.user": "tokyo.now",
	"phone.clips.quake.caption": "Did everyone just feel that?? Stuff fell off my shelves. Check the official alerts and stay safe. #earthquake",
	"phone.clips.quake.music": "original sound - tokyo.now",

	# Nearby fire noticed (Screen 12, #13): shown after the view turns to the window and the
	# red glow has started (docs/content/fire_announcement.md).
	"screen.fire_notice": "It looks like there is a [kw]fire nearby[/kw]...",
	# The player's own apartment burns (seen from the street after leaving with the gas or the
	# breaker still on). The causes are hints, never instructions (HomeFire).
	"screen.home_fire.seen": "A room on the 6th floor is on fire. That is [kw]your apartment[/kw]!",
	"screen.home_fire.breaker": "It seems an [kw]electrical leak[/kw] started the fire.",
	"screen.home_fire.gas": "It seems [kw]leaking gas[/kw] started the fire.",
	"screen.home_fire.both": "It seems an [kw]electrical leak[/kw] and a [kw]gas leak[/kw] started the fire.",
	# The elevator stopped between floors after the quake (time slip, like the apartment fire).
	"screen.elevator_slip": "You should never take the [kw]elevator[/kw] after an earthquake.",
	# The player's own words after the preparation (Mission 1): a hint to go to bed, not an order.
	"screen.sleepy": "(Yawn) I'm getting really [kw]sleepy[/kw].",
	# The old lady's opening scene (Game Start, before Screen 03): she jokes about an earthquake.
	"screen.grandma.name": "Old Lady",
	"screen.grandma.line_1": "Moshimo... what if an [kw]earthquake[/kw] came soon...?",
	"screen.grandma.line_2": "Hahaha! I'm just joking, son.",
	"screen.grandma.line_3": "Take care.",
}


## The languages the game has: code -> name written in that language.
const LANGUAGES: Dictionary[String, String] = {"en": "English", "ja": "日本語"}
const DEFAULT_LANGUAGE: String = "en"
const SETTINGS_PATH: String = "user://settings.cfg"
## The BIZ UDPGothic font (cut down by docs/tools/make_ja_font.py) that draws Japanese (SIL OFL, assets/fonts/BIZUDPGothic-OFL.txt).
const JA_FONT: Font = preload("res://assets/fonts/BIZUDPGothic-subset.ttf")

## The language of every text lookup. Read from the saved setting on first use; unit tests set it
## with set_language(code, false), which never touches the disk.
static var _language: String = ""
## ThemeDB's own fallback font, kept so switching back to English restores it.
static var _plain_font: Font = null


static func language() -> String:
	if _language == "":
		_language = _load_language()
		_apply_font()
	return _language


## Switches the language. save writes it to user://settings.cfg so the next run starts in it.
## Labels set once in _ready() keep their old text: the title screen reloads the scene after a switch.
static func set_language(code: String, save: bool = true) -> void:
	if not LANGUAGES.has(code):
		push_warning("GameText: unknown language '%s'" % code)
		return
	_language = code
	_apply_font()
	if save:
		var config := ConfigFile.new()
		config.load(SETTINGS_PATH)
		config.set_value("game", "language", code)
		config.save(SETTINGS_PATH)


## The other language of a two-language game: what the title screen's button switches to.
static func next_language() -> String:
	var codes: Array = LANGUAGES.keys()
	return codes[(codes.find(language()) + 1) % codes.size()]


## Japanese text needs a Japanese font: it becomes the theme's default font and ThemeDB's fallback
## (Label3D, text without a theme). English keeps the engine's own font.
static func _apply_font() -> void:
	if _plain_font == null:
		_plain_font = ThemeDB.fallback_font
	var font: Font = JA_FONT if _language == "ja" else null
	ThemeDB.get_default_theme().default_font = font
	ThemeDB.fallback_font = font if font != null else _plain_font


static func _load_language() -> String:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var code: String = str(config.get_value("game", "language", DEFAULT_LANGUAGE))
		if LANGUAGES.has(code):
			return code
	return DEFAULT_LANGUAGE


## The table text of a key in the current language, or the English text when the language has
## none for it. "" when the key does not exist at all.
static func _lookup(key: String) -> String:
	if language() == "ja" and GameTextJa.TEXT.has(key):
		return GameTextJa.TEXT[key]
	return TEXT.get(key, "")


static func has_text(key: String) -> bool:
	return TEXT.has(key)


## The text for a key without key-word tags, or "[[key]]" (and a warning) when the key is missing.
static func get_text(key: String) -> String:
	return KeywordText.strip(get_marked(key))


## The text for a key with its [kw] key-word tags, for a KeywordLabel.
static func get_marked(key: String) -> String:
	if not TEXT.has(key):
		push_warning("GameText: missing text key '%s'" % key)
		return MISSING_FORMAT % key
	return _lookup(key)


## The text for a key with its %s / %d slots filled from args (no key-word tags).
## A missing key returns "[[key]]" without formatting.
static func format(key: String, args: Array) -> String:
	return KeywordText.strip(format_marked(key, args))


## Like format(), but keeps the [kw] key-word tags.
static func format_marked(key: String, args: Array) -> String:
	if not TEXT.has(key):
		return get_marked(key)
	return _lookup(key) % args
