class_name GasValveRules
extends RefCounted
## Pure rules of the gas valve mini-game (Screen 15, #16): three concentric dials that the player
## grabs with the mouse and spins (angles in radians, 0 = pointing right, clockwise on screen).
## A dial is closed when it is let go within CLOSE_TOLERANCE_DEG of its hidden target angle.

const DIAL_COUNT: int = 3
## A dial counts as closed (100%) when it is within this many degrees of its target.
const CLOSE_TOLERANCE_DEG: float = 5.0
## The random target is at least this far (degrees) from where the dial starts.
const MIN_TRAVEL_DEG: float = 60.0
## Ring radii as a fraction of the valve radius (outer .. inner) and the half-width of the band
## the mouse can grab a ring in.
const RING_RADIUS_FRACTIONS: Array[float] = [0.80, 0.54, 0.28]
const RING_GRAB_HALF_WIDTH: float = 0.12


## Signed shortest turn (radians, -PI .. PI) from `target` to `angle`.
static func angle_error(angle: float, target: float) -> float:
	return wrapf(angle - target, -PI, PI)


static func is_closed(angle: float, target: float) -> bool:
	return absf(angle_error(angle, target)) <= deg_to_rad(CLOSE_TOLERANCE_DEG)


## 0 .. 1: exactly 1.0 (100%) inside the tolerance, falling to 0.0 when the dial points away.
static func alignment_fraction(angle: float, target: float) -> float:
	var tolerance: float = deg_to_rad(CLOSE_TOLERANCE_DEG)
	var off: float = maxf(0.0, absf(angle_error(angle, target)) - tolerance)
	return 1.0 - off / (PI - tolerance)


static func percent(angle: float, target: float) -> int:
	return roundi(alignment_fraction(angle, target) * 100.0)


## A target angle for a dial that starts at `start`: at least MIN_TRAVEL_DEG away, either way.
## `roll` and `side` are random numbers in 0 .. 1 (so tests can choose them).
static func target_for(start: float, roll: float, side: float) -> float:
	var travel: float = lerpf(deg_to_rad(MIN_TRAVEL_DEG), TAU - deg_to_rad(MIN_TRAVEL_DEG), roll)
	return fposmod(start + travel * (1.0 if side >= 0.5 else -1.0), TAU)


static func gas_fraction(closed_count: int) -> float:
	return 1.0 - float(clampi(closed_count, 0, DIAL_COUNT)) / float(DIAL_COUNT)


static func ring_radius(index: int, valve_radius: float) -> float:
	return valve_radius * RING_RADIUS_FRACTIONS[index]


## The dial whose ring is under a point `distance` from the valve centre, or -1.
static func ring_at(distance: float, valve_radius: float) -> int:
	var best: int = -1
	var best_gap: float = RING_GRAB_HALF_WIDTH * valve_radius
	for i: int in DIAL_COUNT:
		var gap: float = absf(distance - ring_radius(i, valve_radius))
		if gap <= best_gap:
			best = i
			best_gap = gap
	return best
