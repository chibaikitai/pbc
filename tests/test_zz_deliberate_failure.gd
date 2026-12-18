extends "res://tests/unit_test_base.gd"
## TEMPORARY: deliberately failing test to show that CI fails (#32). Removed in the next commit.


func test_deliberately_failing() -> void:
	check_eq(1 + 1, 3, "this test is meant to fail")
