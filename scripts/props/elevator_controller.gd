class_name ElevatorController
extends Node3D

signal floor_changed(floor_num: int)
## The doors closed on the player's trip to the lobby and the elevator stopped for good (#19).
signal entrapment_triggered

## Someone pressed a call button on a floor (the elevator was free to answer). ScreenFlow uses
## the ground-floor call to send the friend's Chat App message.
signal called_to_floor(floor_num: int)

## ScreenFlow resets the elevator through this group after a time slip.
const GROUP: StringName = &"elevator_controller"
const FLOOR_HEIGHT: float = 3.0
const TOP_FLOOR: int = 6
const FLOOR_Y: Dictionary = {
	1: -15.0,
	6: 0.0,
}
## Colour of a pressed floor button inside the cab: lit from the press until the cab arrives.
const BUTTON_LIT_COLOR: Color = Color(1.0, 0.65, 0.25, 1.0)
const BUTTON_LIT_ENERGY: float = 2.2
## The number on a lit button is dark, so it reads on the glow.
const BUTTON_LIT_TEXT_COLOR: Color = Color(0.3, 0.13, 0.0, 1.0)

@export var cab: AnimatableBody3D
@export var cab_door: Node3D
@export var landing_door_6f: Node3D
@export var landing_door_1f: Node3D
@export var slide_offset: Vector3 = Vector3(0.86, 0, 0)
@export var slide_duration: float = 0.7
@export var travel_speed: float = 3.4
## After the earthquake, going down to the lobby always ends in entrapment (Screen 18, #19).
@export var entrapment_enabled: bool = true
## Seconds the cab seems to start moving before it jolts to a stop.
@export var trap_stall_seconds: float = 1.2

var current_floor: int = 6
var display_floor: int = 6
var is_open: bool = false
var is_moving: bool = false
var is_trapped: bool = false

var _target_floor: int = 6
var _target_y: float = 0.0
var _pending_travel: bool = false
var _pending_trap: bool = false
var _cab_door_closed_pos: Vector3 = Vector3.ZERO
var _landing_6f_closed_pos: Vector3 = Vector3.ZERO
var _landing_1f_closed_pos: Vector3 = Vector3.ZERO
var _door_tween: Tween = null
var _indicator_labels: Array[Label3D] = []
var _light_energy: float = -1.0
## The floor whose button inside the cab was pressed and is still lit (0: none).
var lit_floor_button: int = 0
var _button_lit_material: StandardMaterial3D = null
var _button_materials: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	var light := get_node_or_null("Cab/ElevatorLight") as Light3D
	if is_instance_valid(light):
		_light_energy = light.light_energy
	if is_instance_valid(cab_door):
		_cab_door_closed_pos = cab_door.position
	if is_instance_valid(landing_door_6f):
		_landing_6f_closed_pos = landing_door_6f.position
	if is_instance_valid(landing_door_1f):
		_landing_1f_closed_pos = landing_door_1f.position
	if is_instance_valid(cab):
		_target_y = cab.position.y
	_wire_descendants(self)
	_update_floor_displays(current_floor)


func _wire_descendants(node: Node) -> void:
	for child in node.get_children():
		if "elevator" in child and child.elevator == null:
			child.elevator = self
		if child is Label3D and child.is_in_group("elevator_floor_display"):
			_indicator_labels.append(child)
		_wire_descendants(child)


func register_external_panel(panel: Node) -> void:
	if is_instance_valid(panel):
		_wire_descendants(panel)
		_update_floor_displays(display_floor)


func toggle_doors() -> void:
	if is_moving or is_trapped:
		return
	set_open(not is_open)


func call_to_floor(floor_num: int) -> void:
	if is_moving or is_trapped or not FLOOR_Y.has(floor_num):
		return
	called_to_floor.emit(floor_num)
	if current_floor == floor_num:
		set_open(not is_open)
	else:
		go_to_floor(floor_num)


## pressed_inside: the player pressed the floor button inside the cab, so it lights up at once
## and stays lit until the cab arrives (like a real elevator).
func go_to_floor(floor_num: int, pressed_inside: bool = false) -> void:
	if is_moving or is_trapped or not FLOOR_Y.has(floor_num):
		return
	if current_floor == floor_num:
		set_open(true)
		return
	if pressed_inside:
		lit_floor_button = floor_num
		_update_floor_displays(display_floor)
	if _should_trap(floor_num):
		_begin_entrapment()
		return
	_target_floor = floor_num
	_target_y = FLOOR_Y[floor_num]
	if is_open:
		_pending_travel = true
		set_open(false)
	else:
		_start_travel()


func set_open(open: bool) -> void:
	if is_moving or is_trapped:
		return
	if is_open == open:
		return
	is_open = open

	if _door_tween and _door_tween.is_running():
		_door_tween.kill()

	var landing_door := landing_door_6f if current_floor == 6 else landing_door_1f
	var landing_closed := _landing_6f_closed_pos if current_floor == 6 else _landing_1f_closed_pos

	_door_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(cab_door):
		var cab_target := _cab_door_closed_pos + slide_offset if is_open else _cab_door_closed_pos
		_door_tween.tween_property(cab_door, "position", cab_target, slide_duration)
	if is_instance_valid(landing_door):
		var landing_target := landing_closed + slide_offset if is_open else landing_closed
		_door_tween.tween_property(landing_door, "position", landing_target, slide_duration)

	if not is_open and _pending_travel:
		_door_tween.chain().tween_callback(_start_travel)
	elif not is_open and _pending_trap:
		_door_tween.chain().tween_callback(_run_entrapment)


## True when this trip is the player's choice to take the elevator down after the quake.
func _should_trap(floor_num: int) -> bool:
	if not entrapment_enabled or floor_num >= current_floor:
		return false
	var phase: GameState.Phase = GameState.current_phase
	if phase != GameState.Phase.MITIGATION and phase != GameState.Phase.EVACUATION:
		return false
	return GameState.run_outcome == ResponseRecord.Outcome.IN_PROGRESS


## The player chose the lobby button: the doors close first, then the cab stalls.
func _begin_entrapment() -> void:
	_pending_trap = true
	if is_open:
		set_open(false)
	else:
		_run_entrapment()


func _run_entrapment() -> void:
	_pending_trap = false
	is_trapped = true
	# The cab seems to start going down ("6F v"), then jolts to a stop between floors.
	_target_floor = 1
	is_moving = true
	_update_floor_displays(current_floor)
	is_moving = false
	var timer: SceneTreeTimer = get_tree().create_timer(trap_stall_seconds)
	timer.timeout.connect(_on_cab_stalled)


func _on_cab_stalled() -> void:
	for lbl in _indicator_labels:
		if is_instance_valid(lbl):
			lbl.text = "--"
	var light := get_node_or_null("Cab/ElevatorLight") as Light3D
	if is_instance_valid(light):
		light.light_energy = light.light_energy * 0.25
	var camera: Camera3D = get_viewport().get_camera_3d()
	var node: Node = camera
	while node != null and not node.has_method("apply_camera_shake"):
		node = node.get_parent()
	if node != null:
		node.call("apply_camera_shake", 0.05)
	entrapment_triggered.emit()


## After a time slip: the elevator is back as it was before the player got in: on the 6th floor,
## doors shut, light on, not trapped, so it can trap the player again.
func reset_after_time_slip() -> void:
	if _door_tween != null and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = null
	is_trapped = false
	_pending_trap = false
	_pending_travel = false
	is_moving = false
	is_open = false
	lit_floor_button = 0
	current_floor = TOP_FLOOR
	display_floor = TOP_FLOOR
	_target_floor = TOP_FLOOR
	_target_y = FLOOR_Y[TOP_FLOOR]
	if is_instance_valid(cab):
		cab.position.y = _target_y
	if is_instance_valid(cab_door):
		cab_door.position = _cab_door_closed_pos
	if is_instance_valid(landing_door_6f):
		landing_door_6f.position = _landing_6f_closed_pos
	if is_instance_valid(landing_door_1f):
		landing_door_1f.position = _landing_1f_closed_pos
	var light := get_node_or_null("Cab/ElevatorLight") as Light3D
	if is_instance_valid(light) and _light_energy >= 0.0:
		light.light_energy = _light_energy
	_update_floor_displays(current_floor)


func _start_travel() -> void:
	_pending_travel = false
	is_moving = true


func _physics_process(delta: float) -> void:
	if not is_moving or not is_instance_valid(cab):
		return
	if GameState.current_phase == GameState.Phase.QUAKE:
		return

	var next_y := move_toward(cab.position.y, _target_y, travel_speed * delta)
	cab.position.y = next_y

	var approx_floor := clampi(TOP_FLOOR + roundi(next_y / FLOOR_HEIGHT), 1, TOP_FLOOR)
	if approx_floor != display_floor:
		display_floor = approx_floor
		_update_floor_displays(display_floor)

	if is_equal_approx(next_y, _target_y):
		cab.position.y = _target_y
		current_floor = _target_floor
		display_floor = _target_floor
		is_moving = false
		lit_floor_button = 0
		_update_floor_displays(current_floor)
		floor_changed.emit(current_floor)
		set_open(true)


func _update_floor_displays(floor_num: int) -> void:
	var arrow := ""
	if is_moving:
		arrow = " ▼" if _target_floor < current_floor else " ▲"
	var text := "%dF%s" % [floor_num, arrow]
	for lbl in _indicator_labels:
		if is_instance_valid(lbl):
			lbl.text = text
	var inside_panel := get_node_or_null("Cab/InsidePanel")
	if is_instance_valid(inside_panel):
		for f: int in [1, 6]:
			var base: String = "FloorButtons/Floor%d/" % f
			_highlight_panel_button(inside_panel, base + "Label3D", floor_num == f)
			if lit_floor_button == f:
				var lbl := inside_panel.get_node_or_null(base + "Label3D") as Label3D
				if lbl:
					lbl.modulate = BUTTON_LIT_TEXT_COLOR
			_light_panel_button(inside_panel, base + "Mesh", lit_floor_button == f)


func _highlight_panel_button(panel: Node, path: String, active: bool) -> void:
	var lbl := panel.get_node_or_null(path) as Label3D
	if lbl:
		lbl.modulate = BUTTON_LIT_COLOR if active else Color(0.95, 0.95, 0.95, 1.0)


## A pressed button glows (emissive, no real light); off again it gets its own material back.
func _light_panel_button(panel: Node, path: String, lit: bool) -> void:
	var mesh := panel.get_node_or_null(path) as MeshInstance3D
	if mesh == null:
		return
	if not _button_materials.has(path):
		_button_materials[path] = mesh.get_surface_override_material(0)
	if lit:
		if _button_lit_material == null:
			_button_lit_material = StandardMaterial3D.new()
			_button_lit_material.albedo_color = BUTTON_LIT_COLOR
			_button_lit_material.emission_enabled = true
			_button_lit_material.emission = BUTTON_LIT_COLOR
			_button_lit_material.emission_energy_multiplier = BUTTON_LIT_ENERGY
			ShaderKeyUnify.unify(_button_lit_material)
		mesh.set_surface_override_material(0, _button_lit_material)
	else:
		mesh.set_surface_override_material(0, _button_materials[path] as Material)
