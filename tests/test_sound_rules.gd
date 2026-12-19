extends "res://tests/unit_test_base.gd"
## When the sounds play (SoundRules): city sound outside, heartbeat until the gym, street siren, quake, bag pickup.

const Phase = SoundRules.Phase
const ENTRANCE_Z: float = -11.3


func test_outside_means_street_side_at_ground_level() -> void:
	check(SoundRules.is_outside(Vector3(4.0, -14.85, -25.6), ENTRANCE_Z), "start of the game: outside")
	check(not SoundRules.is_outside(Vector3(4.0, -14.85, -4.7), ENTRANCE_Z), "lobby: inside")
	check(not SoundRules.is_outside(Vector3(-2.0, 0.1, -25.0), ENTRANCE_Z), "the flat is never outside")


func test_city_sound_stops_inside_and_under_the_title() -> void:
	check(SoundRules.city_on(true, false), "outside: city sound")
	check(not SoundRules.city_on(false, false), "inside: no city sound")
	check(not SoundRules.city_on(true, true), "title open: no city sound")


func test_heartbeat_from_the_quake_until_the_gym() -> void:
	check(not SoundRules.heartbeat_on(Phase.PREP, false), "before the quake: none")
	check(SoundRules.heartbeat_on(Phase.QUAKE, false), "quake: yes")
	check(SoundRules.heartbeat_on(Phase.MITIGATION, false), "mitigation: yes")
	check(SoundRules.heartbeat_on(Phase.EVACUATION, false), "evacuating (even outside): yes")
	check(not SoundRules.heartbeat_on(Phase.EVACUATION, true), "gym reached: stops")


func test_street_siren_while_evacuating_outside() -> void:
	check(SoundRules.street_siren_on(Phase.EVACUATION, true, false), "evacuating outside: siren")
	check(SoundRules.street_siren_on(Phase.MITIGATION, true, false), "outside after the quake: siren")
	check(not SoundRules.street_siren_on(Phase.EVACUATION, false, false), "inside: none")
	check(not SoundRules.street_siren_on(Phase.PREP, true, false), "before the quake: none")
	check(not SoundRules.street_siren_on(Phase.EVACUATION, true, true), "gym reached: none")


func test_quake_rumble_only_in_the_quake() -> void:
	check(SoundRules.quake_on(Phase.QUAKE), "quake")
	check(not SoundRules.quake_on(Phase.MITIGATION), "after the quake: none")


func test_pickup_sound_only_when_something_is_taken() -> void:
	check(SoundRules.pickup_happened(false, false, 0, true, false, 0), "took the backpack")
	check(SoundRules.pickup_happened(true, false, 0, true, true, 0), "took an item in hand")
	check(SoundRules.pickup_happened(true, true, 0, true, false, 1), "item stored in the bag")
	check(not SoundRules.pickup_happened(true, true, 1, true, false, 1), "put down: no sound")
	check(not SoundRules.pickup_happened(true, false, 2, true, false, 1), "removed: no sound")
