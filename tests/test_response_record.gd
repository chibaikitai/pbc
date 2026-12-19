extends "res://tests/unit_test_base.gd"
## ResponseRecord: typed defaults and the hazard check.


func test_defaults() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	check(not record.took_cover, "took_cover starts false")
	check_eq(record.cover_time, 0.0, "cover_time starts at 0")
	check(not record.gas_shut_off, "gas starts on")
	check(not record.breaker_shut_off, "breaker starts on")
	check_eq(record.route, ResponseRecord.Route.NONE, "route starts NONE")
	check_eq(record.outcome, ResponseRecord.Outcome.IN_PROGRESS, "outcome starts IN_PROGRESS")
	check(not record.urgent_evacuation, "urgent_evacuation starts false")
	check(not record.wore_coat, "wore_coat starts false")


func test_avoided_hazard_only_false_on_hazard_game_over() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	check(record.avoided_hazard(), "in progress avoided the hazard")
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	check(record.avoided_hazard(), "game clear avoided the hazard")
	record.outcome = ResponseRecord.Outcome.GAME_OVER_ELEVATOR
	check(record.avoided_hazard(), "elevator game over is not a hazard hit")
	record.outcome = ResponseRecord.Outcome.GAME_OVER_HAZARD
	check(not record.avoided_hazard(), "hazard game over did not avoid the hazard")
