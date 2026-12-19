class_name TitleScreen
extends CanvasLayer
## Screen 01 (#2): the title screen, shown over the live apartment view at the start of a run.
## Two actions: Game Start and How to Play Guide. The guide (Screen 02) is the same
## GuideScreen scene the player opens in game with [G]; here the title opens and closes it,
## and closing it brings the title menu back.
## It never reads GameState, never freezes the player and never loads scenes: it only reports
## start_pressed. ScreenFlow resets the run and opens Screen 03 (Mission 1 introduction).
##
## Keyboard: Up / Down (or W / S) choose, Enter / Space / E select, G opens the guide.
## The guide closes with Escape, G, E, Enter, Space, Backspace or a click.
## While the title is open it consumes every key, so no game key (F5 quake, F6 / F7 / F9 / F10, phone,
## overlays, interact) acts behind it.

signal start_pressed

@onready var label_chip: Label = %LabelChip
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
## The title text, actions and hint; hidden while the guide is open.
@onready var menu: Control = %Menu
@onready var trace: Control = %Trace
@onready var start_button: Button = %StartButton
@onready var guide_button: Button = %GuideButton
@onready var name_label: Label = %NameLabel
## The character's name (optional; the monologue box shows it). ScreenFlow reads it on Game Start.
@onready var name_field: LineEdit = %NameField
@onready var hint_label: Label = %HintLabel
@onready var guide_screen: GuideScreen = %GuideScreen

## Longest name, in characters.
const NAME_MAX_LENGTH: int = 16
## Besides letters and digits, a name may hold these. Only plain Latin characters: the web build's
## built-in font has no glyphs for anything else (docs/GODOT_RULES.md).
const NAME_EXTRA_CHARS: String = " .-'"

## The highlighted action. Kept here (not only as GUI focus) so keys and tests work the same.
var _selected: Button = null


## `text` without the characters a name may not hold, cut to NAME_MAX_LENGTH.
static func sanitize_name(text: String) -> String:
	var result: String = ""
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		var ch: String = text[i]
		var is_letter: bool = (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		var is_digit: bool = code >= 48 and code <= 57
		if is_letter or is_digit or NAME_EXTRA_CHARS.contains(ch):
			result += ch
	return result.substr(0, NAME_MAX_LENGTH)


## The finished name: sanitized and without spaces at the ends ("" when nothing was typed).
static func clean_name(text: String) -> String:
	return sanitize_name(text).strip_edges()


func _ready() -> void:
	visible = false
	label_chip.text = GameText.get_text("screen.title.label")
	title_label.text = GameText.get_text("screen.title.title")
	subtitle_label.text = GameText.get_text("screen.title.subtitle")
	start_button.text = GameText.get_text("screen.title.start")
	guide_button.text = GameText.get_text("screen.title.guide")
	name_label.text = GameText.get_text("screen.title.name_label")
	name_field.placeholder_text = GameText.get_text("screen.title.name_placeholder")
	name_field.max_length = NAME_MAX_LENGTH
	name_field.text_changed.connect(_on_name_changed)
	name_field.text_submitted.connect(_on_name_submitted)
	hint_label.text = GameText.format("screen.title.choose_hint", [
		InputLabels.for_action(&"ui_up"),
		InputLabels.for_action(&"ui_down"),
		InputLabels.for_action(&"ui_accept"),
	])
	start_button.pressed.connect(_on_start_button_pressed)
	guide_button.pressed.connect(open_guide)
	# The mouse and the keyboard share one highlight: hovering a button selects it.
	start_button.mouse_entered.connect(_on_start_mouse_entered)
	guide_button.mouse_entered.connect(_on_guide_mouse_entered)
	start_button.focus_entered.connect(_on_start_hovered)
	guide_button.focus_entered.connect(_on_guide_hovered)
	guide_screen.closed.connect(_on_guide_closed)


## Shows the title menu with Game Start selected.
func open() -> void:
	guide_screen.close()
	_show_menu(true)
	visible = true
	_select(start_button)


func close() -> void:
	guide_screen.close()
	visible = false


func is_open() -> bool:
	return visible


## Screen 02: the How to Play guide, over the title.
func open_guide() -> void:
	if not visible or guide_screen.is_open():
		return
	_show_menu(false)
	guide_screen.open()


func close_guide() -> void:
	guide_screen.close()


func is_guide_open() -> bool:
	return guide_screen.is_open()


## The highlighted action button (null while the cursor is in the name field).
func selected_button() -> Button:
	return _selected


## What the player typed as the character's name ("" if nothing).
func entered_name() -> String:
	return clean_name(name_field.text)


## Fills the name field (ScreenFlow passes the last name back in; no GameState read here).
func set_name_text(text: String) -> void:
	name_field.text = sanitize_name(text)
	name_field.caret_column = name_field.text.length()


func is_name_field_focused() -> bool:
	return name_field.has_focus()


## Reacts to one input event as if it came from the player (also used by tests).
func handle_event(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if guide_screen.is_open():
		_handle_guide_event(event)
	else:
		_handle_menu_event(event)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton:
		# A click anywhere on the guide closes it; clicks on the menu go to the buttons.
		if event.is_pressed() and guide_screen.is_open():
			get_viewport().set_input_as_handled()
			close_guide()
		return
	if event is InputEventKey and name_field.has_focus() and not guide_screen.is_open():
		# Typing a name: every key goes to the field (W, S, E, G are letters here), except
		# Down / Escape which leave it. Keys the field does not use stop in _unhandled_input.
		# The key-up of Up / Down / Escape must not reach the field either (it ends typing mode).
		if event.is_action(&"ui_down") or event.is_action(&"ui_cancel") or event.is_action(&"ui_up"):
			get_viewport().set_input_as_handled()
			if event.is_pressed() and not event.is_action(&"ui_up"):
				_select(start_button)
		return
	if event is InputEventKey or event is InputEventJoypadButton:
		# Nothing behind the title may react to a key (F5, phone, overlays, interact).
		get_viewport().set_input_as_handled()
		handle_event(event)


## Keys the name field did not use must still not reach the game behind the title (F5, phone...).
func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey:
		get_viewport().set_input_as_handled()


func _handle_guide_event(event: InputEvent) -> void:
	for action: StringName in [&"ui_cancel", &"guide_toggle", &"interact", &"ui_accept", &"phone_back"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			close_guide()
			return


func _handle_menu_event(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_forward"):
		if _selected == guide_button:
			_select(start_button)
		else:
			_select_name_field()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_back"):
		_select(guide_button)
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		if _selected == guide_button:
			open_guide()
		else:
			_on_start_button_pressed()
	elif event.is_action_pressed(&"guide_toggle"):
		open_guide()


func _show_menu(shown: bool) -> void:
	menu.visible = shown
	trace.visible = shown


func _select_name_field() -> void:
	_selected = null
	if name_field.is_inside_tree():
		# edit(): focus AND typing mode (a plain grab_focus() leaves the field ignoring keys).
		# Two frames later: inside the key press that moved here, the field leaves typing mode again.
		_start_typing_later()


func _start_typing_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if visible and _selected == null and name_field.is_inside_tree():
		name_field.edit()


func _on_name_changed(text: String) -> void:
	var clean: String = sanitize_name(text)
	if clean != text:
		name_field.text = clean
		name_field.caret_column = clean.length()


## Enter in the name field: on to Game Start (Enter again starts).
func _on_name_submitted(_text: String) -> void:
	_select(start_button)


func _select(button: Button) -> void:
	_selected = button
	if name_field.is_inside_tree() and name_field.has_focus():
		name_field.release_focus()
	if button.is_inside_tree() and not button.has_focus():
		button.grab_focus()


## Hovering never pulls the cursor out of the name field while the player types.
func _on_start_mouse_entered() -> void:
	if not name_field.has_focus():
		_select(start_button)


func _on_guide_mouse_entered() -> void:
	if not name_field.has_focus():
		_select(guide_button)


func _on_start_hovered() -> void:
	_select(start_button)


func _on_guide_hovered() -> void:
	_select(guide_button)


func _on_guide_closed() -> void:
	# Back to the title, with the guide action still selected.
	_show_menu(true)
	if visible:
		_select(guide_button)


func _on_start_button_pressed() -> void:
	if not visible or guide_screen.is_open():
		return
	start_pressed.emit()
