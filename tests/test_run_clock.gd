extends "res://tests/unit_test_base.gd"
## RunClock (#187): the run time shown on Screen 20.


func test_clock_counts_only_while_running() -> void:
	var clock: RunClock = RunClock.new()
	clock.advance(5.0)
	check_eq(clock.elapsed_seconds(), 0.0, "not started: nothing counted")
	clock.start()
	check(clock.is_running(), "running after start")
	clock.advance(1.5)
	clock.advance(2.5)
	check_eq(clock.elapsed_seconds(), 4.0, "advanced time adds up")
	clock.stop()
	clock.advance(10.0)
	check_eq(clock.elapsed_seconds(), 4.0, "stopped: the final time stays")
	check(not clock.is_running(), "stopped")


func test_start_resets_and_ignores_negative() -> void:
	var clock: RunClock = RunClock.new()
	clock.start()
	clock.advance(30.0)
	clock.advance(-5.0)
	check_eq(clock.elapsed_seconds(), 30.0, "negative delta ignored")
	clock.start()
	check_eq(clock.elapsed_seconds(), 0.0, "a new run starts from zero")
