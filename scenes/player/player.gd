extends CharacterBody3D
## First-person player controller: WASD movement, mouse look with browser Pointer Lock,
## crouching (`StandCheck` ceiling clearance), camera shake, and Layer-2 raycast interaction.

@export var speed: float = 4.0
@export var crouch_speed: float = 2.2
@export var mouse_sensitivity: float = 0.002

@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var raycast: RayCast3D = $Head/RayCast3D
@onready var stand_check: RayCast3D = $StandCheck
@onready var crosshair: ColorRect = $CanvasLayer/Crosshair
@onready var prompt_label: Label = $CanvasLayer/PromptLabel

var can_move: bool = true
## Set by the level controller (InjuryRules): hurt head (dizzy), slower walking and crouching.
var injured: bool = false
var current_target: Interactable = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var in_cover_zone: bool = false
## True while the player hides under the desk (DeskHide): taking cover without crouching.
var is_hiding: bool = false
## True while a ViewFocus holds the camera (the gas cabinet look): no walking, no crouching, the
## view is turned by ViewFocus, but the crosshair, the prompt and [E] work on what is aimed at.
var view_locked: bool = false
var is_crouching: bool = false
var shake_intensity: float = 0.0
## Drops Chrome's bogus pointer-lock mouse jumps (MouseGlitchFilter).
var _mouse_filter: MouseGlitchFilter = MouseGlitchFilter.new()

const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 0.8
const STAND_HEAD_Y: float = 1.6
const CROUCH_HEAD_Y: float = 0.65

func _unhandled_input(event: InputEvent) -> void:
	# Click inside the viewport to lock the cursor (also required for browser Pointer Lock)
	if event is InputEventMouseButton and event.pressed and can_move:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and can_move:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_move \
			and not view_locked:
		# Chrome's pointer lock sometimes reports a huge jump the mouse never made.
		if not _mouse_filter.accept(event.relative):
			return
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))

func _input(event: InputEvent) -> void:
	# A click only interacts while the pointer is locked: the click that locks it does not.
	if can_move and current_target != null \
			and InteractInput.is_world_press(event, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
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
	if view_locked:
		velocity = Vector3.ZERO
		_update_interaction_ray()
		return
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
	if wants_crouch:
		is_crouching = true
	elif is_crouching and not stand_check.is_colliding():
		is_crouching = false

	var target_height: float = CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	var target_head_y: float = CROUCH_HEAD_Y if is_crouching else STAND_HEAD_Y
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule:
		capsule.height = target_height
		collision_shape.position.y = target_height * 0.5
	head.position.y = move_toward(head.position.y, target_head_y, delta * 8.0)

func _update_interaction_ray() -> void:
	var collider := raycast.get_collider()
	if collider is Interactable:
		var prompt: String = collider.get_prompt()
		if prompt != "":
			current_target = collider
			prompt_label.text = prompt
			_set_prompt_color(collider.get_prompt_color())
			return
	current_target = null
	prompt_label.text = ""
	_set_prompt_color(null)


## A prop can ask for its own prompt colour (Interactable.get_prompt_color()), drawn with a dark
## edge so it reads over the 3D view; null puts the normal look back.
func _set_prompt_color(color: Variant) -> void:
	if color is Color:
		prompt_label.add_theme_color_override(&"font_color", color as Color)
		prompt_label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0))
		prompt_label.add_theme_constant_override(&"outline_size", 6)
		prompt_label.add_theme_font_size_override(&"font_size", 22)
	else:
		prompt_label.remove_theme_color_override(&"font_color")
		prompt_label.remove_theme_color_override(&"font_outline_color")
		prompt_label.remove_theme_constant_override(&"outline_size")
		prompt_label.remove_theme_font_size_override(&"font_size")

		
func apply_camera_shake(intensity: float) -> void:
	shake_intensity = maxf(shake_intensity, intensity)
