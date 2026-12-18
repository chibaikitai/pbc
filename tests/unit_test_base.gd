extends RefCounted
## Base class for unit tests (#32). A test file extends this script
## (extends "res://tests/unit_test_base.gd"), and every method whose name starts with
## "test_" is one test. Call the check helpers inside; a test passes if none fail.
## No class_name, so tests add nothing to the game's global class list.

var _failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		_failures.append("%s: expected %s, got %s" % [message, expected, actual])


## Called by the runner before each test. Returns and clears the failures so far.
func take_failures() -> Array[String]:
	var result: Array[String] = _failures.duplicate()
	_failures.clear()
	return result


## Helper: a typed Array[String] from a literal array.
func ids(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value: String in values:
		result.append(value)
	return result
