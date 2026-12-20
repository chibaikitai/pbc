class_name InjuryRules
extends RefCounted
## Head injury after the earthquake (desk cover, #71): something falls on the head.
##
## The player is hurt when the shaking has ended (MITIGATION or EVACUATION) and they did not take
## cover under the desk (`GameState.took_cover_in_quake` is false). The injury lasts for the rest
## of the run, through time slips (they keep the cover flag), until a new run resets it.
## While hurt the player walks and crouches at `INJURED_SPEED_FACTOR` speed and the screen has a
## red border (InjuryVignette). No GameState field: the state is derived from existing run data.
##
## Usage: var hurt: bool = InjuryRules.is_head_injured(GameState.current_phase, GameState.took_cover_in_quake)

const GameStateScript = preload("res://autoloads/game_state.gd")

## Speed multiplier for walking and crouching while the head is hurt (dizzy).
const INJURED_SPEED_FACTOR: float = 0.6


static func is_head_injured(phase: int, took_cover: bool) -> bool:
	var after_quake: bool = phase == GameStateScript.Phase.MITIGATION or phase == GameStateScript.Phase.EVACUATION
	return after_quake and not took_cover


## Speed multiplier for the player: 1.0 when unhurt, INJURED_SPEED_FACTOR when hurt.
static func speed_factor(injured: bool) -> float:
	return INJURED_SPEED_FACTOR if injured else 1.0
