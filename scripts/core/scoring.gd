class_name Scoring
extends RefCounted
## Shared scoring logic for Screen 07 (Preparation Score) and Screen 20 (Final Result).
## Pure functions over recorded run data: never read UI text or node names here,
## and keep presentation in the result screens. See docs/SCORING.md for the table.

# --- Preparation Score (0-100) -------------------------------------------------
# Each distinct packed item adds points by its hidden category; the total is
# capped at 100. Unknown IDs and duplicates add nothing.
const PREP_POINTS_ESSENTIAL: int = 12	# 6 essentials = 72
const PREP_POINTS_USEFUL: int = 4		# 9 useful items = 36
const PREP_POINTS_UNNECESSARY: int = 0	# wastes space, no penalty beyond that
const PREP_MAX: int = 100

# --- Response Score (0-100) ----------------------------------------------------
const RESPONSE_TOOK_COVER: int = 30
const RESPONSE_EVACUATED_BY_STAIRS: int = 40
const RESPONSE_GAS: int = 15
const RESPONSE_BREAKER: int = 15
# Gas/breaker rule: in a normal run, shutting each one off earns its points.
# When the run required urgent evacuation (fire, smoke, collapse risk), skipping
# them is the correct choice and earns the points instead; stopping to do them
# anyway earns 0 for that action.
const RESPONSE_MAX: int = 100

# --- Overall evaluation (Preparation + Response, 0-200) ------------------------
const RANK_S_MIN: int = 180
const RANK_A_MIN: int = 140
const RANK_B_MIN: int = 100
# Anything below RANK_B_MIN is rank "C".


## Response actions recorded during a run. The result screen fills this from
## GameState; this script must not reference the GameState Autoload itself, so it
## also works where autoloads are not loaded (headless test scripts, --import).
class ResponseRecord:
	extends RefCounted
	var took_cover: bool = false
	var gas_shut_off: bool = false
	var breaker_shut_off: bool = false
	var evacuated_by_stairs: bool = false
	## True when the scenario demanded leaving immediately (not tracked in GameState yet).
	var urgent_evacuation: bool = false


## Preparation result for Screen 07. Lists hold item IDs; turn them into text
## with ScoreTexts in the result screen.
class PreparationResult:
	extends RefCounted
	var score: int = 0
	var packed_ids: Array[String] = []
	var missing_essential_ids: Array[String] = []
	var unnecessary_ids: Array[String] = []


## Response result. feedback_keys are ScoreTexts.RESPONSE_FEEDBACK keys.
class ResponseResult:
	extends RefCounted
	var score: int = 0
	var feedback_keys: Array[String] = []


## Final result for Screen 20.
class FinalResult:
	extends RefCounted
	var preparation: PreparationResult
	var response: ResponseResult
	var total: int = 0
	var rank: String = "C"


static func calculate_preparation(item_ids: Array[String]) -> PreparationResult:
	var result: PreparationResult = PreparationResult.new()
	var raw: int = 0
	for id: String in item_ids:
		if result.packed_ids.has(id):
			continue
		var item: ItemDefinition = ItemCatalog.get_item(id)
		if item == null:
			push_warning("Scoring: unknown item ID '%s' ignored." % id)
			continue
		result.packed_ids.append(id)
		match item.category:
			ItemDefinition.Category.ESSENTIAL:
				raw += PREP_POINTS_ESSENTIAL
			ItemDefinition.Category.USEFUL:
				raw += PREP_POINTS_USEFUL
			ItemDefinition.Category.UNNECESSARY:
				raw += PREP_POINTS_UNNECESSARY
				result.unnecessary_ids.append(id)
	for id: String in ItemCatalog.get_ids_in_category(ItemDefinition.Category.ESSENTIAL):
		if not result.packed_ids.has(id):
			result.missing_essential_ids.append(id)
	result.score = mini(raw, PREP_MAX)
	return result


static func calculate_response(record: ResponseRecord) -> ResponseResult:
	var result: ResponseResult = ResponseResult.new()
	var score: int = 0

	if record.took_cover:
		score += RESPONSE_TOOK_COVER
		result.feedback_keys.append("took_cover")
	else:
		result.feedback_keys.append("no_cover")

	if record.urgent_evacuation:
		if record.gas_shut_off or record.breaker_shut_off:
			result.feedback_keys.append("urgent_stopped_for_utilities")
		else:
			result.feedback_keys.append("urgent_skipped_utilities")
		if not record.gas_shut_off:
			score += RESPONSE_GAS
		if not record.breaker_shut_off:
			score += RESPONSE_BREAKER
	else:
		if record.gas_shut_off:
			score += RESPONSE_GAS
			result.feedback_keys.append("gas_done")
		else:
			result.feedback_keys.append("gas_missed")
		if record.breaker_shut_off:
			score += RESPONSE_BREAKER
			result.feedback_keys.append("breaker_done")
		else:
			result.feedback_keys.append("breaker_missed")

	if record.evacuated_by_stairs:
		score += RESPONSE_EVACUATED_BY_STAIRS
		result.feedback_keys.append("evacuated_by_stairs")

	result.score = mini(score, RESPONSE_MAX)
	return result


static func calculate_final(item_ids: Array[String], record: ResponseRecord) -> FinalResult:
	var result: FinalResult = FinalResult.new()
	result.preparation = calculate_preparation(item_ids)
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
