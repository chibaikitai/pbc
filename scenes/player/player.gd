extends CharacterBody3D

@export var speed: float = 4.0
@export var mouse_sensitivity: float = 0.002

@onready var camera: Camera3D = $Head/Camera3D
@onready var head: Node3D = $Head
@onready var raycast: RayCast3D = $Head/RayCast3D
@onready var prompt_label: Label = $CanvasLayer/PromptLabel

var can_move: bool = true
var current_target: Interactable = null
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var shake_intensity: float = 0.0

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
		prompt_label.text = ""
		return
	_update_interaction_ray()
	
	if not is_on_floor():
		velocity.y -= gravity * delta

	var input_dir: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back"
	)
	var direction: Vector3 = (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed)
		velocity.z = move_toward(velocity.z, 0.0, speed)

	move_and_slide()

func _update_interaction_ray() -> void:
	var collider := raycast.get_collider()
	if collider is Interactable:
		current_target = collider
		prompt_label.text = collider.get_prompt()
	else:
		current_target = null
		prompt_label.text = ""
		
func apply_camera_shake(intensity: float) -> void:
	shake_intensity = maxf(shake_intensity, intensity)
