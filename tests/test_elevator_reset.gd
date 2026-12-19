extends "res://tests/unit_test_base.gd"
## After the elevator time slip the elevator is back as before: 6th floor, doors shut, not trapped.

const ElevatorScript: GDScript = preload("res://scripts/props/elevator_controller.gd")


func test_reset_after_time_slip() -> void:
	var elevator: ElevatorController = ElevatorScript.new()
	var cab: AnimatableBody3D = AnimatableBody3D.new()
	elevator.add_child(cab)
	elevator.cab = cab
	elevator.is_trapped = true
	elevator.is_moving = true
	elevator.is_open = true
	elevator.current_floor = 3
	cab.position.y = -7.0
	elevator.reset_after_time_slip()
	check(not elevator.is_trapped, "not trapped")
	check(not elevator.is_moving and not elevator.is_open, "still and shut")
	check_eq(elevator.current_floor, ElevatorController.TOP_FLOOR, "back on the 6th floor")
	check_eq(cab.position.y, float(ElevatorController.FLOOR_Y[ElevatorController.TOP_FLOOR]), "cab at 6F")
	elevator.free()
