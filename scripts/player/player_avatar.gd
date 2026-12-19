class_name PlayerAvatar
extends Node3D
## The protagonist's body, seen ONLY in mirrors (scenes/player/player_avatar.tscn, a
## child of the Player at its feet). Its meshes are on render layer AVATAR_LAYER: the
## player's own Camera3D leaves that layer out of its cull_mask (so the body never gets
## in the first-person view), and MirrorCamera (scenes/props/mirror.tscn) includes it.
## It turns with the player (it is a child of the Player body), tilts its head with the
## camera pitch, swings its limbs while the player walks and squats when the player
## crouches. It switches to the coat look when GameState.wore_coat becomes true.

## Render layer 11 (bit value 1 << 10): mirror-only meshes.
const AVATAR_LAYER: int = 11
const AVATAR_LAYER_BIT: int = 1 << (AVATAR_LAYER - 1)
## Stride length in metres per walk cycle (2 pi of phase = two steps).
const STRIDE: float = 1.3
const STAND_HEAD_Y: float = 1.6
const CROUCH_HEAD_Y: float = 0.65
## Head height while ducking under the study desk (player.gd DUCK_HEAD_Y): the body goes into the
## cover pose (arms over the head) and sinks a little so it stays under the 0.66 m tabletop.
const DUCK_HEAD_Y: float = 0.42
const DUCK_SINK: float = 0.22
## Where the palm is, in the right forearm bone's space (the forearm hangs along -Y).
const HAND_OFFSET: Vector3 = Vector3(0.0, -0.3, 0.04)
const MATERIAL: Material = preload("res://assets/materials/person.tres")

## The GameState autoload. Found in _ready (read through the tree, not the autoload
## name, so unit tests can hand in their own instance).
var state: Node = null
var wearing_coat: bool = false
## Set by the player each frame through velocity; tests may drive it directly.
var walk_amount: float = 0.0
var crouch_amount: float = 0.0
## 0..1 between the normal crouch and ducking under the desk.
var duck_amount: float = 0.0
var _rest_y: float = 0.0
var walk_phase: float = 0.0
## 0..1: the right arm is raised because the player is carrying a shelf / item pickup.
var hold_amount: float = 0.0

var _rig_plain: HumanRig = HumanRig.new()
var _rig_coat: HumanRig = HumanRig.new()
var _player: CharacterBody3D = null
var _head: Node3D = null
## The avatar's own copy of the carried item, held in its raised right hand (mirror only).
var _held_copy: Node3D = null
var _copied_item: ShelfItemProp = null

@onready var plain_model: Node3D = $Model
@onready var coat_model: Node3D = $CoatModel


func _ready() -> void:
	_rest_y = position.y
	HumanRig.set_layers(plain_model, AVATAR_LAYER_BIT)
	HumanRig.set_layers(coat_model, AVATAR_LAYER_BIT)
	HumanRig.set_material(plain_model, MATERIAL)
	HumanRig.set_material(coat_model, MATERIAL)
	_rig_plain.setup(plain_model)
	_rig_coat.setup(coat_model)
	_player = get_parent() as CharacterBody3D
	if _player != null:
		_head = _player.get_node_or_null(^"Head") as Node3D
	if state == null and is_inside_tree():
		state = get_node_or_null(^"/root/GameState")
	if state != null and state.has_signal(&"state_changed"):
		state.connect(&"state_changed", _on_state_changed)
	_on_state_changed()


func _on_state_changed() -> void:
	var worn: bool = false
	if state != null:
		worn = state.get(&"wore_coat") == true
	set_coat(worn)


## Shows the coat model (true) or the indoor clothes (false).
func set_coat(on: bool) -> void:
	wearing_coat = on
	if plain_model == null:
		return
	plain_model.visible = not on
	coat_model.visible = on


func _process(delta: float) -> void:
	var pitch: float = 0.0
	if _player != null:
		var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
		walk_amount = move_toward(walk_amount, clampf(speed / 3.0, 0.0, 1.0), delta * 4.0)
		walk_phase = fmod(walk_phase + speed / STRIDE * PI * delta, TAU)
	if _head != null:
		pitch = _head.rotation.x
		var crouch_target: float = clampf(
			(STAND_HEAD_Y - _head.position.y) / (STAND_HEAD_Y - CROUCH_HEAD_Y), 0.0, 1.0)
		crouch_amount = crouch_target
		duck_amount = clampf((CROUCH_HEAD_Y - _head.position.y) / (CROUCH_HEAD_Y - DUCK_HEAD_Y), 0.0, 1.0)
		position.y = _rest_y - DUCK_SINK * duck_amount
	var holding: bool = ShelfItemProp.held != null
	hold_amount = move_toward(hold_amount, 1.0 if holding else 0.0, delta * 6.0)
	_active_rig().apply(walk_phase, walk_amount, crouch_amount, duck_amount, pitch * 0.6, 0.0, 0.0, hold_amount)
	_update_held_copy()


func _active_rig() -> HumanRig:
	return _rig_coat if wearing_coat else _rig_plain


## Shows a copy of the carried item in the avatar's hand. The real item is first-person only,
## so mirrors would otherwise show it floating next to the avatar.
func _update_held_copy() -> void:
	var item: ShelfItemProp = ShelfItemProp.held
	if item != _copied_item:
		if is_instance_valid(_held_copy):
			_held_copy.queue_free()
		_held_copy = null
		_copied_item = item
		if item != null and is_instance_valid(item.get_visual()):
			_held_copy = item.get_visual().duplicate() as Node3D
			for light: Node in _held_copy.find_children("*", "Light3D", true, false):
				light.queue_free()
			HumanRig.set_layers(_held_copy, AVATAR_LAYER_BIT)
			add_child(_held_copy)
			_held_copy.top_level = true
	if _held_copy == null:
		return
	var show: bool = item != null and item.in_hand() and hold_amount > 0.5
	_held_copy.visible = show
	if show:
		var basis: Basis = item.global_basis.orthonormalized()
		var hand: Vector3 = _active_rig().bone_point(&"ForearmR", HAND_OFFSET)
		_held_copy.global_transform = Transform3D(basis, hand + basis * item.get_visual().position)
