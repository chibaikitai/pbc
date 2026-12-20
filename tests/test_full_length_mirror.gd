extends "res://tests/unit_test_base.gd"
## The full-length mirror falls over in the quake (QuakeAftermath calls fall_over() once).
## Only what needs no scene tree is tested here: the fall itself is a tween on a node in the room.


func test_mirror_tips_nearly_flat_and_starts_standing() -> void:
	check(FullLengthMirror.FALL_ANGLE_DEG > 60.0 and FullLengthMirror.FALL_ANGLE_DEG < 90.0, "nearly flat, not through the floor")
	check(FullLengthMirror.FALL_SECONDS > 0.0, "takes some time")
	var stand: FullLengthMirror = FullLengthMirror.new()
	check(not stand.has_fallen(), "stands at first")
	stand.free()
