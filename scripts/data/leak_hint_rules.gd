class_name LeakHintRules
extends RefCounted
## After a time slip the player may still not find what they left on. These rules say which
## things glow red now and how often (no UI, no nodes, no GameState reads: ScreenFlow passes the
## values in). Only the target ids are decided here; HintPulse nodes carry the ids.
##
##   gas still on, stove cabinet door shut  -> "door" (the gas valve is behind it)
##   gas still on, door open                -> "valve"
##   breaker still on                       -> "breaker"
## It runs in Mission 2 (the first run) and again after a time slip. A thing that is off stops
## glowing for good.

const TARGET_DOOR: StringName = &"door"
const TARGET_VALVE: StringName = &"valve"
const TARGET_BREAKER: StringName = &"breaker"

## Seconds from continuing the mission to the first glow, then between two glows.
const FIRST_DELAY: float = 4.0
## Mission 2 on the first run: the player gets this long to find it alone before the first glow.
const MISSION2_FIRST_DELAY: float = 20.0
const PERIOD: float = 8.0
## Seconds one glow lasts (fade in, hold, fade out).
const PULSE_SECONDS: float = 2.5
## Peak opacity of the red overlay (0..1): strong enough to notice, still shows the object.
const PEAK_ALPHA: float = 0.55


## The target ids that should glow now.
static func targets(gas_off: bool, breaker_off: bool, door_open: bool) -> Array[StringName]:
	var ids: Array[StringName] = []
	if not gas_off:
		ids.append(TARGET_VALVE if door_open else TARGET_DOOR)
	if not breaker_off:
		ids.append(TARGET_BREAKER)
	return ids


## Overlay opacity at `t` seconds into a glow: a smooth rise to PEAK_ALPHA and back to 0.
static func alpha_at(t: float) -> float:
	if t <= 0.0 or t >= PULSE_SECONDS:
		return 0.0
	return PEAK_ALPHA * sin(PI * t / PULSE_SECONDS)
