class_name GasValveRules
extends RefCounted
## Discrete valve movement keeps every randomly chosen closed angle reachable.

const DIAL_COUNT: int = 5
const STEP_DEGREES: float = 10.0
const STEPS_PER_TURN: int = 36
const MIN_STEPS: int = 6
const MAX_STEPS: int = 12
const REOPEN_MIN_INTERVAL: float = 5.0
const REOPEN_MAX_INTERVAL: float = 8.0


static func angle_for_progress(start_angle: float, steps: int) -> float:
	return fposmod(start_angle + deg_to_rad(STEP_DEGREES) * float(steps), TAU)


static func advance(steps: int, direction: int = 1) -> int:
	return posmod(steps + direction, STEPS_PER_TURN)


## Signed shortest distance from the target, in 10-degree steps.
static func distance_from_target(steps: int, target_steps: int) -> int:
	return posmod(steps - target_steps + STEPS_PER_TURN / 2, STEPS_PER_TURN) - STEPS_PER_TURN / 2


## Slip one step away from the target, including when already aligned.
static func reopen(steps: int, target_steps: int) -> int:
	var distance: int = distance_from_target(steps, target_steps)
	return advance(steps, 1 if distance > 0 else -1)


static func alignment_fraction(steps: int, target_steps: int) -> float:
	return 1.0 - float(absi(distance_from_target(steps, target_steps))) / float(STEPS_PER_TURN / 2)


static func gas_fraction(closed_count: int) -> float:
	return 1.0 - float(clampi(closed_count, 0, DIAL_COUNT)) / float(DIAL_COUNT)
