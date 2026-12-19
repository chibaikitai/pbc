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
## True while a ViewFocus holds the camera (the gas cabinet look): no walking, no crouching, the
## view is turned by ViewFocus, but the crosshair, the prompt and [E] work on what is aimed at.
var view_locked: bool = false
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
## A stance kept without holding the crouch key (taking cover under the desk), set by
## hold_stance(); -1 = none. Holding crouch can still go lower.
var held_stance: int = -1
var _anim_tween: Tween

func _unhandled_input(event: InputEvent) -> void:
	# Click inside the viewport to lock the cursor (also required for browser Pointer Lock)
	if event is InputEventMouseButton and event.pressed and can_move:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and can_move:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_move \
			and not view_locked:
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
	var desired: Stance = Stance.STAND
	if wants_crouch:
		desired = Stance.DUCK if in_duck_zone else Stance.CROUCH
	if held_stance >= 0:
		desired = mini(desired, held_stance) as Stance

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

	_apply_shape(stance)
	head.position.y = move_toward(head.position.y, head_y_for(stance), delta * 8.0)


## Head height (eye level) of a stance.
static func head_y_for(s: Stance) -> float:
	match s:
		Stance.CROUCH:
			return CROUCH_HEAD_Y
		Stance.DUCK:
			return DUCK_HEAD_Y
	return STAND_HEAD_Y


## Sizes the body capsule for a stance (the bottom stays on the floor).
func _apply_shape(s: Stance) -> void:
	var target_height: float = STAND_HEIGHT
	var target_radius: float = STAND_RADIUS
	match s:
		Stance.CROUCH:
			target_height = CROUCH_HEIGHT
		Stance.DUCK:
			target_height = DUCK_HEIGHT
			target_radius = DUCK_RADIUS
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


## Keeps the player low without the crouch key (e.g. in cover under the desk). Shrinks the body
## at once; the head is moved by play_move() or, with control back, by _update_crouch().
func hold_stance(s: Stance) -> void:
	held_stance = s
	if s < stance:
		stance = s
	is_crouching = stance != Stance.STAND
	_apply_shape(stance)


## Lets the player stand up again (only where there is headroom: _update_crouch checks it).
func release_stance() -> void:
	held_stance = -1


## Plays a short movement animation with no input: moves the player to `to_position` (global, feet),
## turns to `to_yaw` and tweens the head to `to_head_y` / `to_pitch` (radians, + looks up).
## can_move goes false and stays false: the caller gives control back. Await the returned tween's
## `finished`. The body passes through nothing on the way if the caller shrinks it first (hold_stance).
func play_move(to_position: Vector3, to_yaw: float, to_head_y: float, to_pitch: float, seconds: float) -> Tween:
	can_move = false
	velocity = Vector3.ZERO
	if _anim_tween != null and _anim_tween.is_valid():
		_anim_tween.kill()
	var yaw: float = rotation.y + wrapf(to_yaw - rotation.y, -PI, PI)
	_anim_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_anim_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_anim_tween.tween_property(self, "global_position", to_position, seconds)
	_anim_tween.tween_property(self, "rotation:y", yaw, seconds)
	_anim_tween.tween_property(head, "position:y", to_head_y, seconds)
	_anim_tween.tween_property(head, "rotation:x", clampf(to_pitch, deg_to_rad(-80.0), deg_to_rad(80.0)), seconds)
	return _anim_tween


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
