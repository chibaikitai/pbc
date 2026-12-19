class_name HumanRig
extends RefCounted
## Poses the small skeleton of the low-poly people (assets/models/people/*.glb, made by
## docs/models/make_people.py): walk cycle (blending into a running gait), crouch and
## "cover the head" (quake).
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
## Hip height of an adult model (make_people.py); children are scaled down from it.
const ADULT_HIPS_Y: float = 0.92
## Running gait (apply's `run`), radians and metres: forward lean of the spine, how high
## the front thigh comes up, how far the back thigh pushes off, the knee bend in stance and
## the extra back-kick of the swinging shin, the arm swing (with a forward bias) and the
## elbow bend, the hips' bounce (flight phase) and how far they sink at mid-stance.
const RUN_LEAN: float = 0.23
const RUN_KNEE_LIFT: float = 1.05
const RUN_PUSH_OFF: float = 0.5
const RUN_KNEE_STANCE: float = 0.3
const RUN_BACK_KICK: float = 1.75
const RUN_ARM_SWING: float = 0.85
const RUN_ARM_FORWARD: float = 0.2
const RUN_ELBOW: float = 1.55
const RUN_BOUNCE: float = 0.09
const RUN_SINK: float = 0.03
## Sitting styles for apply_sit().
enum SitStyle { KNEES_UP, LEGS_OUT }
## Right arm pose while carrying an item: upper arm raised forward, elbow bent.
const HOLD_UPPER_ARM: float = -1.3
const HOLD_ELBOW: float = -0.1

var skeleton: Skeleton3D = null
var _bones: Dictionary[StringName, int] = {}
var _hips_rest: Vector3 = Vector3.ZERO
## Size of the model against an adult (hips 0.92 m up): children are about 0.66. The
## crouch and sit drops are scaled by it so a child does not sink into the ground.
var body_scale: float = 1.0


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
		body_scale = _hips_rest.y / ADULT_HIPS_Y if _hips_rest.y > 0.0 else 1.0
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
	# find_children skips `model` itself: a held shelf item whose root is a bare mesh (the plush)
	# would keep its first-person layer and show up a second time in the player's own view.
	var geoms: Array[Node] = model.find_children("*", "GeometryInstance3D", true, false)
	if model is GeometryInstance3D:
		geoms.append(model)
	for node: Node in geoms:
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
## run: 0 walking gait .. 1 running gait (see the RUN_* constants), blended smoothly.
## hold: 0..1 the right arm is raised in front of the body, as if carrying something.
func apply(walk_phase: float, walk: float, crouch: float, cover: float, head_pitch: float,
		head_yaw: float = 0.0, run: float = 0.0, hold: float = 0.0) -> void:
	if skeleton == null:
		return
	var s: float = sin(walk_phase) * walk
	var c: float = cos(walk_phase)
	var lift: float = absf(c) * walk
	var stand: float = 1.0 - crouch
	var r: float = clampf(run, 0.0, 1.0) * walk * stand

	# Legs: thighs swing opposite each other, the knee of the back leg bends. Running: the
	# front knee comes up high, the back leg pushes off further, and the shin of the leg
	# swinging forward kicks up behind (the left leg swings forward while cos > 0).
	var thigh_swing: float = 0.42 * s * stand
	var knee_l: float = (0.55 * maxf(0.0, -cos(walk_phase + 0.6))) * walk * stand
	var knee_r: float = (0.55 * maxf(0.0, cos(walk_phase + 0.6))) * walk * stand
	var sl: float = sin(walk_phase)
	var run_thigh_l: float = -RUN_KNEE_LIFT * maxf(0.0, sl) + RUN_PUSH_OFF * maxf(0.0, -sl)
	var run_thigh_r: float = -RUN_KNEE_LIFT * maxf(0.0, -sl) + RUN_PUSH_OFF * maxf(0.0, sl)
	var run_knee_l: float = RUN_KNEE_STANCE + RUN_BACK_KICK * pow(maxf(0.0, cos(walk_phase - 0.35)), 1.5)
	var run_knee_r: float = RUN_KNEE_STANCE + RUN_BACK_KICK * pow(maxf(0.0, -cos(walk_phase - 0.35)), 1.5)
	_rot(&"ThighL", lerpf(-thigh_swing, run_thigh_l, r) - 1.7 * crouch)
	_rot(&"ThighR", lerpf(thigh_swing, run_thigh_r, r) - 1.7 * crouch)
	_rot(&"ShinL", lerpf(knee_l, run_knee_l, r) + 2.3 * crouch)
	_rot(&"ShinR", lerpf(knee_r, run_knee_r, r) + 2.3 * crouch)

	# Hips: drop when crouching, bob a little with the stride. Running: they bounce, lowest
	# at mid-stance (legs together) and highest in the flight between steps (legs apart),
	# where the feet leave the ground.
	var hips: int = _bones.get(&"Hips", -1)
	if hips >= 0:
		var drop: float = CROUCH_DROP * body_scale * crouch + 0.025 * (1.0 - lift) * walk * stand * (1.0 - r)
		var bounce: float = r * (RUN_BOUNCE * pow(absf(sl), 2.0) - RUN_SINK)
		skeleton.set_bone_pose_position(hips, _hips_rest + Vector3(0.0, bounce - drop, 0.04 * crouch))
		skeleton.set_bone_pose_rotation(hips, Quaternion(Vector3.UP, (0.08 + 0.06 * r) * s))

	# Spine leans forward in a crouch and when running; the head counters the lean and
	# follows the pitch.
	_rot(&"Spine", 0.04 * walk + RUN_LEAN * r + 0.5 * crouch + 0.15 * cover)
	var head: int = _bones.get(&"Head", -1)
	if head >= 0:
		skeleton.set_bone_pose_rotation(head, Quaternion(Vector3.UP, head_yaw)
				* Quaternion(Vector3.RIGHT, -0.3 * crouch - 0.6 * RUN_LEAN * r + 0.45 * cover - head_pitch))

	# Arms: swing opposite the legs; in cover they go up over the head. Running: elbows
	# bent about 90 degrees, pumping hard forward and back. Holding: the right arm is raised.
	var arms: float = stand * (1.0 - cover)
	var arm_l: float = lerpf(0.38 * s, RUN_ARM_SWING * s - RUN_ARM_FORWARD * walk, r) * arms
	var arm_r: float = lerpf(-0.38 * s, -RUN_ARM_SWING * s - RUN_ARM_FORWARD * walk, r) * arms
	var elbow: float = lerpf(-0.15 - 0.25 * walk, -RUN_ELBOW, r)
	_arm(&"UpperArmL", &"ForearmL", arm_l, elbow, cover, 1.0)
	_arm(&"UpperArmR", &"ForearmR", arm_r, elbow, cover, -1.0, hold * (1.0 - cover))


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
		skeleton.set_bone_pose_position(hips, _hips_rest + Vector3(0.0, -SIT_DROP * body_scale * a, 0.0))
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
