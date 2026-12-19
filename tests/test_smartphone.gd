extends "res://tests/unit_test_base.gd"
## The smartphone (Screen 11, #12): PhoneHome rules and the Smartphone open / close / alert states.

const SmartphoneScene: PackedScene = preload("res://scenes/ui/smartphone.tscn")

var _closed_signals: Array[String] = []
var _flashlight_signals: Array[bool] = []


func test_apps_are_in_a_two_column_grid() -> void:
	check_eq(PhoneHome.APP_IDS, ids(["alerts", "shindo", "flashlight", "controls", "clips", "map", "chat"]), "app ids")
	check_eq(PhoneHome.COLUMNS, 2, "columns")
	check_eq(PhoneHome.rows(), 4, "rows")
	var home: PhoneHome = PhoneHome.new()
	check_eq(home.selected_app_id(), "alerts", "first app selected")
	check(home.is_home(), "starts on the home screen")
	check(not home.flashlight_on, "flashlight starts off")


func test_move_selects_neighbours() -> void:
	var home: PhoneHome = PhoneHome.new()
	check(home.move(1, 0), "right moves")
	check_eq(home.selected_app_id(), "shindo", "right of alerts")
	check(home.move(0, 1), "down moves")
	check_eq(home.selected_app_id(), "controls", "below shindo")
	check(home.move(-1, 0), "left moves")
	check_eq(home.selected_app_id(), "flashlight", "left of controls")
	check(home.move(0, -1), "up moves")
	check_eq(home.selected_app_id(), "alerts", "above flashlight")


func test_move_clamps_at_edges_without_wrapping() -> void:
	var home: PhoneHome = PhoneHome.new()
	check(not home.move(-1, 0), "left edge")
	check(not home.move(0, -1), "top edge")
	check_eq(home.selected_index, 0, "still on alerts")
	home.select_app("map")
	check(not home.move(1, 0), "right edge")
	check(not home.move(0, 1), "bottom edge")
	check_eq(home.selected_app_id(), "map", "still on map")
	check(home.move(-5, -5), "a big step clamps to the corner")
	check_eq(home.selected_app_id(), "alerts", "clamped to the top-left")


func test_open_and_back() -> void:
	var home: PhoneHome = PhoneHome.new()
	check(not home.go_back(), "back on the home screen puts the phone away")
	home.move(0, 1)
	check_eq(home.open_selected(), "flashlight", "opens the selected app")
	check(not home.is_home(), "in an app")
	check(home.go_back(), "back from an app")
	check(home.is_home(), "home again")
	check_eq(home.selected_app_id(), "flashlight", "selection is kept")
	check(home.open_app("alerts"), "open by id")
	check_eq(home.current_app, "alerts", "alerts open")
	check(not home.open_app("camera"), "unknown app")
	home.reset_navigation()
	check(home.is_home() and home.selected_index == 0, "reset")


func test_flashlight_toggles() -> void:
	var home: PhoneHome = PhoneHome.new()
	check(home.toggle_flashlight(), "on")
	check(home.flashlight_on, "state on")
	home.reset_navigation()
	check(home.flashlight_on, "navigation reset keeps the light")
	check(not home.toggle_flashlight(), "off")


func test_every_phone_text_exists() -> void:
	for app_id: String in PhoneHome.APP_IDS:
		check(GameText.has_text("phone.app." + app_id), "name of " + app_id)
	for key: String in Smartphone.ALERT_LINE_KEYS + Smartphone.SHINDO_TEXT_KEYS:
		check(GameText.has_text(key), key)
	check_eq(GameText.get_text("phone.alert.title"), "EARTHQUAKE INFORMATION", "alert title")
	check_eq(GameText.format("phone.hint.close", ["E"]), "[E] Close", "close prompt")
	check_eq(GameText.get_text("phone.alert.location_value"), "Tokyo", "location")
	check_eq(GameText.get_text("phone.alert.magnitude_value"), "5.8", "magnitude")
	check_eq(GameText.get_text("phone.alert.intensity_value"), "5+", "maximum intensity")
	check(GameText.get_text("phone.alert.tsunami_value").contains("No tsunami warning"), "says no tsunami warning")
	for post_id: String in PhoneFeed.FEED_ORDER + [PhoneFeed.QUAKE_POST]:
		for part: String in ["user", "caption", "music"]:
			check(GameText.has_text("phone.clips.%s.%s" % [post_id, part]), "clips %s %s" % [post_id, part])
	for key: String in ["phone.alert.none_title", "phone.alert.none_body", "phone.shindo.title_general", "phone.shindo.none"]:
		check(GameText.has_text(key), key)


func test_message_mode() -> void:
	var phone: Smartphone = _make_phone()
	check(not phone.chat.has_messages(), "no chat messages before the lobby")
	phone.show_message()
	check(phone.is_open() and phone.is_message_mode(), "message mode open")
	check(not phone.is_alert_mode(), "not the earthquake alert")
	check_eq(phone.home.current_app, PhoneHome.APP_CHAT, "Chat App opened")
	check(phone.chat.is_complete(), "every message arrived (no animation)")
	check(phone.close_pill.visible, "close prompt shows once all messages are in")
	phone.show_alert()
	check(phone.is_message_mode() and not phone.is_alert_mode(), "an alert does not interrupt the message")
	phone.handle_action(&"phone_down")
	check(phone.is_open(), "arrows scroll, they do not close")
	phone.handle_action(&"interact")
	check(not phone.is_open() and not phone.is_message_mode(), "E closes the message")
	check_eq(_closed_signals, ids(["message_closed"]), "message_closed emitted once")
	# Free mode later: the conversation is still in the Chat App.
	phone.open_phone()
	phone.home.open_app(PhoneHome.APP_CHAT)
	check(phone.chat.is_complete(), "messages kept for reading again")
	phone.handle_action(&"phone_back")
	phone.handle_action(&"phone_back")
	check_eq(_closed_signals, ids(["message_closed", "phone_closed"]), "free mode closes normally")
	_free_phone(phone)


## Smartphone state with animations off, so every transition is immediate.
func test_free_mode_open_close() -> void:
	var phone: Smartphone = _make_phone()
	check(not phone.is_open() and not phone.visible, "starts closed")
	phone.open_phone()
	check(phone.is_open() and phone.visible, "open")
	check(not phone.is_alert_mode(), "free mode")
	phone.handle_action(&"phone_right")
	phone.handle_action(&"phone_down")
	check_eq(phone.home.selected_app_id(), "controls", "arrows move the selection")
	phone.handle_action(&"phone_select")
	check_eq(phone.home.current_app, "controls", "Enter opens the app")
	phone.handle_action(&"phone_back")
	check(phone.home.is_home() and phone.is_open(), "Backspace in an app goes home")
	phone.handle_action(&"interact")
	check(phone.is_open(), "E does not close the phone in free mode")
	phone.handle_action(&"phone_back")
	check(not phone.is_open() and not phone.visible, "Backspace on home puts it away")
	check_eq(_closed_signals, ids(["phone_closed"]), "phone_closed emitted once")
	_free_phone(phone)


func test_flashlight_app_emits() -> void:
	var phone: Smartphone = _make_phone()
	phone.open_phone()
	phone.handle_action(&"phone_down")
	phone.handle_action(&"phone_select")
	phone.handle_action(&"phone_select")
	phone.handle_action(&"phone_select")
	check_eq(_flashlight_signals, [true, false] as Array[bool], "toggled on then off")
	_free_phone(phone)


func test_alert_mode() -> void:
	var phone: Smartphone = _make_phone()
	phone.show_alert()
	check(phone.is_open() and phone.is_alert_mode(), "alert mode open")
	check_eq(phone.home.current_app, "alerts", "Alerts app opened")
	phone.open_phone()
	check(phone.is_alert_mode(), "open_phone does not leave alert mode")
	phone.handle_action(&"phone_left")
	check(phone.is_open(), "arrows do not close the alert")
	phone.handle_action(&"interact")
	check(not phone.is_open() and not phone.is_alert_mode(), "E closes the alert")
	check_eq(_closed_signals, ids(["alert_closed"]), "alert_closed emitted once")
	phone.close_phone()
	check_eq(_closed_signals.size(), 1, "closing again does nothing")
	phone.open_phone()
	check(phone.is_open() and not phone.is_alert_mode(), "free mode after the alert")
	check(phone.home.is_home(), "free mode starts on the home screen")
	_free_phone(phone)


## Before the earthquake the phone must not report one: no alert lines, no 5 Upper.
func test_no_earthquake_before_the_alert() -> void:
	var phone: Smartphone = _make_phone()
	check(not phone.home.alert_received, "no alert at the start")
	phone.open_phone()
	phone.handle_action(&"phone_select")
	check_eq(phone.home.current_app, "alerts", "Alerts opened in free mode")
	for row: Control in phone._alert_rows:
		check(not row.visible, "alert line hidden before the quake")
	for node: Control in phone._no_alert_nodes:
		check(node.visible, "'No alerts' shown before the quake")
	check_eq(phone.header_title.text, GameText.get_text("phone.app.alerts"), "plain Alerts header before the quake")
	check(not phone._shindo_badge.visible, "no 5 Upper badge before the quake")
	check(phone._shindo_none.visible, "Shindo says no earthquake reported")
	check_eq(phone._shindo_title.text, GameText.get_text("phone.shindo.title_general"), "general shindo title")
	phone.handle_action(&"phone_back")
	phone.handle_action(&"phone_back")
	phone.show_alert()
	check(phone.home.alert_received, "alert received")
	for row: Control in phone._alert_rows:
		check(row.visible, "alert line shown after the alert")
	for node: Control in phone._no_alert_nodes:
		check(not node.visible, "'No alerts' hidden after the alert")
	check(phone._shindo_badge.visible, "5 Upper badge after the alert")
	check(not phone._shindo_none.visible, "no 'none reported' line after the alert")
	phone.handle_action(&"interact")
	phone.open_phone()
	check(phone.home.alert_received, "the alert stays in the phone after closing it")
	_free_phone(phone)


func test_clips_and_map_on_the_last_row() -> void:
	var home: PhoneHome = PhoneHome.new()
	home.select_app("flashlight")
	check(home.move(0, 1), "down from flashlight")
	check_eq(home.selected_app_id(), "clips", "Clips below flashlight")
	check(home.move(1, 0), "right of Clips")
	check_eq(home.selected_app_id(), "map", "Map right of Clips")
	check(not home.move(0, 1), "nothing below Map")
	home.select_app("controls")
	check(home.move(0, 1), "down from controls")
	check_eq(home.selected_app_id(), "map", "Map below controls")


## Clips: full-screen feed, Down / Up swipe, Enter likes, Backspace goes home.
func test_clips_app() -> void:
	var phone: Smartphone = _make_phone()
	phone.open_phone()
	phone.home.select_app("clips")
	phone.handle_action(&"phone_select")
	check_eq(phone.home.current_app, "clips", "Clips opened")
	check(phone.clips_view.visible, "the feed is shown")
	check(not phone.app_page.visible, "no app header page under the feed")
	check_eq(phone.feed.current_id(), PhoneFeed.FEED_ORDER[0], "starts on the first post")
	check(phone.clips_view.art.texture != null, "the post has a picture")
	var first_caption: String = phone.clips_view.caption_label.text
	check(not first_caption.is_empty() and not first_caption.begins_with("[["), "caption text exists")
	phone.handle_action(&"phone_down")
	check_eq(phone.feed.current_id(), PhoneFeed.FEED_ORDER[1], "Down goes to the next post")
	check(phone.clips_view.caption_label.text != first_caption, "the caption changes")
	phone.handle_action(&"phone_up")
	phone.handle_action(&"phone_up")
	check_eq(phone.feed.current_id(), PhoneFeed.FEED_ORDER[-1], "Up from the first post loops to the last")
	var id: String = phone.feed.current_id()
	var before: String = phone.clips_view.like_label.text
	phone.handle_action(&"phone_select")
	check(phone.feed.is_liked(id), "Enter likes the post")
	check_eq(phone.clips_view.heart_icon.self_modulate, PhoneClipsView.LIKE_COLOR, "the heart turns pink")
	check_eq(phone.clips_view.like_label.text, PhoneFeed.format_count(PhoneFeed.STATS[id][0] + 1), "count goes up")
	phone.handle_action(&"phone_select")
	check_eq(phone.clips_view.like_label.text, before, "Enter again unlikes")
	phone.handle_action(&"phone_left")
	check(phone.is_open() and phone.home.current_app == "clips", "Left does nothing")
	phone.handle_action(&"phone_back")
	check(phone.home.is_home() and not phone.clips_view.visible, "Backspace goes home and hides the feed")
	_free_phone(phone)


## After the alert, the feed opens on a post about the earthquake; before it, there is none.
func test_clips_quake_post_only_after_the_alert() -> void:
	var phone: Smartphone = _make_phone()
	phone.open_phone()
	phone.home.select_app("clips")
	phone.handle_action(&"phone_select")
	check(not phone.feed.post_ids().has(PhoneFeed.QUAKE_POST), "no earthquake post before the quake")
	phone.handle_action(&"phone_back")
	phone.handle_action(&"phone_back")
	phone.show_alert()
	phone.handle_action(&"interact")
	phone.open_phone()
	phone.home.select_app("clips")
	phone.handle_action(&"phone_select")
	check_eq(phone.feed.current_id(), PhoneFeed.QUAKE_POST, "earthquake post first after the alert")
	_free_phone(phone)


func _make_phone() -> Smartphone:
	_closed_signals.clear()
	_flashlight_signals.clear()
	var phone: Smartphone = SmartphoneScene.instantiate()
	phone.animate = false
	var tree_root: Window = (Engine.get_main_loop() as SceneTree).root
	tree_root.add_child(phone)
	# The test runner works in SceneTree._initialize(), before the root enters the tree,
	# so _ready() has not run yet: run it by hand (the phone is freed before the tree starts).
	if not phone.is_inside_tree():
		phone.notification(Node.NOTIFICATION_READY)
	phone.alert_closed.connect(_on_alert_closed)
	phone.message_closed.connect(_on_message_closed)
	phone.phone_closed.connect(_on_phone_closed)
	phone.flashlight_toggled.connect(_on_flashlight_toggled)
	return phone


func _free_phone(phone: Smartphone) -> void:
	phone.get_parent().remove_child(phone)
	phone.free()


func _on_alert_closed() -> void:
	_closed_signals.append("alert_closed")


func _on_message_closed() -> void:
	_closed_signals.append("message_closed")


func _on_phone_closed() -> void:
	_closed_signals.append("phone_closed")


func _on_flashlight_toggled(on: bool) -> void:
	_flashlight_signals.append(on)
