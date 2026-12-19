extends "res://tests/unit_test_base.gd"
## Which things glow red after a time slip (LeakHintRules), and the glow's fade.

const DOOR: StringName = LeakHintRules.TARGET_DOOR
const VALVE: StringName = LeakHintRules.TARGET_VALVE
const BREAKER: StringName = LeakHintRules.TARGET_BREAKER


func test_gas_glows_the_door_then_the_valve() -> void:
	check_eq(LeakHintRules.targets(false, true, false), [DOOR] as Array[StringName], "door shut: door")
	check_eq(LeakHintRules.targets(false, true, true), [VALVE] as Array[StringName], "door open: valve")


func test_breaker_and_both() -> void:
	check_eq(LeakHintRules.targets(true, false, false), [BREAKER] as Array[StringName], "breaker only")
	check_eq(LeakHintRules.targets(false, false, false), [DOOR, BREAKER] as Array[StringName], "both")


func test_what_is_off_stops_glowing() -> void:
	check(LeakHintRules.targets(true, true, false).is_empty(), "all off: nothing")


func test_glow_fades_in_and_out() -> void:
	check_eq(LeakHintRules.alpha_at(0.0), 0.0, "starts clear")
	check_eq(LeakHintRules.alpha_at(LeakHintRules.PULSE_SECONDS), 0.0, "ends clear")
	check(absf(LeakHintRules.alpha_at(LeakHintRules.PULSE_SECONDS * 0.5) - LeakHintRules.PEAK_ALPHA) < 0.001,
			"peak in the middle")
	check(LeakHintRules.PULSE_SECONDS < LeakHintRules.PERIOD, "a glow ends before the next")
