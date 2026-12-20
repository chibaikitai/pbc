extends "res://tests/unit_test_base.gd"
## The floor button inside the cab lights up as soon as it is pressed and goes off on arrival.

const ElevatorScript: GDScript = preload("res://scripts/props/elevator_controller.gd")
const PanelScene: PackedScene = preload("res://scenes/props/elevator_panel_inside.tscn")


func _make() -> ElevatorController:
	var elevator: ElevatorController = ElevatorScript.new()
	var cab: AnimatableBody3D = AnimatableBody3D.new()
	cab.name = "Cab"
	elevator.add_child(cab)
	elevator.cab = cab
	var panel: Node3D = PanelScene.instantiate()
	panel.name = "InsidePanel"
	cab.add_child(panel)
	elevator.current_floor = 1
	elevator.display_floor = 1
	cab.position.y = float(ElevatorController.FLOOR_Y[1])
	return elevator


func _mesh(elevator: ElevatorController, f: int) -> MeshInstance3D:
	return elevator.get_node("Cab/InsidePanel/FloorButtons/Floor%d/Mesh" % f) as MeshInstance3D


func test_pressing_6_lights_it_at_once() -> void:
	var elevator: ElevatorController = _make()
	var original: Material = _mesh(elevator, 6).get_surface_override_material(0)
	elevator.go_to_floor(6, true)
	check_eq(elevator.lit_floor_button, 6, "6 is lit")
	var lit: StandardMaterial3D = _mesh(elevator, 6).get_surface_override_material(0) as StandardMaterial3D
	check(lit != null and lit.emission_enabled, "the 6 button glows right after the press")
	var label: Label3D = elevator.get_node("Cab/InsidePanel/FloorButtons/Floor6/Label3D") as Label3D
	check_eq(label.modulate, ElevatorController.BUTTON_LIT_TEXT_COLOR, "its number turns dark to read on the glow")
	check(_mesh(elevator, 1).get_surface_override_material(0) != lit, "1 does not glow")
	# Arrive.
	elevator.cab.position.y = float(ElevatorController.FLOOR_Y[6])
	elevator._physics_process(0.1)
	check_eq(elevator.lit_floor_button, 0, "off on arrival")
	check_eq(_mesh(elevator, 6).get_surface_override_material(0), original, "own material back")
	elevator.free()


func test_a_call_from_outside_does_not_light_the_inside_button() -> void:
	var elevator: ElevatorController = _make()
	elevator.go_to_floor(6)
	check_eq(elevator.lit_floor_button, 0, "not lit")
	elevator.free()


func test_time_slip_turns_it_off() -> void:
	var elevator: ElevatorController = _make()
	elevator.go_to_floor(6, true)
	elevator.reset_after_time_slip()
	check_eq(elevator.lit_floor_button, 0, "off after a time slip")
	elevator.free()
