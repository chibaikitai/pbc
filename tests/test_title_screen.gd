extends "res://tests/unit_test_base.gd"
## Screen 01 (#2): the title screen, its How to Play guide (Screen 02), and the flow rules
## around it (the title comes before Mission 1; Play Again skips it once).

const TitleScene: PackedScene = preload("res://scenes/ui/title_screen.tscn")
const ScreenFlowScript: GDScript = preload("res://scripts/world/screen_flow.gd")

var _start_count: int = 0


## Adds a node to the tree. The runner works in SceneTree._initialize(), before the root
## enters the tree, so _ready() may not have run yet: run it by hand in that case.
func _make_title() -> TitleScreen:
	_start_count = 0
	var title: TitleScreen = TitleScene.instantiate()
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(title)
	if not title.is_inside_tree():
		# Children first, as in the tree: the guide fills in its labels in its own _ready().
		title.get_node(^"Root/GuideScreen").notification(Node.NOTIFICATION_READY)
		title.notification(Node.NOTIFICATION_READY)
	title.start_pressed.connect(_on_start_pressed)
	return title


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _on_start_pressed() -> void:
	_start_count += 1


func _press(title: TitleScreen, action: StringName) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	title.handle_event(event)


func test_text_is_english_and_central() -> void:
	check_eq(GameText.get_text("screen.title.title"), "MOSHIMO", "game title")
	check_eq(GameText.get_text("screen.title.start"), "Game Start", "start action")
	check_eq(GameText.get_text("screen.title.guide"), "How to Play Guide", "guide action")
	check(GameText.get_text("screen.title.subtitle") != "", "subtitle exists")
	var title: TitleScreen = _make_title()
	check_eq(title.title_label.text, "MOSHIMO", "title label")
	check_eq(title.start_button.text, "Game Start", "start button")
	check_eq(title.guide_button.text, "How to Play Guide", "guide button")
	check(not title.subtitle_label.text.is_empty(), "subtitle label")
	check(not title.hint_label.text.contains("[["), "hint has no missing keys")
	check(title.guide_screen.hint_label.text.begins_with("[Escape]"), "guide hint says how to go back")
	check(not title.visible, "hidden until ScreenFlow opens it")
	_free(title)


func test_open_selects_game_start() -> void:
	var title: TitleScreen = _make_title()
	title.open()
	check(title.is_open(), "open")
	check(title.menu.visible, "menu shown")
	check(title.selected_button() == title.start_button, "Game Start selected first")
	_press(title, &"ui_down")
	check(title.selected_button() == title.guide_button, "Down selects the guide")
	_press(title, &"ui_up")
	check(title.selected_button() == title.start_button, "Up selects Game Start")
	_press(title, &"move_back")
	check(title.selected_button() == title.guide_button, "S also moves down")
	_free(title)


func test_game_start_reports_once() -> void:
	var title: TitleScreen = _make_title()
	title.open()
	_press(title, &"ui_accept")
	check_eq(_start_count, 1, "Enter on Game Start reports start_pressed")
	title.close()
	title.start_button.pressed.emit()
	check_eq(_start_count, 1, "no start while the title is closed")
	title.open()
	title.start_button.pressed.emit()
	check_eq(_start_count, 2, "clicking Game Start reports start_pressed")
	_free(title)


func test_guide_opens_and_returns_to_title() -> void:
	var title: TitleScreen = _make_title()
	title.open()
	_press(title, &"ui_down")
	_press(title, &"interact")
	check(title.is_guide_open(), "E on How to Play Guide opens Screen 02")
	check(not title.menu.visible, "the menu hides behind the guide")
	_press(title, &"ui_accept")
	check(not title.is_guide_open(), "Enter closes the guide")
	check(title.is_open() and title.menu.visible, "back on the title")
	check(title.selected_button() == title.guide_button, "the guide action stays selected")
	title.guide_button.pressed.emit()
	check(title.is_guide_open(), "clicking the guide button opens it")
	title.start_button.pressed.emit()
	check_eq(_start_count, 0, "Game Start does nothing while the guide is open")
	_press(title, &"ui_cancel")
	check(not title.is_guide_open() and title.menu.visible, "Escape goes back to the title")
	_press(title, &"guide_toggle")
	check(title.is_guide_open(), "G opens the guide from the title")
	_press(title, &"guide_toggle")
	check(not title.is_guide_open(), "G closes it again")
	_free(title)


func test_closing_the_title_closes_the_guide() -> void:
	var title: TitleScreen = _make_title()
	title.open()
	title.open_guide()
	title.close()
	check(not title.is_open() and not title.is_guide_open(), "nothing left on screen")
	title.open()
	check(not title.is_guide_open() and title.menu.visible, "reopens on the menu")
	_free(title)


func test_title_is_the_first_step() -> void:
	var flow: Node = ScreenFlowScript.new()
	check_eq(flow.get("start_step"), ScreenFlow.Step.TITLE, "a fresh start shows the title")
	flow.free()
	check_eq(ScreenFlow.first_step(ScreenFlow.Step.TITLE), ScreenFlow.Step.TITLE, "title by default")
	check_eq(ScreenFlow.first_step(ScreenFlow.Step.SAFETY_CHECK), ScreenFlow.Step.SAFETY_CHECK,
			"a debug start step is kept")


func test_play_again_skips_the_title_once() -> void:
	ScreenFlow.skip_title_on_next_load()
	check_eq(ScreenFlow.first_step(ScreenFlow.Step.TITLE), ScreenFlow.Step.MISSION1_INTRO,
			"Play Again starts at Screen 03")
	check_eq(ScreenFlow.first_step(ScreenFlow.Step.TITLE), ScreenFlow.Step.TITLE,
			"only once: Return to Title shows the title again")


## The language button shows the current language, moves with Up / Down and switches the
## language (the level reloads on language_changed, which is not tested here).
func test_language_button() -> void:
	GameText.set_language("en", false)
	var title: TitleScreen = _make_title()
	var changed: Array[int] = [0]
	title.language_changed.connect(func() -> void: changed[0] += 1)
	check_eq(title.language_button.text, "Language: English", "button shows English")
	title.open()
	_press(title, &"ui_down")
	_press(title, &"ui_down")
	check(title.selected_button() == title.language_button, "Down twice reaches the language button")
	_press(title, &"ui_down")
	check(title.selected_button() == title.language_button, "stops at the last action")
	_press(title, &"ui_up")
	check(title.selected_button() == title.guide_button, "Up goes back")
	_free(title)
	GameText.set_language("ja", false)
	title = _make_title()
	check_eq(title.language_button.text, "言語: 日本語", "button shows Japanese")
	check_eq(title.start_button.text, "ゲームスタート", "start action in Japanese")
	_free(title)
	GameText.set_language("en", false)
