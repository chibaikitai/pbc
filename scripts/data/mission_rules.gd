class_name MissionRules
extends RefCounted
## Which mission the player is on, for the mission banner (no UI, no nodes, no GameState reads:
## the level controller passes the values in). The mission shows large at the top centre when it
## starts, then stays at the top left with its current objective (test_room.gd).
##
##   Mission 1 (PREP)          1-1 go home, 1-2 prepare for the earthquake (pack the bag)
##   Mission 2 (MITIGATION)    evacuate from the building: breaker off, gas off, take the bag, down the
##                             stairs, out of the building (it goes on in EVACUATION until then)
##   Mission 3 (EVACUATION)    go to the evacuation shelter (the school gym), from the moment the
##                             player has stepped out of the building
##
## Mission 2+ (after a time slip, while the breaker and/or the gas is still on): "Prevent the
## Electrical Leak", "Prevent the Gas Leak" or both. It takes Mission 2's place until they are off.
##
## No mission while the quake shakes (QUAKE), in PREP once the bag is packed, and in MITIGATION
## until the Mission 2 message screen (Screen 13, after the fire announcement) has been shown.
## After the elevator time slip the mission is "Get Out Without the Elevator" instead (the player
## never saw the fire, so no leak mission).
##
## Text is in GameText ("mission.title.<id>", "mission.objective.<id>").

const GameStateScript = preload("res://autoloads/game_state.gd")

const NONE: String = ""
const ID_1_1: String = "1_1"
const ID_1_2: String = "1_2"
const ID_2: String = "2"
const ID_3: String = "3"
const ID_2_NO_ELEVATOR: String = "2_no_elevator"
const ID_2P_BREAKER: String = "2p_breaker"
const ID_2P_GAS: String = "2p_gas"
const ID_2P_BOTH: String = "2p_both"


## True when Mission 2 is complete (bag packed, gas off, breaker off) in MITIGATION: only then does the
## phase move on to EVACUATION (and Mission 3 can open). The level controller and the emergency
## stairs both use this one rule, so leaving with the gas or the breaker on never skips Mission 2.
static func should_start_evacuation(phase: int, bag_packed: bool, gas_off: bool, breaker_off: bool) -> bool:
	return phase == GameStateScript.Phase.MITIGATION and bag_packed and gas_off and breaker_off


## The mission id for the current state, or NONE.
static func mission_id(phase: int, home_reached: bool, bag_packed: bool,
		mission2_shown: bool, stepped_out: bool, leak_cause: int = HomeFire.Cause.NONE, elevator_slip: bool = false) -> String:
	match phase:
		GameStateScript.Phase.PREP:
			if not home_reached:
				return ID_1_1
			if not bag_packed:
				return ID_1_2
			return NONE
		GameStateScript.Phase.MITIGATION:
			if not mission2_shown:
				return NONE
			if elevator_slip:
				return ID_2_NO_ELEVATOR
			return _leak_id(leak_cause)
		GameStateScript.Phase.EVACUATION:
			if stepped_out:
				return ID_3
			return ID_2 if mission2_shown else NONE
	return NONE


## Mission 2, or Mission 2+ while the time slip's cause is still on (HomeFire.Cause).
static func _leak_id(leak_cause: int) -> String:
	match leak_cause:
		HomeFire.Cause.BREAKER:
			return ID_2P_BREAKER
		HomeFire.Cause.GAS:
			return ID_2P_GAS
		HomeFire.Cause.BOTH:
			return ID_2P_BOTH
	return ID_2


## "Mission 1-1: Go Home" and so on ("" for NONE).
static func title_key(id: String) -> String:
	return "" if id == NONE else "mission.title." + id


## What to do now, under the title ("" for NONE).
static func objective_key(id: String) -> String:
	return "" if id == NONE else "mission.objective." + id


## The full-screen message (ScreenTexts key) that [M] shows again for a mission. Missions 1-1 and
## 1-2 have a screen each (Game Start, and a step into the flat). NONE has no screen.
static func screen_key(id: String) -> StringName:
	match id:
		ID_1_1:
			return &"mission1_intro"
		ID_1_2:
			return &"mission1_2_intro"
		ID_2:
			return &"mission2_intro"
		ID_2_NO_ELEVATOR:
			return &"mission_no_elevator"
		ID_2P_BREAKER:
			return &"mission_prevent_breaker"
		ID_2P_GAS:
			return &"mission_prevent_gas"
		ID_2P_BOTH:
			return &"mission_prevent_both"
		ID_3:
			return &"mission3_intro"
	return &""


## True for the sub-missions of Mission 1 (shown as 1-1, 1-2).
static func is_sub_mission(id: String) -> bool:
	return id == ID_1_1 or id == ID_1_2


## True while the player's belongings (the emergency bag, the coat) should glow so the player
## notices what to take (#189): Mission 2 in every form (2, without the elevator, 2+ leaks).
## Mission 1 and 3 and no mission have no glow. Props that were taken stop glowing on their own.
static func belongings_glow(id: String) -> bool:
	return id == ID_2 or id == ID_2_NO_ELEVATOR or id == ID_2P_BREAKER or id == ID_2P_GAS \
			or id == ID_2P_BOTH
