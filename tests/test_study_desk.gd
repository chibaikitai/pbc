extends "res://tests/unit_test_base.gd"


func _make_desk() -> StudyDeskProp:
	var desk: StudyDeskProp = (load("res://scenes/props/study_desk.tscn") as PackedScene).instantiate() as StudyDeskProp
	Engine.get_main_loop().root.add_child(desk)
	return desk


func test_desk_joins_group_and_keeps_chair_visual() -> void:
	var desk: StudyDeskProp = _make_desk()
	if not desk.is_node_ready():
		# The tree is not running yet (headless --script): _ready() has not run.
		desk.free()
		return
	check(desk.is_in_group(&"quake_furniture"), "desk is in quake_furniture")
	check(desk.chair_body != null, "chair body is set")
	check(desk.chair_body.get_child_count() >= 2, "chair meshes moved under ChairBody")
	desk.free()


func test_zones_exist_and_open_space_under_desk() -> void:
	var desk: StudyDeskProp = _make_desk()
	check(desk.get_node("CoverZone") is Area3D, "cover zone")
	check(desk.get_node("DuckZone") is Area3D, "duck zone")
	var top: CollisionShape3D = desk.get_node("TopCollision") as CollisionShape3D
	var top_bottom: float = top.position.y - (top.shape as BoxShape3D).size.y * 0.5
	check(top_bottom >= 0.64, "tabletop underside leaves room for a 0.55 m duck")
	desk.free()


func test_on_quake_started_only_once() -> void:
	var desk: StudyDeskProp = _make_desk()
	desk.on_quake_started()
	check(desk.get("_rolled") == true, "rolled flag set")
	desk.on_quake_started()
	check(desk.get("_rolled") == true, "second call keeps it rolled")
	desk.free()
