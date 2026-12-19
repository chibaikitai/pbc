class_name GasValveRules
extends RefCounted
## Rules of the gas valve dial puzzle (Screen 15), kept apart from its drawing and input.
## The red line marks ONE target direction (a radius from the dial centre, #67).
## A dial mark counts as aligned only when it points that way, within TOLERANCE radians;
## the opposite direction (180 degrees away) is not accepted.

## Allowed difference, in radians, between a dial mark and the target direction.
const TOLERANCE: float = 0.10


## True if a mark at `angle` points in the target direction `target` (both in radians).
static func is_aligned(angle: float, target: float, tolerance: float = TOLERANCE) -> bool:
	return absf(angle_difference(angle, target)) <= tolerance
