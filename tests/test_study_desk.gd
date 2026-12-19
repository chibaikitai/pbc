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


func test_prompt_text() -> void:
	check_eq(GameText.format("prompt.desk.take_cover", ["E"]), "[E] Take cover under the desk", "desk prompt")


func test_desk_constants() -> void:
	check(StudyDeskProp.COVER_POS.z > 0.06 + 0.27, "cover position keeps the player clear of the back panel")
	check(StudyDeskProp.COVER_POS.z < 0.6, "cover position is under the desk top")
	check(absf(StudyDeskProp.COVER_POS.x) < 0.45, "cover position is inside the CoverZone width")
	check(StudyDeskProp.CRAWL_OUT_POS.z > 0.6, "crawl-out ends in front of the desk")


func test_cover_target_is_off_until_the_quake() -> void:
	var desk: StudyDeskProp = _make_desk()
	if desk.is_node_ready():
		check_eq(desk.cover_target.collision_layer, 0, "no ray layer in PREP")
		check(not desk.can_take_cover(), "no cover offered in PREP")
	desk.free()
