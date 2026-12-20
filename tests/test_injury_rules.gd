extends "res://tests/unit_test_base.gd"
## InjuryRules: when the head is hurt after the quake, and the speed penalty.

const GameStateScript = preload("res://autoloads/game_state.gd")
const Phase = GameStateScript.Phase


func test_no_injury_before_or_during_the_quake() -> void:
	check(not InjuryRules.is_head_injured(Phase.PREP, false), "prep: unhurt")
	check(not InjuryRules.is_head_injured(Phase.QUAKE, false), "still shaking: not decided yet")


func test_injured_after_the_quake_without_cover() -> void:
	check(InjuryRules.is_head_injured(Phase.MITIGATION, false), "mitigation, no cover: hurt")
	check(InjuryRules.is_head_injured(Phase.EVACUATION, false), "evacuation, no cover: still hurt")


func test_cover_under_the_desk_prevents_the_injury() -> void:
	check(not InjuryRules.is_head_injured(Phase.MITIGATION, true), "mitigation, took cover: unhurt")
	check(not InjuryRules.is_head_injured(Phase.EVACUATION, true), "evacuation, took cover: unhurt")


func test_speed_factor() -> void:
	check_eq(InjuryRules.speed_factor(false), 1.0, "unhurt: full speed")
	check_eq(InjuryRules.speed_factor(true), 0.6, "hurt: 60 percent")
