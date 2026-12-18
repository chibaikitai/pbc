extends "res://tests/unit_test_base.gd"
## The school gym doorway ends the run (ShelterGoal). Autoloads are not loaded in
## --script mode, so each test hands the goal its own GameState instance.

const GameStateScript = preload("res://autoloads/game_state.gd")
const ShelterGoalScript: GDScript = preload("res://scripts/world/shelter_goal.gd")

var _completed: int = 0


func _on_completed() -> void:
	_completed += 1


func _setup(phase: int) -> Array:
	var state: Node = GameStateScript.new()
	state.set_phase(phase)
	_completed = 0
	state.evacuation_completed.connect(_on_completed)
	var goal: Area3D = ShelterGoalScript.new()
	goal.set(&"state", state)
	return [state, goal]


func _free(pair: Array) -> void:
	(pair[1] as Node).free()
	(pair[0] as Node).free()


func test_player_after_quake_completes_evacuation_once() -> void:
	var pair: Array = _setup(GameStateScript.Phase.MITIGATION)
	var player: CharacterBody3D = CharacterBody3D.new()
	pair[1].call(&"_on_body_entered", player)
	pair[1].call(&"_on_body_entered", player)
	check_eq(_completed, 1, "evacuation_completed emitted")
	check_eq(pair[0].get(&"current_phase"), GameStateScript.Phase.EVACUATION, "phase")
	player.free()
	_free(pair)


func test_ignored_before_the_quake() -> void:
	var pair: Array = _setup(GameStateScript.Phase.PREP)
	var player: CharacterBody3D = CharacterBody3D.new()
	pair[1].call(&"_on_body_entered", player)
	check_eq(_completed, 0, "evacuation_completed emitted in PREP")
	player.free()
	_free(pair)


func test_ignores_other_bodies() -> void:
	var pair: Array = _setup(GameStateScript.Phase.EVACUATION)
	var box: StaticBody3D = StaticBody3D.new()
	pair[1].call(&"_on_body_entered", box)
	check_eq(_completed, 0, "evacuation_completed emitted for a static body")
	box.free()
	_free(pair)
