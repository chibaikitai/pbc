extends "res://tests/unit_test_base.gd"
## Scoring and ResponseRecord (#31).

const ALL_TOP: Array = ["water_500ml", "no_cook_food", "power_bank", "portable_toilet", "valuables"]
## Every useful item fits in the expanded bag (97 raw points).
const BEST_BAG: Array = ALL_TOP + ["first_aid", "regular_medication", "clothing", "aluminum_blanket", "raincoat", "heat_pack", "portable_radio", "work_gloves", "toiletries", "toilet_paper", "towel", "whistle", "pen_notebook"]


func test_empty_bag_scores_zero() -> void:
	var result: Scoring.PreparationResult = Scoring.calculate_preparation(ids([]))
	check_eq(result.score, 0, "score")
	check_eq(result.lines.size(), 18, "one 'left out' line per useful item")


func test_known_bags() -> void:
	var top: Scoring.PreparationResult = Scoring.calculate_preparation(ids(ALL_TOP))
	check_eq(top.raw_score, 50, "all top raw")
	check_eq(top.score, 52, "all top scaled")
	check_eq(Scoring.calculate_preparation(ids(["whistle", "first_aid"])).score, 7, "3 + 4 raw, scaled by 97")
	check_eq(Scoring.calculate_preparation(ids(["guitar", "water_2l"])).score, 0, "traps clamp at 0")


func test_duplicates_and_unknown_ids_are_ignored() -> void:
	var result: Scoring.PreparationResult = Scoring.calculate_preparation(ids(["power_bank", "guitar", "power_bank", "bogus"]))
	check_eq(result.raw_score, 5, "10 - 5")
	var packed: Array[String] = []
	for line: Scoring.ScoreLine in result.lines:
		if line.reason_key != Scoring.REASON_MISSED_USEFUL:
			packed.append("%s:%d:%s" % [line.subject, line.points, line.reason_key])
	check_eq(packed, ids(["power_bank:10:packed_useful", "guitar:-5:packed_trap"]), "packed lines")


func test_correct_items_sum_to_100() -> void:
	var total: int = 0
	for item: ItemDefinition in ItemCatalog.all_items():
		if item.priority != ItemDefinition.Priority.TRAP:
			total += Scoring.item_points(item)
	check_eq(total, 97, "sum of correct item points")


func test_best_raw_constant_matches_the_bag() -> void:
	# 0/1 knapsack over the correct items with the bag's capacity.
	var best: Array[int] = []
	best.resize(BagGrid.CAPACITY + 1)
	best.fill(0)
	for item: ItemDefinition in ItemCatalog.all_items():
		if item.priority == ItemDefinition.Priority.TRAP:
			continue
		for cells: int in range(BagGrid.CAPACITY, item.get_area() - 1, -1):
			best[cells] = maxi(best[cells], best[cells - item.get_area()] + Scoring.item_points(item))
	check_eq(best[BagGrid.CAPACITY], Scoring.PREPARATION_BEST_RAW, "PREPARATION_BEST_RAW")


func test_best_bag_fits_and_scores_100() -> void:
	var bag: BagGrid = BagGrid.new()
	var order: Array[String] = ids(BEST_BAG)
	order.sort_custom(_bigger_first)
	for id: String in order:
		var placed: bool = false
		for y: int in BagGrid.ROWS:
			for x: int in BagGrid.COLUMNS:
				for rotated: bool in [false, true]:
					if not placed and bag.place(ItemCatalog.get_item(id), Vector2i(x, y), rotated):
						placed = true
	check_eq(bag.packed_item_ids().size(), BEST_BAG.size(), "every best-bag item fits")
	check_eq(bag.used_cells(), 37, "all useful items occupy 37 cells")
	check_eq(Scoring.calculate_preparation(bag.packed_item_ids()).score, 100, "best bag score")


func _bigger_first(a: String, b: String) -> bool:
	return ItemCatalog.get_item(a).get_area() > ItemCatalog.get_item(b).get_area()


func test_response_scores() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	check_eq(Scoring.calculate_response(record).score, 0, "nothing done")
	record.took_cover = true
	record.gas_shut_off = true
	record.breaker_shut_off = true
	record.route = ResponseRecord.Route.STAIRS
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	record.clear_seconds = 300.0
	check_eq(Scoring.calculate_response(record).score, 100, "everything done, fast")
	record.gas_shut_off = false
	var missed_gas: Scoring.ResponseResult = Scoring.calculate_response(record)
	check_eq(missed_gas.score, 85, "gas missed")
	check_eq(missed_gas.lines[1].reason_key, "review_gas_breaker_missed", "gas reason")
	record.gas_shut_off = true
	record.route = ResponseRecord.Route.ELEVATOR
	var elevator: Scoring.ResponseResult = Scoring.calculate_response(record)
	check_eq(elevator.score, 85, "elevator: no stairs points")
	check_eq(elevator.lines[3].reason_key, "review_elevator_trap", "elevator reason")


func test_cover_points_depend_on_speed() -> void:
	check_eq(Scoring.cover_points(0.0), 30, "instant")
	check_eq(Scoring.cover_points(4.0), 30, "within the fast limit")
	check_eq(Scoring.cover_points(8.0), 20, "halfway")
	check_eq(Scoring.cover_points(12.0), 10, "at the slow limit")
	check_eq(Scoring.cover_points(60.0), 10, "very slow still counts")
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.cover_time = 8.0
	check_eq(Scoring.calculate_response(record).score, 20, "score follows the cover time")
	record.took_cover = false
	check_eq(Scoring.calculate_response(record).score, 0, "no cover, no points")


func test_urgent_evacuation_is_not_penalised() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.route = ResponseRecord.Route.STAIRS
	record.urgent_evacuation = true
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	record.clear_seconds = 300.0
	check_eq(Scoring.calculate_response(record).score, 100, "urgent, skipped gas and breaker")
	record.gas_shut_off = true
	check_eq(Scoring.calculate_response(record).score, 100, "urgent, did the gas anyway")


func test_avoided_hazard() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	check(record.avoided_hazard(), "in progress counts as avoided")
	record.outcome = ResponseRecord.Outcome.GAME_OVER_HAZARD
	check(not record.avoided_hazard(), "hit by the hazard")


func test_final_and_ranks() -> void:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.gas_shut_off = true
	record.breaker_shut_off = true
	record.route = ResponseRecord.Route.STAIRS
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	record.clear_seconds = 300.0
	var final_result: Scoring.FinalResult = Scoring.calculate_final(ids(BEST_BAG), record)
	check_eq(final_result.total, 200, "total")
	check_eq(final_result.rank, "S", "rank")
	check_eq(Scoring.get_rank(180), "S", "180")
	check_eq(Scoring.get_rank(179), "A", "179")
	check_eq(Scoring.get_rank(140), "A", "140")
	check_eq(Scoring.get_rank(139), "B", "139")
	check_eq(Scoring.get_rank(100), "B", "100")
	check_eq(Scoring.get_rank(99), "C", "99")


func _cleared(gas_first: bool = true, breaker_first: bool = true, stairs_first: bool = true, seconds: float = 300.0) -> ResponseRecord:
	var record: ResponseRecord = ResponseRecord.new()
	record.took_cover = true
	record.gas_shut_off = true
	record.breaker_shut_off = true
	record.route = ResponseRecord.Route.STAIRS
	record.outcome = ResponseRecord.Outcome.GAME_CLEAR
	record.gas_first_try = gas_first
	record.breaker_first_try = breaker_first
	record.stairs_first_try = stairs_first
	record.clear_seconds = seconds
	return record


func _points(result: Scoring.ResponseResult, subject: String) -> int:
	for line: Scoring.ScoreLine in result.lines:
		if line.subject == subject:
			return line.points
	return -999


func test_time_points_fall_with_the_clear_time() -> void:
	check_eq(Scoring.time_points(0.0), 25, "instant")
	check_eq(Scoring.time_points(360.0), 25, "at the fast limit")
	check_eq(Scoring.time_points(630.0), 13, "halfway (12.5 rounded)")
	check_eq(Scoring.time_points(900.0), 0, "at the slow limit")
	check_eq(Scoring.time_points(5000.0), 0, "stays 0")


func test_only_the_first_try_scores() -> void:
	var late_gas: Scoring.ResponseResult = Scoring.calculate_response(_cleared(false))
	check_eq(_points(late_gas, "gas"), 0, "gas after a time slip: 0")
	check_eq(late_gas.lines[1].reason_key, Scoring.REASON_LATE_GAS_BREAKER, "it is still shown, as late")
	check_eq(_points(late_gas, "breaker"), 15, "breaker still counts")
	var late_stairs: Scoring.ResponseResult = Scoring.calculate_response(_cleared(true, true, false))
	check_eq(_points(late_stairs, "route"), 0, "stairs after the elevator slip: 0")
	check_eq(Scoring.calculate_response(_cleared()).score, 100, "all at the first try, fast")
	check_eq(Scoring.calculate_response(_cleared(false, false, false)).score, 55, "30 cover + 25 time")


func test_clear_time_only_counts_for_a_game_clear() -> void:
	var over: ResponseRecord = _cleared()
	over.outcome = ResponseRecord.Outcome.GAME_OVER_HAZARD
	check_eq(_points(Scoring.calculate_response(over), "time"), -999, "no time line on a Game Over")
	var unmeasured: ResponseRecord = _cleared(true, true, true, -1.0)
	check_eq(_points(Scoring.calculate_response(unmeasured), "time"), -999, "no time line when not measured")
	check_eq(_points(Scoring.calculate_response(_cleared(true, true, true, 1000.0)), "time"), 0, "slow: line with 0")


func test_response_weights_add_up_to_100() -> void:
	check_eq(Scoring.TOOK_COVER_POINTS + Scoring.STAIRS_POINTS + Scoring.GAS_POINTS + Scoring.BREAKER_POINTS
			+ Scoring.TIME_MAX_POINTS, Scoring.RESPONSE_MAX, "best run is 100")
