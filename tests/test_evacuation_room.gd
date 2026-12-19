extends "res://tests/unit_test_base.gd"
## Screen 14 evacuation room (#15): the gas valve and breaker prompts exist for every
## state, and GameState records each shut-off once.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")

var _state_changes: int = 0


func _on_state_changed() -> void:
	_state_changes += 1


func test_shut_off_prompts_exist() -> void:
	# ToggleInteractable builds the key from its target_flag and state.
	for flag: String in ["gas", "breaker"]:
		for state: String in ["shut_off", "done", "after_quake"]:
			var key: String = "prompt.%s.%s" % [flag, state]
			check(GameText.has_text(key), "missing %s" % key)
	check(GameText.get_text("prompt.gas.shut_off").begins_with("[E]"), "gas prompt is an action")
	check(GameText.get_text("prompt.breaker.shut_off").begins_with("[E]"), "breaker prompt is an action")
	check(not GameText.get_text("prompt.breaker.done").begins_with("[E]"), "done is not an action")


func test_gas_and_breaker_recorded_once() -> void:
	var state: Node = GameStateScript.new()
	_state_changes = 0
	state.connect(&"state_changed", _on_state_changed)
	state.set_gas_shut_off(true)
	state.set_gas_shut_off(true)
	state.set_breaker_shut_off(true)
	state.set_breaker_shut_off(true)
	check_eq(_state_changes, 2, "one change per action")
	var record: ResponseRecord = state.get_response_record()
	check(record.gas_shut_off and record.breaker_shut_off, "both in the response record")
	var result: Scoring.FinalResult = Scoring.calculate_final([] as Array[String], record)
	check(result.total >= Scoring.GAS_POINTS + Scoring.BREAKER_POINTS, "both scored")
	state.free()
