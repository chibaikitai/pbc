class_name SoundRules
extends RefCounted
## When the game's sounds should play (no nodes, no GameState reads: SoundDirector passes the values
## in). The sounds themselves are built in GameSounds.
##
##   city sound    while the player is outside the building (it stops once they go in)
##   heartbeat     from the quake until the player reaches the gym
##   street siren  while the player evacuates outside, until the gym
##   quake rumble  while the phase is QUAKE
##   bag pickup    when the player takes the backpack or an item, or an item is added to the bag
##   fire siren    with the burning-home view, until the clock runs back

const GameStateScript = preload("res://autoloads/game_state.gd")
const Phase = GameStateScript.Phase

## The ground floor is at about y = -15 (the 6th floor flat is at 0); below this is ground level.
const GROUND_FLOOR_MAX_Y: float = -10.0


## True when `position` is on the street side of the entrance (z below `entrance_z`) at ground level.
static func is_outside(position: Vector3, entrance_z: float) -> bool:
	return position.y < GROUND_FLOOR_MAX_Y and position.z < entrance_z


static func city_on(outside: bool, title_open: bool) -> bool:
	return outside and not title_open


## A dim heartbeat from the quake until the player reaches the gym (`finished`: the run is over).
static func heartbeat_on(phase: int, finished: bool) -> bool:
	if finished:
		return false
	return phase == Phase.QUAKE or phase == Phase.MITIGATION or phase == Phase.EVACUATION


## Fire engine sirens in the streets while the player evacuates outside (after the quake, until the
## gym is reached).
static func street_siren_on(phase: int, outside: bool, finished: bool) -> bool:
	if finished or not outside:
		return false
	return phase == Phase.MITIGATION or phase == Phase.EVACUATION


static func quake_on(phase: int) -> bool:
	return phase == Phase.QUAKE


## True when the bag state changed by taking something: the backpack, an item in the hand, or
## one more item collected.
static func pickup_happened(had_backpack: bool, had_held: bool, had_count: int,
		has_backpack: bool, has_held: bool, count: int) -> bool:
	return (has_backpack and not had_backpack) or (has_held and not had_held) or count > had_count
