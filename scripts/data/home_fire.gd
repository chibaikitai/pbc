class_name HomeFire
extends RefCounted
## The time slip rules (no UI, no nodes). When the player steps out of the building after the
## quake with the gas valve or the breaker still on, they see their own apartment burn. The text
## only hints at the cause ("an electrical leak"), it never tells the player what to do; the
## mission shown after the time slip names what to prevent. Keep the text keys in GameText
## ("screen.home_fire.*") and ScreenTexts ("mission_prevent_*").

enum Cause {
	## Nothing is left on: no fire, the evacuation goes on.
	NONE,
	## The breaker is still on (an electrical leak starts the fire).
	BREAKER,
	## The gas valve is still open (a gas leak starts the fire).
	GAS,
	## Both are still on.
	BOTH,
}


## What burns the apartment, from what the player has done.
static func cause_for(gas_off: bool, breaker_off: bool) -> Cause:
	if not gas_off and not breaker_off:
		return Cause.BOTH
	if not breaker_off:
		return Cause.BREAKER
	if not gas_off:
		return Cause.GAS
	return Cause.NONE


## What is still on after the last time slip. Only the apartment fire makes the player prevent a
## leak; after the elevator slip (the player never saw the fire) the cause is NONE.
static func leak_cause_after_slip(time_slips: int, by_elevator: bool, gas_off: bool,
		breaker_off: bool) -> Cause:
	if time_slips <= 0 or by_elevator:
		return Cause.NONE
	return cause_for(gas_off, breaker_off)


## GameText keys shown one after another at the bottom of the screen while the fire burns.
static func notice_keys(cause: Cause) -> Array[String]:
	var keys: Array[String] = []
	if cause == Cause.NONE:
		return keys
	keys.append("screen.home_fire.seen")
	match cause:
		Cause.BREAKER:
			keys.append("screen.home_fire.breaker")
		Cause.GAS:
			keys.append("screen.home_fire.gas")
		Cause.BOTH:
			keys.append("screen.home_fire.both")
	return keys


## The Profile overlay's mission after a time slip: the key in ScreenTexts.PROFILE_LEAK_MISSIONS
## for what is still on, or &"" (no time slip yet, or nothing left on: the normal mission).
static func profile_mission_key(time_slips: int, gas_off: bool, breaker_off: bool,
		by_elevator: bool = false) -> StringName:
	if time_slips <= 0:
		return &""
	if by_elevator:
		return &"ELEVATOR"
	match leak_cause_after_slip(time_slips, by_elevator, gas_off, breaker_off):
		Cause.BREAKER:
			return &"BREAKER"
		Cause.GAS:
			return &"GAS"
		Cause.BOTH:
			return &"BOTH"
	return &""


## The ScreenTexts message shown in the room after the time slip, or &"" for no fire.
static func mission_key(cause: Cause) -> StringName:
	match cause:
		Cause.BREAKER:
			return &"mission_prevent_breaker"
		Cause.GAS:
			return &"mission_prevent_gas"
		Cause.BOTH:
			return &"mission_prevent_both"
	return &""
