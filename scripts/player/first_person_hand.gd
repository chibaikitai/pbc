class_name FirstPersonHand
extends Node3D
## The player's right hand, drawn in front of the camera (child of Camera3D).
##

## Callers move it with `go(pose, seconds)`; `anchor_position()` is the point in the palm
## where a carried item should sit. It hides itself while the player cannot move (overlays)
## and lowers itself when a wall is close so it does not poke through.

const POSES: Dictionary[StringName, Dictionary] = {
	&"rest": {"pos": Vector3(0.40, -0.70, -0.25), "rot": Vector3(-10.0, 10.0, -20.0), "curl": 0.4},
	&"reach": {"pos": Vector3(0.09, -0.15, -0.60), "rot": Vector3(8.0, 4.0, 0.0), "curl": 0.0},
	&"hold": {"pos": Vector3(0.16, -0.19, -0.46), "rot": Vector3(10.0, 0.0, -55.0), "curl": 0.62},
	&"stash": {"pos": Vector3(0.36, -0.58, -0.30), "rot": Vector3(-10.0, 10.0, -20.0), "curl": 0.45},
}
const ANCHOR_IN_PALM: Vector3 = Vector3(0.0, -0.05, -0.055)
const FINGER_CURL_DEG: Vector3 = Vector3(70.0, 85.0, 55.0)  # joints A, B, C at curl = 1
const THUMB_CURL_DEG: Vector3 = Vector3(15.0, 35.0, 40.0)
const POKE_SECONDS: float = 0.12
const WALL_CHECK_LENGTH: float = 0.9
const WALL_LOWER: Vector3 = Vector3(0.05, -0.22, 0.12)
## Render layer 12 (bit 1 << 11): first-person only. The player's camera draws it;
## MirrorCamera (cull_mask 1 + layer 11) does not, so mirrors show no floating hand.
const FIRST_PERSON_LAYER_BIT: int = 1 << 11

## Things the hand holds are pulled towards the camera in depth so furniture and walls never cut
## into them (BaseMaterial3D "Z Clip Scale": a visual effect only, the object does not move).
const Z_CLIP_SCALE: float = 0.1


## Gives every mesh surface under `root` its own copy of the material with Z clip scale on (or
## off again). Materials that are not StandardMaterial3D / ORMMaterial3D are left alone.
static func set_in_front(root: Node, on: bool) -> void:
	for node: Node in root.find_children("*", "MeshInstance3D", true, false) + [root]:
		var mesh_node: MeshInstance3D = node as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		for surface: int in mesh_node.mesh.get_surface_count():
			var original: Material = mesh_node.get_active_material(surface)
			var base: BaseMaterial3D = original as BaseMaterial3D
			if base == null:
				continue
			# Z clip scale stays enabled (ShaderKeyUnify): only the scale changes, so holding
			# something needs no new shader.
			var in_front: bool = base.use_z_clip_scale and base.z_clip_scale != ShaderKeyUnify.Z_CLIP_OFF
			if on and not in_front:
				var copy: BaseMaterial3D = base.duplicate() as BaseMaterial3D
				copy.use_z_clip_scale = true
				copy.z_clip_scale = Z_CLIP_SCALE
				mesh_node.set_surface_override_material(surface, copy)
			elif not on and in_front:
				base.z_clip_scale = ShaderKeyUnify.Z_CLIP_OFF


var curl: float = 0.25:
	set(value):
		curl = value
		_apply_curl()

## Set by the carried item: something is close to the camera, so the item and the hand are both
## drawn nearer the camera and smaller by this factor (same picture, but nothing cuts into them).
var near_scale: float = 1.0

var _tween: Tween = null
var _model: Node3D = null
var _model_basis: Basis = Basis.IDENTITY
var _anchor: Marker3D = null
var _joints: Array[Dictionary] = []  # {node, rest: Basis, max_deg: float}
var _time: float = 0.0
var _wall_factor: float = 0.0
var _player: CharacterBody3D = null
var _away: bool = true  # resting off-screen: the model is hidden


func _ready() -> void:
	_model = $Model as Node3D
	_model_basis = _model.transform.basis
	for node: Node in _model.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).layers = FIRST_PERSON_LAYER_BIT
	set_in_front(_model, true)
	var palm: Node3D = _model.find_child("Palm", true, false) as Node3D
	_anchor = Marker3D.new()
	_anchor.name = "HoldAnchor"
	_anchor.position = ANCHOR_IN_PALM
	palm.add_child(_anchor)
	for finger: String in ["Index", "Middle", "Ring", "Pinky"]:
		_add_joint("Finger%s_A" % finger, FINGER_CURL_DEG.x)
		_add_joint("Finger%s_B" % finger, FINGER_CURL_DEG.y)
		_add_joint("Finger%s_C" % finger, FINGER_CURL_DEG.z)
	_add_joint("Thumb_A", THUMB_CURL_DEG.x)
	_add_joint("Thumb_B", THUMB_CURL_DEG.y)
	_add_joint("Thumb_C", THUMB_CURL_DEG.z)
	_player = _find_player()
	_snap_to(&"rest")
	_model.visible = false


func _process(delta: float) -> void:
	_time += delta
	visible = _player == null or _player.get("can_move") != false
	if not visible:
		return
	# Gentle breathing sway plus the lowering when a wall is close.
	var sway: Vector3 = Vector3(0.0, sin(_time * 1.7) * 0.003, 0.0)
	var rest: Transform3D = Transform3D(_model_basis, sway + WALL_LOWER * _wall_factor)
	if is_equal_approx(near_scale, 1.0):
		_model.transform = rest
		return
	# Scale the whole hand about the camera: self * model' = S(k) * self * model.
	var scaling: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * near_scale), Vector3.ZERO)
	_model.transform = transform.affine_inverse() * scaling * transform * rest


func _input(event: InputEvent) -> void:
	if not InteractInput.is_world_press(event, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or not _away:
		return
	if _player == null or _player.get("can_move") != true:
		return
	var target: Object = _player.get("current_target") as Object
	# Shelf items animate the hand themselves.
	if target == null or target is ShelfItemProp or target is BookshelfProp:
		return
	poke()


## A quick reach out and back, shown when [E] is pressed on something.
func poke() -> void:
	var out: Tween = go(&"reach", POKE_SECONDS)
	out.chain().tween_callback(func() -> void: go(&"rest", POKE_SECONDS * 2.0))


func _physics_process(_delta: float) -> void:
	var camera: Camera3D = get_parent() as Camera3D
	if camera == null or _player == null:
		return
	var from: Vector3 = camera.global_position
	var to: Vector3 = from - camera.global_basis.z * WALL_CHECK_LENGTH
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var target: float = 0.0
	if not hit.is_empty():
		var dist: float = from.distance_to(hit["position"] as Vector3)
		target = clampf((WALL_CHECK_LENGTH - dist) / 0.5, 0.0, 1.0)
	_wall_factor = move_toward(_wall_factor, target, 0.1)


## Tweens the hand to a named pose. Returns the tween so callers can chain on it.
func go(pose: StringName, seconds: float) -> Tween:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var data: Dictionary = POSES[pose]
	_away = pose == &"rest"
	_model.visible = true
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", data["pos"] as Vector3, seconds)
	_tween.tween_property(self, "rotation", _deg(data["rot"] as Vector3), seconds)
	_tween.tween_property(self, "curl", data["curl"] as float, seconds)
	if _away:
		_tween.chain().tween_callback(func() -> void:
			if _away:
				_model.visible = false)
	return _tween


## Where the carried item's centre should be, in world space.
func anchor_position() -> Vector3:
	return _anchor.global_position


## The same point as `anchor_position()`, as if `near_scale` were 1 (what the item has to follow).
func anchor_position_unscaled() -> Vector3:
	var camera: Camera3D = get_parent() as Camera3D
	if camera == null or is_equal_approx(near_scale, 1.0):
		return _anchor.global_position
	var local: Vector3 = camera.global_transform.affine_inverse() * _anchor.global_position
	return camera.global_transform * (local / near_scale)


## Shows the hand instantly at `pose` (e.g. coming up from the bag).
func appear_at(pose: StringName) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_snap_to(pose)
	_away = false
	_model.visible = true


func _snap_to(pose: StringName) -> void:
	var data: Dictionary = POSES[pose]
	position = data["pos"] as Vector3
	rotation = _deg(data["rot"] as Vector3)
	curl = data["curl"] as float


func _add_joint(node_name: String, max_deg: float) -> void:
	var node: Node3D = _model.find_child(node_name, true, false) as Node3D
	if node != null:
		_joints.append({"node": node, "rest": node.basis, "max_deg": max_deg})


func _apply_curl() -> void:
	for joint: Dictionary in _joints:
		var node: Node3D = joint["node"] as Node3D
		var angle: float = -deg_to_rad((joint["max_deg"] as float) * curl)
		node.basis = (joint["rest"] as Basis) * Basis(Vector3.RIGHT, angle)


func _deg(v: Vector3) -> Vector3:
	return Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z))


func _find_player() -> CharacterBody3D:
	var node: Node = get_parent()
	while node != null and not node is CharacterBody3D:
		node = node.get_parent()
	return node as CharacterBody3D
