class_name TitleScreen
extends CanvasLayer
## Screen 01 (#2): the title screen, shown over the live apartment view at the start of a run.
## Three actions: Game Start, How to Play Guide and the language (English / Japanese). The guide (Screen 02) is the same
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
## The language button switched GameText's language (and saved it). Labels set once in _ready()
## still show the old language, so the level reloads itself (test_room.gd) and the title opens again.
signal language_changed

@onready var label_chip: Label = %LabelChip
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
## The title text, actions and hint; hidden while the guide is open.
@onready var menu: Control = %Menu
@onready var trace: Control = %Trace
@onready var start_button: Button = %StartButton
@onready var guide_button: Button = %GuideButton
@onready var language_button: Button = %LanguageButton
@onready var hint_label: Label = %HintLabel
@onready var guide_screen: GuideScreen = %GuideScreen

## The highlighted action. Kept here (not only as GUI focus) so keys and tests work the same.
var _selected: Button = null


func _ready() -> void:
	visible = false
	label_chip.text = GameText.get_text("screen.title.label")
	title_label.text = GameText.get_text("screen.title.title")
	subtitle_label.text = GameText.get_text("screen.title.subtitle")
	start_button.text = GameText.get_text("screen.title.start")
	guide_button.text = GameText.get_text("screen.title.guide")
	language_button.text = GameText.get_text("screen.title.language")
	hint_label.text = GameText.format("screen.title.choose_hint", [
		InputLabels.for_action(&"ui_up"),
		InputLabels.for_action(&"ui_down"),
		InputLabels.for_action(&"ui_accept"),
	])
	start_button.pressed.connect(_on_start_button_pressed)
	guide_button.pressed.connect(open_guide)
	language_button.pressed.connect(_on_language_pressed)
	# The mouse and the keyboard share one highlight: hovering a button selects it.
	start_button.mouse_entered.connect(_on_start_hovered)
	guide_button.mouse_entered.connect(_on_guide_hovered)
	language_button.mouse_entered.connect(_select.bind(language_button))
	start_button.focus_entered.connect(_on_start_hovered)
	guide_button.focus_entered.connect(_on_guide_hovered)
	language_button.focus_entered.connect(_select.bind(language_button))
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


## The highlighted action button.
func selected_button() -> Button:
	return _selected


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
	if event is InputEventKey or event is InputEventJoypadButton:
		# Nothing behind the title may react to a key (F5, phone, overlays, interact).
		get_viewport().set_input_as_handled()
		handle_event(event)


func _handle_guide_event(event: InputEvent) -> void:
	for action: StringName in [&"ui_cancel", &"guide_toggle", &"interact", &"ui_accept", &"phone_back"]:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			close_guide()
			return


func _handle_menu_event(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_forward"):
		_select(_neighbour(-1))
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_back"):
		_select(_neighbour(1))
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"interact"):
		if _selected == guide_button:
			open_guide()
		elif _selected == language_button:
			_on_language_pressed()
		else:
			_on_start_button_pressed()
	elif event.is_action_pressed(&"guide_toggle"):
		open_guide()


## The action above (-1) or below (+1) the highlighted one, stopping at the ends.
func _neighbour(step: int) -> Button:
	var buttons: Array[Button] = [start_button, guide_button, language_button]
	return buttons[clampi(buttons.find(_selected) + step, 0, buttons.size() - 1)]


func _show_menu(shown: bool) -> void:
	menu.visible = shown
	trace.visible = shown


func _select(button: Button) -> void:
	_selected = button
	if button.is_inside_tree() and not button.has_focus():
		button.grab_focus()


func _on_start_hovered() -> void:
	_select(start_button)


func _on_guide_hovered() -> void:
	_select(guide_button)


func _on_guide_closed() -> void:
	# Back to the title, with the guide action still selected.
	_show_menu(true)
	if visible:
		_select(guide_button)


func _on_language_pressed() -> void:
	if not visible or guide_screen.is_open():
		return
	GameText.set_language(GameText.next_language())
	language_changed.emit()


func _on_start_button_pressed() -> void:
	if not visible or guide_screen.is_open():
		return
	start_pressed.emit()
