class_name GasValveRules
extends RefCounted
## Screen 15 uses accumulated rotation. Positive angles turn clockwise on screen.

const MIN_TURNS: int = 9
const MAX_TURNS: int = 11


static func signed_step(previous_angle: float, next_angle: float) -> float:
	return wrapf(next_angle - previous_angle, -PI, PI)


static func closure_fraction(rotation: float, required_rotation: float) -> float:
	return clampf(rotation / required_rotation, 0.0, 1.0)


static func percent(fraction: float) -> int:
	return 100 if fraction >= 1.0 else floori(clampf(fraction, 0.0, 1.0) * 100.0)
