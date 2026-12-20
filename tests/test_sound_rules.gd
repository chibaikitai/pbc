extends "res://tests/unit_test_base.gd"
## When the sounds play (SoundRules): heartbeat, post-quake sirens, quake rumble, and bag pickup.

const Phase = SoundRules.Phase
const ENTRANCE_Z: float = -11.3


func test_outside_means_street_side_at_ground_level() -> void:
	check(SoundRules.is_outside(Vector3(4.0, -14.85, -25.6), ENTRANCE_Z), "start of the game: outside")
	check(not SoundRules.is_outside(Vector3(4.0, -14.85, -4.7), ENTRANCE_Z), "lobby: inside")
	check(not SoundRules.is_outside(Vector3(-2.0, 0.1, -25.0), ENTRANCE_Z), "the flat is never outside")


func test_heartbeat_from_the_quake_until_the_gym() -> void:
	check(not SoundRules.heartbeat_on(Phase.PREP, false), "before the quake: none")
	check(SoundRules.heartbeat_on(Phase.QUAKE, false), "quake: yes")
	check(SoundRules.heartbeat_on(Phase.MITIGATION, false), "mitigation: yes")
	check(SoundRules.heartbeat_on(Phase.EVACUATION, false), "evacuating (even outside): yes")
	check(not SoundRules.heartbeat_on(Phase.EVACUATION, true), "gym reached: stops")


func test_sirens_only_after_the_quake_and_before_the_gym() -> void:
	check(not SoundRules.sirens_on(Phase.PREP, false), "preparation is quiet")
	check(not SoundRules.sirens_on(Phase.QUAKE, false), "no emergency vehicles while shaking")
	check(SoundRules.sirens_on(Phase.MITIGATION, false), "audible inside the apartment after the quake")
	check(SoundRules.sirens_on(Phase.EVACUATION, false), "audible during evacuation")
	check(not SoundRules.sirens_on(Phase.EVACUATION, true), "gym reached: sirens stop")


func test_quake_rumble_only_in_the_quake() -> void:
	check(SoundRules.quake_on(Phase.QUAKE), "quake")
	check(not SoundRules.quake_on(Phase.MITIGATION), "after the quake: none")


func test_pickup_sound_only_when_something_is_taken() -> void:
	check(SoundRules.pickup_happened(false, false, 0, true, false, 0), "took the backpack")
	check(SoundRules.pickup_happened(true, false, 0, true, true, 0), "took an item in hand")
	check(SoundRules.pickup_happened(true, true, 0, true, false, 1), "item stored in the bag")
	check(not SoundRules.pickup_happened(true, true, 1, true, false, 1), "put down: no sound")
	check(not SoundRules.pickup_happened(true, false, 2, true, false, 1), "removed: no sound")
