extends Node
## Global `GameState` Autoload: owns the four-phase mission loop (`PREP` -> `QUAKE` ->
## `MITIGATION` -> `EVACUATION`), run-wide safety flags, packed item IDs, and `ResponseRecord`
## snapshots for scoring.

# Enum that defines the current phase of the mission
enum Phase {
	PREP,		# pre-earhquake exploration
	QUAKE,		# camera shake, cover under table, etc (earthquake)
	MITIGATION,	# pack emergency kit, turn off gas, breaker, something else?
	EVACUATION	# run out the exit door, go outside, maybe to the evacuation site
}
signal evacuation_completed
signal phase_changed(new_phase: Phase)
signal state_changed

var bag_packed: bool = false
var breaker_shut_off: bool = false
var current_phase: Phase = Phase.PREP
var gas_shut_off: bool = false
var packed_items: Array[String] = []
var took_cover_in_quake: bool = false
## Seconds from the start of the quake until the player protected themselves (scoring).
var quake_cover_time: float = 0.0
## Response actions for scoring (#31). Enums live in ResponseRecord so Scoring and
## GameState share them.
var evacuation_route: ResponseRecord.Route = ResponseRecord.Route.NONE
var run_outcome: ResponseRecord.Outcome = ResponseRecord.Outcome.IN_PROGRESS
## True only in a scenario where leaving immediately is correct (skip gas/breaker).
## The nearby-fire scenario is NOT urgent: the player should do the gas and breaker.
var urgent_evacuation: bool = false
## True once the player has taken the coat from the clothes rack and put it on.
## Optional: it adds a line to the final review and gives no points.
var wore_coat: bool = false
## True once the player took off their shoes at the genkan (walking into the flat) and put them
## back on after the quake. `shoes_off` is the in-between state. `wore_shoes` scores (Scoring).
var shoes_off: bool = false
var wore_shoes: bool = false
## True once the player stepped on the broken glass without shoes on (one-time, no count:
## the penalty is the same however many times). Scores (Scoring).
var stepped_on_glass: bool = false
## How many times the player was sent back in time after seeing their own apartment burn
## (left the building with the gas or the breaker still on) or in the elevator.
var time_slips: int = 0
## Scoring (#31): each stays true until a time slip sends the player back while it was not
## done yet: the fire slip clears gas_first_try / breaker_first_try for what was still on, the
## elevator slip clears stairs_first_try. Gas, breaker and stairs only score at the first try.
var gas_first_try: bool = true
var breaker_first_try: bool = true
var stairs_first_try: bool = true


func reset_run() -> void:
	current_phase = Phase.PREP
	bag_packed = false
	gas_shut_off = false
	breaker_shut_off = false
	took_cover_in_quake = false
	quake_cover_time = 0.0
	packed_items = []
	evacuation_route = ResponseRecord.Route.NONE
	run_outcome = ResponseRecord.Outcome.IN_PROGRESS
	urgent_evacuation = false
	wore_coat = false
	shoes_off = false
	wore_shoes = false
	stepped_on_glass = false
	time_slips = 0
	gas_first_try = true
	breaker_first_try = true
	stairs_first_try = true
	phase_changed.emit(current_phase)
	state_changed.emit()

func set_phase(new_phase: Phase) -> void:
	if current_phase == new_phase:
		return
	current_phase = new_phase
	phase_changed.emit(current_phase)
	state_changed.emit()

## The gas valve mini-game (Screen 15) calls this on success. A repeat does nothing, so the
## response action is recorded once.
func set_gas_shut_off(value: bool) -> void:
	if gas_shut_off == value:
		return
	gas_shut_off = value
	state_changed.emit()


## The breaker mini-game (Screen 16) calls this on success. A repeat does nothing, so the
## response action is recorded once.
func set_breaker_shut_off(value: bool) -> void:
	if breaker_shut_off == value:
		return
	breaker_shut_off = value
	state_changed.emit()


func set_took_cover_in_quake(value: bool) -> void:
	if took_cover_in_quake == value:
		return
	took_cover_in_quake = value
	state_changed.emit()


## The player protected themselves `seconds` after the quake started. Only the first counts.
func record_quake_cover(seconds: float) -> void:
	if took_cover_in_quake:
		return
	took_cover_in_quake = true
	quake_cover_time = maxf(seconds, 0.0)
	state_changed.emit()


func complete_bag_packing(items: Array[String]) -> void:
	# Copy, so the caller's array and this run's data never share storage.
	packed_items = items.duplicate()
	bag_packed = true
	state_changed.emit()


func complete_evacuation() -> void:
	evacuation_completed.emit()
	state_changed.emit()


## The time slip: the player saw the apartment burn and is back in the room after the quake.
## Every record of what the player did (bag, gas, breaker, coat, cover) stays; only the way out is
## undone, so the stairs can be taken again.
func rewind_to_mitigation(by_elevator: bool = false) -> void:
	time_slips += 1
	if by_elevator:
		stairs_first_try = false
	else:
		# The fire: whatever was still on was not done at the first try.
		gas_first_try = gas_first_try and gas_shut_off
		breaker_first_try = breaker_first_try and breaker_shut_off
	evacuation_route = ResponseRecord.Route.NONE
	set_phase(Phase.MITIGATION)
	state_changed.emit()


## Records the corridor choice. Only the first choice of a run counts.
func choose_evacuation_route(route: ResponseRecord.Route) -> void:
	if evacuation_route != ResponseRecord.Route.NONE or route == ResponseRecord.Route.NONE:
		return
	evacuation_route = route
	state_changed.emit()


## Ends the run once: only an IN_PROGRESS run can end, so a finished run cannot continue.
func end_run(outcome: ResponseRecord.Outcome) -> void:
	if run_outcome != ResponseRecord.Outcome.IN_PROGRESS or outcome == ResponseRecord.Outcome.IN_PROGRESS:
		return
	run_outcome = outcome
	state_changed.emit()


func set_urgent_evacuation(value: bool) -> void:
	if urgent_evacuation == value:
		return
	urgent_evacuation = value
	state_changed.emit()


## The player takes the coat from the clothes rack and puts it on.
func put_on_coat() -> void:
	if wore_coat:
		return
	wore_coat = true
	state_changed.emit()


## The player walks into the flat and takes off their shoes at the genkan.
func take_off_shoes() -> void:
	if shoes_off or wore_shoes:
		return
	shoes_off = true
	state_changed.emit()


## After the quake the player puts the shoes on again at the genkan.
func put_on_shoes() -> void:
	if not shoes_off:
		return
	shoes_off = false
	wore_shoes = true
	state_changed.emit()


## The player stepped on broken glass. Counts once per run, and not with shoes on.
func step_on_glass() -> void:
	if stepped_on_glass or not shoes_off:
		return
	stepped_on_glass = true
	state_changed.emit()


## A typed snapshot of this run's response actions, for Scoring.
func get_response_record() -> ResponseRecord:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = took_cover_in_quake
	record.cover_time = quake_cover_time
	record.gas_shut_off = gas_shut_off
	record.breaker_shut_off = breaker_shut_off
	record.route = evacuation_route
	record.outcome = run_outcome
	record.urgent_evacuation = urgent_evacuation
	record.wore_coat = wore_coat
	record.stepped_on_glass = stepped_on_glass
	record.wore_shoes = wore_shoes
	record.gas_first_try = gas_first_try
	record.breaker_first_try = breaker_first_try
	record.stairs_first_try = stairs_first_try
	return record
