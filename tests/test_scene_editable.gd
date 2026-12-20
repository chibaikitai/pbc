extends "res://tests/unit_test_base.gd"
## A node added inside an instanced scene (for example a door body under a .glb model's
## "Model/Kitchen/FridgeDoorLower") needs [editable path="Model"] in the .tscn. Without it the
## editor still loads the node, but the export drops it, so in the web build the fridge, the
## drawers, the stove cabinet door and the bag items in the chest were missing. This test reads
## every scene file and fails for any such node without the marker.

const SCAN_DIRS: Array[String] = ["res://scenes"]


func test_nodes_inside_instances_have_editable_marker() -> void:
	var files: Array[String] = []
	for dir_path in SCAN_DIRS:
		_collect_scenes(dir_path, files)
	check(files.size() > 10, "found the scene files (%d)" % files.size())
	for path in files:
		for problem in problems_in(FileAccess.get_file_as_string(path)):
			check(false, "%s: %s" % [path, problem])


func test_rule_on_samples() -> void:
	var bad: String = "[node name=\"Root\" type=\"Node3D\"]\n\n" \
			+ "[node name=\"Model\" parent=\".\" instance=ExtResource(\"1\")]\n\n" \
			+ "[node name=\"Body\" type=\"StaticBody3D\" parent=\"Model/Door\"]\n"
	check_eq(problems_in(bad).size(), 1, "node inside an instance without the marker")
	check_eq(problems_in(bad + "\n[editable path=\"Model\"]\n").size(), 0, "marker present")
	var override_only: String = "[node name=\"Root\" type=\"Node3D\"]\n\n" \
			+ "[node name=\"Model\" parent=\".\" instance=ExtResource(\"1\")]\n\n" \
			+ "[node name=\"Body\" type=\"StaticBody3D\" parent=\"Other/Door\"]\n"
	check_eq(problems_in(override_only).size(), 0, "a node under a non-instance parent is fine")


## The nodes of one .tscn text that sit inside an instanced scene with no [editable] marker for it.
static func problems_in(text: String) -> Array[String]:
	var result: Array[String] = []
	var editable: Dictionary = {}
	var ed_re: RegEx = RegEx.create_from_string("(?m)^\\[editable path=\"([^\"]+)\"\\]")
	for m in ed_re.search_all(text):
		editable[m.get_string(1)] = true
	var node_re: RegEx = RegEx.create_from_string("(?m)^\\[node name=\"([^\"]+)\"([^\\]]*)\\]")
	var parent_re: RegEx = RegEx.create_from_string("parent=\"([^\"]+)\"")
	var instances: Array[String] = []
	for m in node_re.search_all(text):
		var attrs: String = m.get_string(2)
		var pm: RegExMatch = parent_re.search(attrs)
		if pm == null:
			continue
		var parent: String = pm.get_string(1)
		var path: String = m.get_string(1) if parent == "." else parent + "/" + m.get_string(1)
		for inst in instances:
			if parent.begins_with(inst + "/") and not editable.has(inst):
				result.append("node %s is inside instance %s; add [editable path=\"%s\"]" % [path, inst, inst])
				break
		if attrs.contains("instance="):
			instances.append(path)
	return result


func _collect_scenes(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_collect_scenes(dir_path + "/" + sub, out)
	for file in dir.get_files():
		if file.ends_with(".tscn"):
			out.append(dir_path + "/" + file)
