class_name ExplorationUI
extends Node
## Owns the always-visible shortcut bar and the Profile / Bag / Guide overlays.
## Opening an overlay freezes the player and frees the mouse; it never changes the game phase.

@export var player: CharacterBody3D

@onready var shortcut_bar: Control = %ShortcutBar
@onready var shortcut_label: Label = %ShortcutLabel
@onready var profile_overlay: PlaceholderOverlay = %ProfileOverlay
@onready var bag_overlay: PlaceholderOverlay = %BagOverlay
@onready var guide_overlay: PlaceholderOverlay = %GuideOverlay

var _overlays: Dictionary = {}
const OVERLAY_NAMES: Dictionary = {
	&"profile_toggle": "Profile",
	&"bag_toggle": "Bag",
	&"guide_toggle": "Guide",
}

var _active_action: StringName = &""
var _switching: bool = false


func _ready() -> void:
	_overlays = {
		&"profile_toggle": profile_overlay,
		&"bag_toggle": bag_overlay,
		&"guide_toggle": guide_overlay,
	}
	for overlay: PlaceholderOverlay in _overlays.values():
		overlay.closed.connect(_on_overlay_closed)
	_update_overlay_hints()
	shortcut_label.text = "[%s] Profile    [%s] Bag    [%s] Guide" % [
		InputLabels.for_action(&"profile_toggle"),
		InputLabels.for_action(&"bag_toggle"),
		InputLabels.for_action(&"guide_toggle"),
	]


func _process(_delta: float) -> void:
	# Show the hint bar only while exploring (or while one of our overlays is open).
	shortcut_bar.visible = _active_action != &"" or _can_open_overlay()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	for action: StringName in _overlays:
		if not event.is_action_pressed(action):
			continue
		if _active_action == action:
			get_viewport().set_input_as_handled()
			_overlays[action].close()
		elif _active_action != &"":
			# Jump straight to another overlay without releasing the player in between.
			get_viewport().set_input_as_handled()
			_switching = true
			_overlays[_active_action].close()
			_switching = false
			_open(action)
		elif _can_open_overlay():
			get_viewport().set_input_as_handled()
			_open(action)
		return


func _can_open_overlay() -> bool:
	if not is_instance_valid(player):
		return false
	# can_move is false while the bag packing UI or the debrief is up.
	return player.can_move and GameState.current_phase != GameState.Phase.QUAKE


func _open(action: StringName) -> void:
	_active_action = action
	player.can_move = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_overlays[action].open()


func _update_overlay_hints() -> void:
	for action: StringName in _overlays:
		var parts: PackedStringArray = ["Press [%s] again to close" % InputLabels.for_action(action)]
		for other: StringName in OVERLAY_NAMES:
			if other != action:
				parts.append("[%s] %s" % [InputLabels.for_action(other), OVERLAY_NAMES[other]])
		_overlays[action].set_hint("    ".join(parts))


func _on_overlay_closed() -> void:
	if _switching:
		return
	_active_action = &""
	player.can_move = true
	# In the browser the pointer can only be re-locked by a click; player.gd already handles that.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
