class_name Scoring
extends RefCounted
## Shared scoring for Screen 07 (Preparation Score) and Screen 20 (Final Result), #31.
## Pure functions over data: packed item IDs + ItemCatalog, and a ResponseRecord.
## Never reads GameState, UI text or node names. Results are a breakdown of lines
## (points + reason key) so the result screens can explain every point.
## Reason keys are the text keys in docs/content/ (item_feedback.md, education_review.md).
##
## ============================ WEIGHTS & RULES ===============================
## Values from the team item list (docs/ITEMS.md). Agreed by the team, including
## the trap penalty of -5 per item.
##
## Preparation Score (0-100):
##   Each distinct packed item adds points by its hidden priority:
##     TOP_PRIORITY    +10 each (5 items = 50)
##     SEMI_ESSENTIAL  +4 each, except pen_notebook and heat_pack +3
##                     (13 items = 50)
##     TRAP            -5 each (TRAP_PENALTY, team decision)
##   Unknown and duplicate IDs score nothing.
##   All 18 useful items fill the 40-cell bag exactly and total 100 raw points.
##   The score is scaled to 0..100; update PREPARATION_BEST_RAW if sizes or
##   points change (a test checks it against the bag).
##
## Response Score (0-100):
##     Took cover during the quake            +30 down to +10, by how fast (see below)
##     Evacuated by the stairs, first try     +15
##     Shut off the gas, first try            +15
##     Turned off the breaker, first try      +15
##     Time to Game Clear                     +25 down to 0 (see below)
##     Put the shoes back on after the quake  +5  (SHOES_POINTS)
##     Stepped on the broken glass            -5  (GLASS_PENALTY)
##   First try: the game cannot be cleared with the gas or breaker on or by the elevator, so
##   doing them is not what scores: doing them BEFORE a time slip sent the player back is. If a
##   time slip was needed the action still shows on the result screen, with 0 points
##   (record.gas_first_try, breaker_first_try, stairs_first_try).
##   Clear time (Game Clear only): measured from the start of the quake until the player walks
##   into the shelter (not from the start of the run). TIME_MAX_POINTS (25) up to
##   TIME_FAST_SECONDS (6 min), a straight line down to 0 at TIME_SLOW_SECONDS (15 min). It
##   includes the time the time slips took, so slips cost time too. Not measured or no Game
##   Clear: no line, 0.
##   Glass and shoes (the mirror falls in the quake and glass lies on the floor): stepping on the
##   glass without shoes costs GLASS_PENALTY once; further steps cost nothing more (one flag, no
##   count). Shoes on = never hurt, so no penalty. Putting the shoes on after the quake gives
##   SHOES_POINTS. The Response Score is still clamped to 0..100.
##   Cover timing (team decision): the quake lasts until the player protects themselves,
##   so the faster the better. Cover within COVER_FAST_SECONDS (4 s) gives the full
##   TOOK_COVER_POINTS (30); it falls in a straight line to COVER_MIN_POINTS (10) at
##   COVER_SLOW_SECONDS (12 s) and stays there after that. No cover at all gives 0.
##   Urgent rule: when the record says urgent_evacuation (fire close, danger),
##   leaving immediately is correct, so the gas and breaker points are given
##   whether or not the player did them: skipping them is never penalised.
##   Team decision: the nearby-fire scenario is NOT urgent (the player should
##   shut off the gas and breaker, then leave), so GameState.urgent_evacuation
##   stays false there.
##   Coat (optional): putting on the coat from the clothes rack gives no points;
##   it only adds the review_coat_on line to the review.
##   Game Over by the elevator earns no stairs points; Game Over by the hazard
##   ends the run before the gas, breaker and stairs.
##
## Overall (Preparation + Response, 0-200): S >= 180, A >= 140, B >= 100, else C.
## ============================================================================

const TOP_PRIORITY_POINTS: int = 10
const SEMI_ESSENTIAL_POINTS: int = 4
## Semi-essential items worth 3 instead of 4 (team item list).
const SEMI_ESSENTIAL_LOW_POINTS: Dictionary[String, int] = {
	"pen_notebook": 3,
	"heat_pack": 3,
}
const TRAP_PENALTY: int = 5
const PREPARATION_MAX: int = 100
## Highest raw total any bag that fits in 5 x 8 can reach.
const PREPARATION_BEST_RAW: int = 100

const TOOK_COVER_POINTS: int = 30
const COVER_MIN_POINTS: int = 10
const COVER_FAST_SECONDS: float = 4.0
const COVER_SLOW_SECONDS: float = 12.0
const STAIRS_POINTS: int = 15
const GAS_POINTS: int = 15
const BREAKER_POINTS: int = 15
const TIME_MAX_POINTS: int = 25
const TIME_FAST_SECONDS: float = 360.0
const TIME_SLOW_SECONDS: float = 900.0
const SHOES_POINTS: int = 5
const GLASS_PENALTY: int = 5
const RESPONSE_MAX: int = 100

const RANK_S_MIN: int = 180
const RANK_A_MIN: int = 140
const RANK_B_MIN: int = 100

## Reason keys for item lines. The item's own text is "item_feedback.<item_id>".
const REASON_PACKED_USEFUL: String = "packed_useful"
const REASON_MISSED_USEFUL: String = "missed_useful"
const REASON_PACKED_TRAP: String = "packed_trap"
## Review keys of the actions done only after a time slip (0 points).
const REASON_LATE_GAS_BREAKER: String = "review_late_gas_breaker"
const REASON_LATE_STAIRS: String = "review_late_stairs"


## One explained line of a score. For items, `subject` is the item ID; for actions,
## it is the action name. `reason_key` is a docs/content text key or a REASON_* key.
class ScoreLine:
	extends RefCounted
	var subject: String = ""
	var points: int = 0
	var reason_key: String = ""

	func _init(p_subject: String, p_points: int, p_reason_key: String) -> void:
		subject = p_subject
		points = p_points
		reason_key = p_reason_key


class PreparationResult:
	extends RefCounted
	## Scaled 0-100 score to show the player.
	var score: int = 0
	## Unscaled sum of the line points.
	var raw_score: int = 0
	## Every packed item, then every useful item left out (0 points, for feedback).
	var lines: Array[ScoreLine] = []


class ResponseResult:
	extends RefCounted
	var score: int = 0
	var lines: Array[ScoreLine] = []


class FinalResult:
	extends RefCounted
	var preparation: PreparationResult
	var response: ResponseResult
	var total: int = 0
	var rank: String = "C"


## Points an item adds (or removes) when packed.
static func item_points(item: ItemDefinition) -> int:
	match item.priority:
		ItemDefinition.Priority.TOP_PRIORITY:
			return TOP_PRIORITY_POINTS
		ItemDefinition.Priority.SEMI_ESSENTIAL:
			return SEMI_ESSENTIAL_LOW_POINTS.get(item.id, SEMI_ESSENTIAL_POINTS)
		_:
			return -TRAP_PENALTY


static func calculate_preparation(packed_ids: Array[String]) -> PreparationResult:
	var result: PreparationResult = PreparationResult.new()
	var counted: Dictionary[String, bool] = {}
	var raw: int = 0
	for id: String in packed_ids:
		if counted.has(id) or not ItemCatalog.has_item(id):
			continue
		counted[id] = true
		var item: ItemDefinition = ItemCatalog.get_item(id)
		var points: int = item_points(item)
		raw += points
		var reason: String = REASON_PACKED_TRAP if item.priority == ItemDefinition.Priority.TRAP else REASON_PACKED_USEFUL
		result.lines.append(ScoreLine.new(id, points, reason))
	for item: ItemDefinition in ItemCatalog.all_items():
		if item.priority != ItemDefinition.Priority.TRAP and not counted.has(item.id):
			result.lines.append(ScoreLine.new(item.id, 0, REASON_MISSED_USEFUL))
	result.raw_score = raw
	result.score = clampi(roundi(raw * float(PREPARATION_MAX) / PREPARATION_BEST_RAW), 0, PREPARATION_MAX)
	return result


## Points for taking cover `seconds` after the quake started (the earlier the better).
static func cover_points(seconds: float) -> int:
	if seconds <= COVER_FAST_SECONDS:
		return TOOK_COVER_POINTS
	if seconds >= COVER_SLOW_SECONDS:
		return COVER_MIN_POINTS
	var t: float = (seconds - COVER_FAST_SECONDS) / (COVER_SLOW_SECONDS - COVER_FAST_SECONDS)
	return roundi(lerpf(float(TOOK_COVER_POINTS), float(COVER_MIN_POINTS), t))


## Points for clearing the game `seconds` after the start (the faster the better).
static func time_points(seconds: float) -> int:
	if seconds <= TIME_FAST_SECONDS:
		return TIME_MAX_POINTS
	if seconds >= TIME_SLOW_SECONDS:
		return 0
	var t: float = (seconds - TIME_FAST_SECONDS) / (TIME_SLOW_SECONDS - TIME_FAST_SECONDS)
	return roundi(lerpf(float(TIME_MAX_POINTS), 0.0, t))


static func calculate_response(record: ResponseRecord) -> ResponseResult:
	var result: ResponseResult = ResponseResult.new()
	var lines: Array[ScoreLine] = result.lines

	if record.took_cover:
		lines.append(ScoreLine.new("took_cover", cover_points(record.cover_time), "review_cover_done"))
	else:
		lines.append(ScoreLine.new("took_cover", 0, "review_cover_missed"))

	if record.urgent_evacuation:
		lines.append(ScoreLine.new("gas", GAS_POINTS, "review_urgent"))
		lines.append(ScoreLine.new("breaker", BREAKER_POINTS, "review_urgent"))
	else:
		var both_done: bool = record.gas_shut_off and record.breaker_shut_off
		var reason: String = "review_gas_breaker_done" if both_done else "review_gas_breaker_missed"
		lines.append(ScoreLine.new("gas", GAS_POINTS if record.gas_shut_off and record.gas_first_try else 0,
				_first_try_reason(reason, record.gas_shut_off, record.gas_first_try)))
		lines.append(ScoreLine.new("breaker", BREAKER_POINTS if record.breaker_shut_off and record.breaker_first_try else 0,
				_first_try_reason(reason, record.breaker_shut_off, record.breaker_first_try)))

	match record.route:
		ResponseRecord.Route.STAIRS:
			if record.stairs_first_try:
				lines.append(ScoreLine.new("route", STAIRS_POINTS, "review_stairs_done"))
			else:
				lines.append(ScoreLine.new("route", 0, REASON_LATE_STAIRS))
		ResponseRecord.Route.ELEVATOR:
			lines.append(ScoreLine.new("route", 0, "review_elevator_trap"))
		_:
			lines.append(ScoreLine.new("route", 0, ""))

	if record.wore_coat:
		lines.append(ScoreLine.new("coat", 0, "review_coat_on"))

	if record.wore_shoes:
		lines.append(ScoreLine.new("shoes", SHOES_POINTS, "review_shoes_on"))
	if record.stepped_on_glass:
		lines.append(ScoreLine.new("glass", -GLASS_PENALTY, "review_glass_cut"))

	if record.outcome == ResponseRecord.Outcome.GAME_CLEAR and record.clear_seconds >= 0.0:
		lines.append(ScoreLine.new("time", time_points(record.clear_seconds), "review_time"))

	var total: int = 0
	for line: ScoreLine in lines:
		total += line.points
	result.score = clampi(total, 0, RESPONSE_MAX)
	return result


## The review text key of a gas or breaker line: done late (after a time slip) has its own.
static func _first_try_reason(reason: String, done: bool, first_try: bool) -> String:
	return REASON_LATE_GAS_BREAKER if done and not first_try else reason


static func calculate_final(packed_ids: Array[String], record: ResponseRecord) -> FinalResult:
	var result: FinalResult = FinalResult.new()
	result.preparation = calculate_preparation(packed_ids)
	result.response = calculate_response(record)
	result.total = result.preparation.score + result.response.score
	result.rank = get_rank(result.total)
	return result


static func get_rank(total: int) -> String:
	if total >= RANK_S_MIN:
		return "S"
	if total >= RANK_A_MIN:
		return "A"
	if total >= RANK_B_MIN:
		return "B"
	return "C"
