class_name BreakerPanel
extends RefCounted
## Rules of the Screen 16 breaker mini-game (#17): a home distribution board with one
## MAIN breaker and four circuit breakers. Turning off the MAIN breaker cuts every circuit
## and solves the puzzle; a circuit breaker only cuts its own room, so the meter still
## reads 100 V and the player gets a hint and tries again. Pure data: no UI, input or
## GameState, so the rules are unit tested (tests/test_breaker_panel.gd).

enum FlipResult {
	SOLVED,			# the MAIN breaker went off: all power is cut
	CIRCUIT_OFF,	# a circuit breaker went off: only that circuit lost power
	CIRCUIT_ON,		# a circuit breaker that was off went back on
	IGNORED,		# already solved, or no such breaker
}

const MAIN: int = 0
## Breaker ids, left to right as on a real Japanese board: the MAIN breaker comes first.
## Display names come from GameText "screen.breaker.lever.<id>".
const BREAKER_IDS: Array[String] = ["main", "lights", "kitchen", "aircon", "outlets"]
## Volts at the meter while the MAIN breaker is on (Japanese homes use 100 V).
const SUPPLY_VOLTS: int = 100
## The selection starts on a circuit breaker, so pressing the flip key at once is not a win.
const START_INDEX: int = 2

var is_on: Array[bool] = []
var selected: int = START_INDEX
var solved: bool = false
## Circuit breakers turned off by mistake in this attempt (for the hint and tests).
var wrong_flips: int = 0


func _init() -> void:
	reset()


## Every breaker on, the selection back at the start: used for start and retry.
func reset() -> void:
	is_on.clear()
	for _id: String in BREAKER_IDS:
		is_on.append(true)
	selected = START_INDEX
	solved = false
	wrong_flips = 0


func breaker_count() -> int:
	return BREAKER_IDS.size()


func breaker_id(index: int) -> String:
	if index < 0 or index >= BREAKER_IDS.size():
		return ""
	return BREAKER_IDS[index]


## Moves the selection left (-1) or right (+1); it stops at either end.
func move_selection(step: int) -> void:
	if solved:
		return
	selected = clampi(selected + step, 0, BREAKER_IDS.size() - 1)


func select(index: int) -> void:
	if solved or index < 0 or index >= BREAKER_IDS.size():
		return
	selected = index


func flip_selected() -> FlipResult:
	return flip(selected)


func flip(index: int) -> FlipResult:
	if solved or index < 0 or index >= BREAKER_IDS.size():
		return FlipResult.IGNORED
	selected = index
	if index == MAIN:
		is_on[MAIN] = false
		solved = true
		return FlipResult.SOLVED
	is_on[index] = not is_on[index]
	if is_on[index]:
		return FlipResult.CIRCUIT_ON
	wrong_flips += 1
	return FlipResult.CIRCUIT_OFF


## True while the circuit at `index` has power (its breaker and the MAIN breaker are on).
func has_power(index: int) -> bool:
	if index < 0 or index >= BREAKER_IDS.size():
		return false
	return is_on[MAIN] and is_on[index]


## What the voltage meter on the board shows.
func meter_volts() -> int:
	return SUPPLY_VOLTS if is_on[MAIN] else 0
