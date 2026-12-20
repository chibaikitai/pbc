class_name ResponseRecord
extends RefCounted
## Typed record of the response actions in one run, the input to Scoring (#31).
## Result screens fill it from GameState; Scoring never reads GameState, UI text or
## node names. Pure data: no UI or scene dependencies.

enum Route {
	NONE,		# the player never reached the corridor choice
	STAIRS,		# safe route (Game Clear)
	ELEVATOR,	# trapped in the elevator (Game Over)
}

enum Outcome {
	IN_PROGRESS,
	GAME_CLEAR,			# walked into the shelter (the school gym hall, GymShelterGoal)
	GAME_OVER_HAZARD,	# hit by the falling furniture during the quake
	GAME_OVER_ELEVATOR,	# trapped in the elevator
}

var took_cover: bool = false
## Seconds from the start of the quake until the player took cover (faster scores more).
var cover_time: float = 0.0
var gas_shut_off: bool = false
var breaker_shut_off: bool = false
var route: Route = Route.NONE
var outcome: Outcome = Outcome.IN_PROGRESS
## True when the scenario required leaving immediately (fire close, danger), so
## skipping the gas and breaker is the correct choice.
var urgent_evacuation: bool = false
## The player put on the coat from the clothes rack (optional, review text only).
var wore_coat: bool = false
## The player stepped on the broken glass without shoes (once per run, however many steps).
var stepped_on_glass: bool = false
## The player put their shoes back on after the quake.
var wore_shoes: bool = false
## Done at the first try, before any time slip sent the player back: gas, breaker and the
## stairs only score when they were. Default true: a run without a time slip.
var gas_first_try: bool = true
var breaker_first_try: bool = true
var stairs_first_try: bool = true
## Seconds from the start of the quake until the Game Clear (the shelter), time slips included;
## negative: not measured (no time points).
var clear_seconds: float = -1.0


## True if the player got through the quake without being hit by the hazard.
func avoided_hazard() -> bool:
	return outcome != Outcome.GAME_OVER_HAZARD
