class_name ExplorationUI
extends Node
## Owns the always-visible shortcut bar and the Profile / Bag / Guide overlays.
## Opening an overlay freezes the player and frees the mouse; it never changes the game phase.

@export var player: CharacterBody3D

@onready var shortcut_bar: Control = %ShortcutBar
@onready var shortcut_label: Label = %ShortcutLabel
@onready var profile_overlay: OverlayScreen = %ProfileOverlay
@onready var bag_overlay: OverlayScreen = %BagOverlay
@onready var guide_overlay: OverlayScreen = %GuideOverlay

var _overlays: Dictionary = {}
var _active_action: StringName = &""
var _switching: bool = false
var _bag_hint_shown: bool = true
## Set by the level controller: returns the ScreenTexts key of the current mission screen, or &""
## when there is none yet. [M] inside an overlay jumps to that screen.
var mission_key_provider: Callable


func _ready() -> void:
	_overlays = {
		&"profile_toggle": profile_overlay,
		&"bag_toggle": bag_overlay,
		&"guide_toggle": guide_overlay,
	}
	for overlay: OverlayScreen in _overlays.values():
		overlay.closed.connect(_on_overlay_closed)
	bag_overlay.packing_finished.connect(_on_packing_finished)
	_update_shortcut_text()


func _process(_delta: float) -> void:
	# Show the hint bar only while exploring (or while one of our overlays is open).
	shortcut_bar.visible = _active_action != &"" or _can_open_overlay()
	_update_shortcut_text()


## The [B] Bag hint only appears once the player has the backpack (the same rule as the bag key).
func _update_shortcut_text() -> void:
	var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
	var has_bag: bool = inventory != null and inventory.has_backpack
	if has_bag == _bag_hint_shown:
		return
	_bag_hint_shown = has_bag
	if has_bag:
		shortcut_label.text = GameText.format("screen.shortcut_bar", [
			InputLabels.for_action(&"profile_toggle"),
			InputLabels.for_action(&"bag_toggle"),
			InputLabels.for_action(&"guide_toggle"),
			InputLabels.for_action(&"mission_review"),
			InputLabels.for_action(&"phone_toggle"),
		])
	else:
		shortcut_label.text = GameText.format("screen.shortcut_bar_no_bag", [
			InputLabels.for_action(&"profile_toggle"),
			InputLabels.for_action(&"guide_toggle"),
			InputLabels.for_action(&"mission_review"),
			InputLabels.for_action(&"phone_toggle"),
		])


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	# [M] inside Profile / Bag / Guide jumps to the mission screen (it is the fourth screen of the group).
	if event.is_action_pressed(&"mission_review") and _active_action != &"":
		_switch_overlay_to_mission()
		return
	for action: StringName in _overlays:
		if not event.is_action_pressed(action):
			continue
		if action == &"bag_toggle":
			var inventory: PackingInventory = get_tree().get_first_node_in_group(&"packing_inventory") as PackingInventory
			if inventory == null or not inventory.has_backpack:
				return
		if _active_action == action:
			get_viewport().set_input_as_handled()
			_overlays[action].close()
		elif _is_reviewing_mission():
			# From the mission screen opened with [M] straight to an overlay.
			get_viewport().set_input_as_handled()
			_flow().leave_mission_review()
			_open(action)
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


func _flow() -> ScreenFlow:
	return get_tree().current_scene.get_node_or_null("ScreenFlow") as ScreenFlow


func _is_reviewing_mission() -> bool:
	var flow: ScreenFlow = _flow()
	return is_instance_valid(flow) and flow.is_reviewing_mission()


## The overlay closes without freeing the player and the mission screen opens in its place.
func _switch_overlay_to_mission() -> void:
	var flow: ScreenFlow = _flow()
	if not is_instance_valid(flow) or not mission_key_provider.is_valid():
		return
	var key: StringName = mission_key_provider.call()
	if key == &"" or not flow.can_review_from_overlay(key):
		return
	get_viewport().set_input_as_handled()
	_switching = true
	_overlays[_active_action].close()
	_switching = false
	_active_action = &""
	# The mission screen keeps the mouse captured, as when it opens from the game.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	flow.review_mission(key, true)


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


func _on_overlay_closed() -> void:
	if _switching:
		return
	_active_action = &""
	player.can_move = true
	# In the browser the pointer can only be re-locked by a click; player.gd already handles that.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_packing_finished() -> void:
	_active_action = &""
	var flow: ScreenFlow = get_tree().current_scene.get_node_or_null("ScreenFlow") as ScreenFlow
	if is_instance_valid(flow):
		flow.show_preparation_result()
