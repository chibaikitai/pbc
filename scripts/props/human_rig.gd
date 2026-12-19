class_name HumanRig
extends RefCounted
## Poses the small skeleton of the low-poly people (assets/models/people/*.glb, made by
## docs/models/make_people.py): walk cycle, crouch and "cover the head" (quake).
## Pedestrians in the gym shelter also sit on the floor (apply_sit).
## Used by PlayerAvatar (the mirror body) and Pedestrian. No AnimationPlayer: the
## bones are set directly, a few quaternions per frame.
##
## Bone rests are pure translations and the model faces +Z, so a rotation about +X by a
## positive angle swings a hanging limb backwards (-Z) and leans the spine / head forward.

const BONE_NAMES: Array[StringName] = [
	&"Hips", &"Spine", &"Head", &"UpperArmL", &"ForearmL", &"UpperArmR", &"ForearmR",
	&"ThighL", &"ShinL", &"ThighR", &"ShinR",
]
## How far the hips drop in a full crouch (metres).
const CROUCH_DROP: float = 0.55
## How far the hips drop to sit on a gym mat (the thighs rest on a mat top 8 cm up).
const SIT_DROP: float = 0.71
## Sitting styles for apply_sit().
enum SitStyle { KNEES_UP, LEGS_OUT }

var skeleton: Skeleton3D = null
var _bones: Dictionary[StringName, int] = {}
var _hips_rest: Vector3 = Vector3.ZERO


## Finds the Skeleton3D under `model` (an instanced people glb). False if there is none.
func setup(model: Node) -> bool:
	skeleton = null
	_bones.clear()
	if model == null:
		return false
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	skeleton = found[0] as Skeleton3D
	for bone_name: StringName in BONE_NAMES:
		_bones[bone_name] = skeleton.find_bone(bone_name)
	var hips: int = _bones[&"Hips"]
	if hips >= 0:
		_hips_rest = skeleton.get_bone_rest(hips).origin
	return true


## Puts every mesh under `model` on the given render layers and turns its shadows off.
static func set_layers(model: Node, layers: int) -> void:
	if model == null:
		return
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var geom: GeometryInstance3D = node as GeometryInstance3D
		geom.layers = layers
		geom.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Gives every mesh under `model` the people material (assets/materials/person*.tres).
static func set_material(model: Node, material: Material) -> void:
	if model == null:
		return
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).material_override = material


## walk_phase: radians of the stride cycle; walk: 0..1 stride size; crouch: 0..1;
## cover: 0..1 arms over the head; head_pitch: radians, positive = look up;
## head_yaw: radians, positive = turn the head to the left (looking around).
func apply(walk_phase: float, walk: float, crouch: float, cover: float, head_pitch: float,
		head_yaw: float = 0.0) -> void:
	if skeleton == null:
		return
	var s: float = sin(walk_phase) * walk
	var lift: float = absf(cos(walk_phase)) * walk
	var stand: float = 1.0 - crouch

	# Legs: thighs swing opposite each other, the knee of the back leg bends.
	var thigh_swing: float = 0.42 * s * stand
	var knee_l: float = (0.55 * maxf(0.0, -cos(walk_phase + 0.6))) * walk * stand
	var knee_r: float = (0.55 * maxf(0.0, cos(walk_phase + 0.6))) * walk * stand
	_rot(&"ThighL", -thigh_swing - 1.7 * crouch)
	_rot(&"ThighR", thigh_swing - 1.7 * crouch)
	_rot(&"ShinL", knee_l + 2.3 * crouch)
	_rot(&"ShinR", knee_r + 2.3 * crouch)

	# Hips: drop when crouching, bob a little with the stride.
	var hips: int = _bones.get(&"Hips", -1)
	if hips >= 0:
		var drop: float = CROUCH_DROP * crouch + 0.025 * (1.0 - lift) * walk * stand
		skeleton.set_bone_pose_position(hips, _hips_rest + Vector3(0.0, -drop, 0.04 * crouch))
		skeleton.set_bone_pose_rotation(hips, Quaternion(Vector3.UP, 0.08 * s))

	# Spine leans forward in a crouch; head counters the lean and follows the pitch.
	_rot(&"Spine", 0.04 * walk + 0.5 * crouch + 0.15 * cover)
	var head: int = _bones.get(&"Head", -1)
	if head >= 0:
		skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, head_yaw)
				* Quaternion(Vector3.RIGHT, -0.3 * crouch + 0.45 * cover - head_pitch))

	# Arms: swing opposite the legs; in cover they go up over the head.
	var arm_swing: float = 0.38 * s * stand * (1.0 - cover)
	var elbow: float = -0.15 - 0.25 * walk
	_arm(&"UpperArmL", &"ForearmL", arm_swing, elbow, cover, 1.0)
	_arm(&"UpperArmR", &"ForearmR", -arm_swing, elbow, cover, -1.0)


func _arm(upper: StringName, fore: StringName, swing: float, elbow: float, cover: float, side: float) -> void:
	var up_idx: int = _bones.get(upper, -1)
	var fore_idx: int = _bones.get(fore, -1)
	if up_idx >= 0:
		var x: float = lerpf(swing, -2.75, cover)
		var z: float = side * lerpf(0.06, 0.25, cover)
		skeleton.set_bone_pose_rotation(up_idx, Quaternion.from_euler(Vector3(x, 0.0, z)))
	if fore_idx >= 0:
		var bend: float = lerpf(elbow, -1.75, cover)
		var twist: float = side * -0.6 * cover
		skeleton.set_bone_pose_rotation(fore_idx, Quaternion.from_euler(Vector3(bend, 0.0, twist)))


func _rot(bone_name: StringName, angle: float) -> void:
	var idx: int = _bones.get(bone_name, -1)
	if idx >= 0:
		skeleton.set_bone_pose_rotation(idx, Quaternion(Vector3.RIGHT, angle))


## Sitting on the floor: amount 0 = standing .. 1 = seated (blends the hips down and the
## legs round, so the same call shows them sitting down). style: SitStyle.KNEES_UP (knees
## drawn up, arms round them) or SitStyle.LEGS_OUT (legs out in front, leaning back on the
## hands). head_yaw turns the head (looking around); breath 0..1 is a slow idle sway.
func apply_sit(amount: float, style: int, head_yaw: float = 0.0, breath: float = 0.0) -> void:
	if skeleton == null:
		return
	var a: float = clampf(amount, 0.0, 1.0)
	var knees_up: bool = style == SitStyle.KNEES_UP
	var thigh: float = (-2.5 if knees_up else -1.57) * a
	var shin: float = (2.05 if knees_up else 0.0) * a
	if not knees_up:
		# Half way down the knees bend like a crouch, then the legs straighten out.
		shin = 1.6 * sin(a * PI)
	var splay: float = (0.1 if knees_up else 0.06) * a
	_rot_xz(&"ThighL", thigh, splay)
	_rot_xz(&"ThighR", thigh, -splay)
	_rot(&"ShinL", shin)
	_rot(&"ShinR", shin)

	var hips: int = _bones.get(&"Hips", -1)
	if hips >= 0:
		skeleton.set_bone_pose_position(hips, _hips_rest + Vector3(0.0, -SIT_DROP * a, 0.0))
		skeleton.set_bone_pose_rotation(hips, Quaternion.IDENTITY)

	var lean: float = (0.32 if knees_up else -0.38) + 0.03 * breath
	_rot(&"Spine", lean * a)
	var head: int = _bones.get(&"Head", -1)
	if head >= 0:
		var pitch: float = (-0.3 if knees_up else 0.22) * a
		skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, head_yaw) * Quaternion(Vector3.RIGHT, pitch))

	# Arms: round the knees, or back with the hands on the floor behind the hips.
	var upper: float = (-0.75 if knees_up else 0.68) * a
	var spread: float = (-0.1 if knees_up else 0.3) * a
	var fore: float = (-1.0 if knees_up else 0.05) * a
	for side: float in [1.0, -1.0]:
		var up_idx: int = _bones.get(&"UpperArmL" if side > 0.0 else &"UpperArmR", -1)
		var fore_idx: int = _bones.get(&"ForearmL" if side > 0.0 else &"ForearmR", -1)
		if up_idx >= 0:
			skeleton.set_bone_pose_rotation(up_idx, Quaternion.from_euler(Vector3(upper, 0.0, side * (0.06 + spread))))
		if fore_idx >= 0:
			# Knees up: the forearms swing in to meet in front of the shins.
			var twist: float = -side * (0.9 if knees_up else 0.0) * a
			skeleton.set_bone_pose_rotation(fore_idx, Quaternion.from_euler(Vector3(-0.15 + fore, twist, 0.0)))


func _rot_xz(bone_name: StringName, x: float, z: float) -> void:
	var idx: int = _bones.get(bone_name, -1)
	if idx >= 0:
		skeleton.set_bone_pose_rotation(idx, Quaternion.from_euler(Vector3(x, 0.0, z)))
