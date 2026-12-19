extends "res://tests/unit_test_base.gd"
## Gas valve dial puzzle (#67): exactly one target direction is accepted.


func test_target_direction_is_aligned() -> void:
	var target: float = deg_to_rad(-60.0)
	check(GasValveRules.is_aligned(target, target), "mark on the target")
	check(GasValveRules.is_aligned(target + 0.09, target), "just inside tolerance (clockwise)")
	check(GasValveRules.is_aligned(target - 0.09, target), "just inside tolerance (counterclockwise)")


func test_outside_tolerance_is_not_aligned() -> void:
	var target: float = 1.0
	check(not GasValveRules.is_aligned(target + 0.12, target), "too far clockwise")
	check(not GasValveRules.is_aligned(target - 0.12, target), "too far counterclockwise")


func test_opposite_direction_is_not_aligned() -> void:
	for target: float in [0.0, 1.0, PI * 0.5, PI, 5.5]:
		check(not GasValveRules.is_aligned(target + PI, target), "opposite end of %s rejected" % target)
		check(not GasValveRules.is_aligned(fposmod(target - PI, TAU), target), "opposite end (wrapped) of %s rejected" % target)


func test_wraps_around_full_turn() -> void:
	check(GasValveRules.is_aligned(TAU - 0.05, 0.05), "359 deg vs 3 deg counts as aligned")
	check(GasValveRules.is_aligned(0.02 + TAU, 0.0), "extra full turn still aligned")
