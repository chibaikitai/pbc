extends "res://tests/unit_test_base.gd"

const Puzzle = preload("res://scenes/ui/gas_valve_puzzle.tscn")


func _make() -> Control:
	var puzzle: Control = Puzzle.instantiate() as Control
	puzzle.set_anchors_preset(Control.PRESET_TOP_LEFT)
	puzzle.size = Vector2(1152, 648)
	(Engine.get_main_loop() as SceneTree).root.add_child(puzzle)
	if not puzzle.is_node_ready():
		puzzle.get_node("Intro").notification(Node.NOTIFICATION_READY)
		puzzle.notification(Node.NOTIFICATION_READY)
	puzzle.start_puzzle(true)
	return puzzle


func _on_wheel(puzzle: Control, angle: float) -> Vector2:
	return puzzle.valve_center() + Vector2.from_angle(angle) * puzzle.valve_radius() * 0.8


func test_angle_wrap_and_percent() -> void:
	check(is_equal_approx(GasValveRules.signed_step(PI - 0.1, -PI + 0.1), 0.2), "clockwise across the angle seam")
	check(is_equal_approx(GasValveRules.signed_step(-PI + 0.1, PI - 0.1), -0.2), "counterclockwise across the seam")
	check_eq(GasValveRules.percent(0.999), 99, "100% is reserved for full closure")
	check_eq(GasValveRules.percent(1.0), 100, "full closure")
	check_eq(GasValveRules.closure_fraction(TAU, TAU * 4.0), 0.25, "one of four turns")


func test_regrab_keeps_progress_and_reverse_undoes_travel() -> void:
	var puzzle: Control = _make()
	puzzle.grab(_on_wheel(puzzle, 0.0))
	puzzle.drag_to(_on_wheel(puzzle, PI * 0.5))
	puzzle.release()
	puzzle.grab(_on_wheel(puzzle, PI))
	check(is_equal_approx(puzzle.rotation_travel, PI * 0.5), "re-grab does not jump")
	puzzle.drag_to(_on_wheel(puzzle, PI * 0.75))
	check(is_equal_approx(puzzle.rotation_travel, PI * 0.25), "reverse motion loosens the valve")
	puzzle.drag_to(puzzle.valve_center())
	puzzle.drag_to(_on_wheel(puzzle, 0.0))
	check(is_equal_approx(puzzle.rotation_travel, PI * 0.25), "dragging across the hub cannot jump progress")
	puzzle.drag_to(_on_wheel(puzzle, -PI * 0.5))
	check(is_zero_approx(puzzle.rotation_travel), "reverse cannot go below zero")
	puzzle.free()


func test_every_turn_count_closes_once_and_retry_resets() -> void:
	var puzzle: Control = _make()
	var results: Array[bool] = []
	puzzle.finished.connect(func(success: bool) -> void: results.append(success))
	for turns: int in range(GasValveRules.MIN_TURNS, GasValveRules.MAX_TURNS + 1):
		puzzle.start_puzzle(true)
		check(puzzle.required_turns >= GasValveRules.MIN_TURNS and puzzle.required_turns <= GasValveRules.MAX_TURNS, "random target stays in range")
		check(is_zero_approx(puzzle.rotation_travel) and not puzzle.solved, "retry resets the valve")
		puzzle.required_turns = turns
		puzzle.grab(_on_wheel(puzzle, 0.0))
		var steps: int = turns * 8
		for step: int in range(1, steps):
			puzzle.drag_to(_on_wheel(puzzle, float(step) * TAU / 8.0))
		check(not puzzle.solved, "still open just before the final step")
		puzzle.drag_to(_on_wheel(puzzle, float(steps) * TAU / 8.0))
		check(puzzle.solved, "closes as soon as the last full turn is reached")
		puzzle.release()
		puzzle._process(3.1)
		check(not puzzle.visible, "puzzle hides after completion")
		check_eq(results.size(), turns - GasValveRules.MIN_TURNS + 1, "one result per completed run")
		check(results.back(), "result reports success")
	puzzle.free()
