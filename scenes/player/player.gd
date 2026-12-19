extends CharacterBody3D
## First-person player controller: WASD movement, mouse look with browser Pointer Lock,
## crouching (`ClearCheck` ceiling clearance), ducking under the desk, camera shake, and Layer-2 raycast interaction.

@export var speed: float = 4.0
@export var crouch_speed: float = 2.2
@export var mouse_sensitivity: float = 0.002

@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var raycast: RayCast3D = $Head/RayCast3D
@onready var clear_check: ShapeCast3D = $ClearCheck
@onready var crosshair: ColorRect = $CanvasLayer/Crosshair
@onready var prompt_label: Label = $CanvasLayer/PromptLabel

var can_move: bool = true
var current_target: Interactable = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_cover_zone: bool = false
## Set by the desk's DuckZone while the player is under or in front of the desk.
var in_duck_zone: bool = false
## Set by the level controller (InjuryRules): hurt leg, slower walking and crouching.
var injured: bool = false
var is_crouching: bool = false
var shake_intensity: float = 0.0

const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 0.8
const STAND_HEAD_Y: float = 1.6
const CROUCH_HEAD_Y: float = 0.65
## Ducking under the desk (underside at 0.66 m). Capsule height must be >= 2 x radius.
const DUCK_HEIGHT: float = 0.55
const DUCK_HEAD_Y: float = 0.42
const STAND_RADIUS: float = 0.35
const DUCK_RADIUS: float = 0.27
## ClearCheck sphere top when at rest (base y 0.3 + radius 0.25).
const CLEAR_BASE_TOP: float = 0.55

enum Stance { DUCK, CROUCH, STAND }
var stance: Stance = Stance.STAND

func _unhandled_input(event: InputEvent) -> void:
	# Click inside the viewport to lock the cursor (also required for browser Pointer Lock)
	if event is InputEventMouseButton and event.pressed and can_move:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and can_move:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_move:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))

func _input(event: InputEvent) -> void:
	if can_move and event.is_action_pressed("interact") and current_target != null:
		current_target.interact(self)
		

func _physics_process(delta: float) -> void:
	if is_instance_valid(camera):
		if shake_intensity > 0.0:
			camera.h_offset = randf_range(-shake_intensity, shake_intensity)
			camera.v_offset = randf_range(-shake_intensity, shake_intensity)
			shake_intensity = move_toward(shake_intensity, 0.0, delta * 0.08)
		else:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
		
	if not can_move:
		velocity = Vector3.ZERO
		crosshair.visible = false
		prompt_label.text = ""
		return
	crosshair.visible = true
	_update_crouch(delta)
	_update_interaction_ray()
	
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var active_speed: float = (crouch_speed if is_crouching else speed) * InjuryRules.speed_factor(injured)

	if direction:
		velocity.x = direction.x * active_speed
		velocity.z = direction.z * active_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, active_speed)
		velocity.z = move_toward(velocity.z, 0.0, active_speed)

	move_and_slide()


func _update_crouch(delta: float) -> void:
	var wants_crouch: bool = Input.is_action_pressed("crouch")
	var desired: Stance = Stance.STAND
	if wants_crouch:
		desired = Stance.DUCK if in_duck_zone else Stance.CROUCH

	if desired < stance:
		stance = desired # shrinking is always safe
	elif desired > stance:
		# Grow one step at a time, only to a size with nothing above the head.
		var lvl: int = desired
		while lvl > stance:
			if _has_clearance(lvl as Stance):
				stance = lvl as Stance
				break
			lvl -= 1
	is_crouching = stance != Stance.STAND

	var target_height: float = STAND_HEIGHT
	var target_radius: float = STAND_RADIUS
	var target_head_y: float = STAND_HEAD_Y
	match stance:
		Stance.CROUCH:
			target_height = CROUCH_HEIGHT
			target_head_y = CROUCH_HEAD_Y
		Stance.DUCK:
			target_height = DUCK_HEIGHT
			target_radius = DUCK_RADIUS
			target_head_y = DUCK_HEAD_Y
	var capsule: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
	if capsule:
		# Godot keeps height >= 2 * radius: shrink the radius first, grow it last.
		if target_radius < capsule.radius:
			capsule.radius = target_radius
			capsule.height = target_height
		else:
			capsule.height = target_height
			capsule.radius = target_radius
		collision_shape.position.y = target_height * 0.5
	head.position.y = move_toward(head.position.y, target_head_y, delta * 8.0)


## True when nothing solid is above the player up to the height of `target`.
func _has_clearance(target: Stance) -> bool:
	var top: float = STAND_HEIGHT if target == Stance.STAND else CROUCH_HEIGHT
	clear_check.target_position = Vector3(0.0, top - CLEAR_BASE_TOP, 0.0)
	clear_check.force_shapecast_update()
	return not clear_check.is_colliding()

func _update_interaction_ray() -> void:
	var collider := raycast.get_collider()
	if collider is Interactable:
		var prompt: String = collider.get_prompt()
		if prompt != "":
			current_target = collider
			prompt_label.text = prompt
			return
	current_target = null
	prompt_label.text = ""
		
func apply_camera_shake(intensity: float) -> void:
	shake_intensity = maxf(shake_intensity, intensity)
