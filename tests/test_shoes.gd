extends "res://tests/unit_test_base.gd"
## Shoes off at the genkan, on again after the quake, and the one-time glass cut.

const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _state() -> Node:
	return GameStateScript.new()


func test_shoes_come_off_then_go_on() -> void:
	var state: Node = _state()
	check_eq(state.shoes_off, false, "starts with shoes on")
	state.put_on_shoes()
	check_eq(state.wore_shoes, false, "cannot put on shoes that are not off")
	state.take_off_shoes()
	check_eq(state.shoes_off, true, "shoes off")
	state.put_on_shoes()
	check_eq(state.shoes_off, false, "shoes no longer off")
	check_eq(state.wore_shoes, true, "shoes on again")
	state.take_off_shoes()
	check_eq(state.shoes_off, false, "no second take-off after wearing them again")
	state.free()


func test_glass_cuts_only_without_shoes_and_only_once() -> void:
	var state: Node = _state()
	state.take_off_shoes()
	var changes: Array[int] = [0]
	state.state_changed.connect(func() -> void: changes[0] += 1)
	state.step_on_glass()
	state.step_on_glass()
	check_eq(state.stepped_on_glass, true, "cut without shoes")
	check_eq(changes[0], 1, "state_changed once")
	state.free()
	var shod: Node = _state()
	shod.take_off_shoes()
	shod.put_on_shoes()
	shod.step_on_glass()
	check_eq(shod.stepped_on_glass, false, "shoes protect")
	shod.free()


func test_new_run_resets_shoes_and_glass() -> void:
	var state: Node = _state()
	state.take_off_shoes()
	state.step_on_glass()
	state.reset_run()
	check_eq(state.shoes_off, false, "shoes off cleared")
	check_eq(state.wore_shoes, false, "wore_shoes cleared")
	check_eq(state.stepped_on_glass, false, "glass cut cleared")
	state.free()
