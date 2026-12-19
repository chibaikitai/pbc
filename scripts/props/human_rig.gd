class_name HumanRig
extends RefCounted
## Poses the small skeleton of the low-poly people (assets/models/people/*.glb, made by
## docs/models/make_people.py): walk cycle, crouch and "cover the head" (quake).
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
## Right arm pose while carrying an item: upper arm raised forward, elbow bent.
const HOLD_UPPER_ARM: float = -1.3
const HOLD_ELBOW: float = -0.1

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


## World position of a point `local_offset` away from a bone (e.g. the hand beyond the forearm).
func bone_point(bone_name: StringName, local_offset: Vector3) -> Vector3:
	var idx: int = _bones.get(bone_name, -1)
	if skeleton == null or idx < 0:
		return Vector3.ZERO
	return skeleton.global_transform * (skeleton.get_bone_global_pose(idx) * local_offset)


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
## head_yaw: radians, positive = turn the head to the left (looking around);
## hold: 0..1 the right arm is raised in front of the body, as if carrying something.
func apply(walk_phase: float, walk: float, crouch: float, cover: float, head_pitch: float,
		head_yaw: float = 0.0, hold: float = 0.0) -> void:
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
	_arm(&"UpperArmR", &"ForearmR", -arm_swing, elbow, cover, -1.0, hold * (1.0 - cover))


func _arm(upper: StringName, fore: StringName, swing: float, elbow: float, cover: float, side: float,
		hold: float = 0.0) -> void:
	var up_idx: int = _bones.get(upper, -1)
	var fore_idx: int = _bones.get(fore, -1)
	if up_idx >= 0:
		var x: float = lerpf(lerpf(swing, -2.75, cover), HOLD_UPPER_ARM, hold)
		var z: float = side * lerpf(0.06, 0.25, cover)
		skeleton.set_bone_pose_rotation(up_idx, Quaternion.from_euler(Vector3(x, 0.0, z)))
	if fore_idx >= 0:
		var bend: float = lerpf(lerpf(elbow, -1.75, cover), HOLD_ELBOW, hold)
		var twist: float = side * -0.6 * cover
		skeleton.set_bone_pose_rotation(fore_idx, Quaternion.from_euler(Vector3(bend, 0.0, twist)))


func _rot(bone_name: StringName, angle: float) -> void:
	var idx: int = _bones.get(bone_name, -1)
	if idx >= 0:
		skeleton.set_bone_pose_rotation(idx, Quaternion(Vector3.RIGHT, angle))
