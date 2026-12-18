extends SceneTree
## Headless unit test runner (#32). Runs every res://tests/test_*.gd file and exits
## with code 1 if any test fails or a test file cannot load, so CI fails.
##
## Run locally from the project folder:
##   godot --headless --path . --script res://tests/run_tests.gd
## (Windows: use the *_console.exe Godot binary so the output stays attached.)
##
## Note: autoloads such as GameState are NOT loaded in --script mode. Tests that
## need GameState create their own instance from res://autoloads/game_state.gd.

const TEST_DIR: String = "res://tests/"


func _initialize() -> void:
	var files: Array[String] = _find_test_files()
	var passed: int = 0
	var failed: int = 0
	for path: String in files:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s: could not load the test file" % path)
			failed += 1
			continue
		var suite: RefCounted = script.new()
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			suite.call("take_failures")
			suite.call(name)
			var failures: Array[String] = suite.call("take_failures")
			if failures.is_empty():
				passed += 1
				print("PASS  %s :: %s" % [path.get_file(), name])
			else:
				failed += 1
				print("FAIL  %s :: %s" % [path.get_file(), name])
				for failure: String in failures:
					print("        - " + failure)
	print("")
	print("Tests: %d passed, %d failed (%d files)" % [passed, failed, files.size()])
	if files.is_empty():
		print("FAIL  no test files found in " + TEST_DIR)
		failed += 1
	quit(1 if failed > 0 else 0)


func _find_test_files() -> Array[String]:
	var files: Array[String] = []
	for file: String in DirAccess.get_files_at(TEST_DIR):
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(TEST_DIR + file)
	files.sort()
	return files
