class_name Smartphone
extends CanvasLayer
## The in-game smartphone (Screen 11, #12). It slides up from the bottom-right corner.
## Free mode (open_phone): a home screen with six apps (Clips is a made-up short-video feed, Map shows
## the town and where the player is); the arrow keys move the
## selection, Enter opens an app, Backspace goes back or puts the phone away.
## Alert mode (show_alert): the phone vibrates and rings, rises on its own and opens the
## Alerts app; E (or Enter / Space / Backspace) closes it.
## Message mode (show_message): the same for the Chat App: a short buzz and chime, then the friend's
## messages arrive one by one ("... is typing"); once all are in, E closes it (message_closed).
##
## The phone only reports what happened (alert_closed, phone_closed, flashlight_toggled).
## It never reads or writes GameState and never freezes the player: ScreenFlow does that,
## and ScreenFlow also opens the phone when Up is pressed while it is closed.
## The rules (selection, open app, flashlight state) live in PhoneHome.
##
## Everything is sized from the viewport: one unit is 1/100 of the phone's height, so the
## phone keeps its look at any window size. Sounds and icons are optional files, loaded
## with ResourceLoader.exists() guards; a missing icon falls back to a drawn one.

signal alert_closed
signal message_closed
signal phone_closed
signal flashlight_toggled(on: bool)

## The phone's height as a share of the viewport height, and its width / height ratio.
const HEIGHT_SHARE: float = 0.56
## In alert mode the phone is held up larger, so the whole alert fits without scrolling (#12).
const ALERT_HEIGHT_SHARE: float = 0.82
## Alert line text size (in phone units) for each mode.
const ALERT_LINE_UNITS: float = 3.6
const ALERT_LINE_UNITS_ALERT_MODE: float = 2.6
const MIN_HEIGHT: float = 220.0
const ASPECT: float = 0.54
## Gap to the screen edges as a share of the viewport height.
const EDGE_SHARE: float = 0.03

const SLIDE_IN_TIME: float = 0.32
const SLIDE_OUT_TIME: float = 0.24
## How long the alert vibrates and rings before the phone opens the Alerts app (seconds).
const VIBRATE_TIME: float = 4.0
## Message mode: how long the phone buzzes before the Chat App opens, and how long the friend
## "types" before each message arrives (seconds).
const MESSAGE_VIBRATE_TIME: float = 1.4
const TYPING_TIME: float = 1.3
const CHAT_TEAL: Color = Color(0.1, 0.64, 0.64)
const CHAT_BUBBLE_COLOR: Color = Color(0.2, 0.23, 0.29)
const CLOCK_INTERVAL: float = 1.0

const ICON_DIR: String = "res://assets/icons/phone/"
const SOUND_DIR: String = "res://assets/audio/phone/"
const SOUND_NAMES: Array[String] = ["alert", "vibrate", "open", "close", "nav", "select", "back", "chat"]

## Each app's accent colour: its fallback icon and its page header.
const APP_COLORS: Dictionary[String, Color] = {
	PhoneHome.APP_ALERTS: Color(0.89, 0.25, 0.16),
	PhoneHome.APP_SHINDO: Color(0.23, 0.48, 0.93),
	PhoneHome.APP_FLASHLIGHT: Color(0.96, 0.7, 0.08),
	PhoneHome.APP_CONTROLS: Color(0.36, 0.42, 0.52),
	PhoneHome.APP_CLIPS: Color(0.96, 0.3, 0.45),
	PhoneHome.APP_MAP: Color(0.2, 0.66, 0.38),
	PhoneHome.APP_CHAT: CHAT_TEAL,
}
## Every text key of the alert card (docs/content/smartphone_alert.md).
const ALERT_LINE_KEYS: Array[String] = [
	"phone.alert.line_occurred",
	"phone.alert.location_label",
	"phone.alert.location_value",
	"phone.alert.magnitude_label",
	"phone.alert.magnitude_value",
	"phone.alert.intensity_caption",
	"phone.alert.intensity_value",
	"phone.alert.tsunami_label",
	"phone.alert.tsunami_value",
	"phone.alert.advice_1",
	"phone.alert.advice_2",
]
const ALERT_CARD_COLOR: Color = Color(0.13, 0.14, 0.18)
const ALERT_AMBER: Color = Color(0.98, 0.75, 0.2)
const ALERT_BLUE: Color = Color(0.45, 0.7, 1.0)
const ALERT_GREEN: Color = Color(0.3, 0.78, 0.5)
## Text sizes (phone units) are scaled by this in alert mode, where the phone is held up larger.
const ALERT_MODE_SCALE: float = ALERT_LINE_UNITS_ALERT_MODE / ALERT_LINE_UNITS
const SHINDO_TEXT_KEYS: Array[String] = ["phone.shindo.scale", "phone.shindo.move", "phone.shindo.falls"]
## The ten shindo levels (0, 1, 2, 3, 4, 5 Lower, 5 Upper, 6 Lower, 6 Upper, 7); 5 Upper is index 6.
const SHINDO_LEVELS: int = 10
const SHINDO_HIGHLIGHT: int = 6
## Home screen sizes (phone units), smaller with a fourth row of apps (Chat App) so everything fits.
const ICON_UNITS: float = 8.0
const BIG_CLOCK_UNITS: float = 6.0
const TILE_MARGIN_UNITS: float = 0.8

const BODY_COLOR: Color = Color(0.07, 0.075, 0.09)
const BEZEL_COLOR: Color = Color(0.32, 0.34, 0.39)
const TEXT_COLOR: Color = Color(0.95, 0.96, 0.98)
const MUTED_COLOR: Color = Color(0.72, 0.75, 0.8)
const ALERT_RED: Color = Color(0.82, 0.16, 0.1)
const ALERT_ORANGE: Color = Color(1.0, 0.55, 0.15)
const LIGHT_ON_COLOR: Color = Color(1.0, 0.85, 0.35)

## Off in unit tests and screenshots: every transition then happens at once.
@export var animate: bool = true

var home: PhoneHome = PhoneHome.new()
## The Clips app's feed and its full-screen view (shown over the wallpaper, under the status bar).
var feed: PhoneFeed = PhoneFeed.new()
var clips_view: PhoneClipsView
## The Map app's map. ScreenFlow feeds it the player's pose through set_map_pose().
var map_view: PhoneMapView

## Charge of the phone, 0.0 - 1.0. A mobile battery (ItemProp) fills it up.
var battery_level: float = 0.35
var _open: bool = false
var _alert_mode: bool = false
var _message_mode: bool = false
## The Chat App's conversation, and its page nodes.
var chat: PhoneChat = PhoneChat.new()
var _chat_typing: bool = false
var _chat_bubbles: Array[PanelContainer] = []
var _chat_empty: Label
var _chat_typing_label: Label
var _chat_avatar: Panel
var _chat_avatar_letter: Label
## False while the phone rings before the Alerts app opens, and while it slides away.
var _interactive: bool = false
## 0 = hidden below the screen, 1 = fully up.
var _slide: float = 0.0
var _shake_offset: Vector2 = Vector2.ZERO
var _tween: Tween
var _vibrating: bool = false
var _clock_time: float = 0.0
## One unit = 1/100 of the phone's height.
var _u: float = 2.5
var _phone_size: Vector2 = Vector2.ZERO

var _players: Dictionary[String, AudioStreamPlayer] = {}
var _fonts: Dictionary[Control, float] = {}
var _alert_lines: Array[Label] = []
## Size of each alert-card text in phone units for the normal (not alert) mode.
var _alert_font_base: Dictionary[Label, float] = {}
var _alert_cards: Array[PanelContainer] = []
var _alert_icons: Array[Control] = []
var _alert_bar: Control
## Alerts / Shindo content that only makes sense once the alert has arrived, and its stand-ins.
var _alert_rows: Array[Control] = []
var _no_alert_nodes: Array[Control] = []
var _shindo_title: Label
var _shindo_badge: Label
var _shindo_none: Label
var _tiles: Array[PanelContainer] = []
var _icon_slots: Array[Control] = []
var _pages: Dictionary[String, Control] = {}
var _flashlight_button: PanelContainer
var _flashlight_label: Label
var _flashlight_state: Label
var _shindo_bar: Control
var _key_caps: Array[PanelContainer] = []
var _cap_rows: Array[HFlowContainer] = []

@onready var root_control: Control = $Root
@onready var phone: Panel = %Phone
@onready var bezel: MarginContainer = %Bezel
@onready var screen: Panel = %Screen
@onready var wallpaper: TextureRect = %Wallpaper
@onready var shade: ColorRect = %Shade
@onready var layout: MarginContainer = %Layout
@onready var column: VBoxContainer = %Column
@onready var status_bar: HBoxContainer = %StatusBar
@onready var clock_label: Label = %ClockLabel
@onready var signal_slot: Control = %SignalSlot
@onready var battery_slot: Control = %BatterySlot
@onready var home_page: VBoxContainer = %HomePage
@onready var big_clock: Label = %BigClock
@onready var banner: PanelContainer = %Banner
@onready var banner_label: Label = %BannerLabel
@onready var banner_title: Label = %BannerTitle
@onready var app_grid: GridContainer = %AppGrid
@onready var app_page: VBoxContainer = %AppPage
@onready var app_header: PanelContainer = %AppHeader
@onready var header_row: HBoxContainer = %HeaderRow
@onready var header_icon: Control = %HeaderIcon
@onready var header_title: Label = %HeaderTitle
@onready var app_scroll: ScrollContainer = %AppScroll
@onready var app_body: VBoxContainer = %AppBody
@onready var footer: VBoxContainer = %Footer
@onready var hint_left: Label = %HintLeft
@onready var hint_right: Label = %HintRight
@onready var close_pill: PanelContainer = %ClosePill
@onready var close_label: Label = %CloseLabel
@onready var notch: Panel = %Notch


func _ready() -> void:
	add_to_group(&"smartphone")
	visible = false
	_create_sound_players()
	_build_status_icons()
	_build_tiles()
	_build_pages()
	_build_clips()
	_register_fonts()
	_fill_static_text()
	if is_inside_tree():
		get_viewport().size_changed.connect(_on_viewport_size_changed)
	_layout()
	_update_clock()
	_show_current_page()
	set_process(false)


# --- Public API -------------------------------------------------------------------

## Fills the battery up to `target` over `seconds` (the status bar icon follows it).
func charge_to(target: float, seconds: float) -> Tween:
	var tween: Tween = create_tween()
	tween.tween_method(_set_battery_level, battery_level, clampf(target, 0.0, 1.0), seconds)
	return tween


## Alert mode: ring and vibrate, rise, then open the Alerts app. Closing emits alert_closed.
func show_alert() -> void:
	if _open and (_alert_mode or _message_mode):
		return
	_open = true
	_alert_mode = true
	_message_mode = false
	_interactive = false
	home.alert_received = true
	_layout()
	home.reset_navigation()
	_show_current_page()
	_fill_banner()
	_set_banner(true)
	_show_phone()
	_play(&"alert")
	_start_vibrating()
	if not _can_animate():
		_finish_alert_intro()
		return
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_slide, _slide, 1.0, SLIDE_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_shake, 0.0, 1.0, VIBRATE_TIME)
	_tween.chain().tween_callback(_finish_alert_intro)


## Message mode: buzz and chime, rise, open the Chat App and let the friend's messages arrive
## one by one. Once they are all in, E closes the phone and message_closed is emitted.
func show_message() -> void:
	if _open:
		return
	_open = true
	_alert_mode = false
	_message_mode = true
	_interactive = false
	_chat_typing = false
	chat.reset()
	_layout()
	home.reset_navigation()
	_show_current_page()
	_fill_banner()
	_set_banner(true)
	_show_phone()
	_play(&"chat")
	_start_vibrating()
	if not _can_animate():
		_finish_message_intro()
		return
	_kill_tween()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_slide, _slide, 1.0, SLIDE_IN_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_shake, 0.0, 1.0, MESSAGE_VIBRATE_TIME)
	_tween.chain().tween_callback(_finish_message_intro)


## Free mode: take the phone out on the home screen. Closing emits phone_closed.
func open_phone() -> void:
	if _open:
		return
	_open = true
	_alert_mode = false
	_message_mode = false
	_interactive = true
	_layout()
	home.current_app = ""
	_set_banner(false)
	_show_current_page()
	_show_phone()
	_play(&"open")
	_slide_to(1.0, SLIDE_IN_TIME, Callable())


## Puts the phone away. Emits phone_closed (free mode) or alert_closed (alert mode)
## once it has slid off the screen.
func close_phone() -> void:
	if not _open:
		return
	_open = false
	_interactive = false
	_stop_vibrating()
	_play(&"close")
	_slide_to(0.0, SLIDE_OUT_TIME, _on_closed)


func is_open() -> bool:
	return _open


func is_alert_mode() -> bool:
	return _alert_mode


func is_message_mode() -> bool:
	return _message_mode


## Where the player is and which way they face, for the Map app (the phone never reads the
## player itself). ScreenFlow calls this every frame while the phone is out.
func set_map_pose(world_position: Vector3, forward: Vector3) -> void:
	if map_view != null:
		map_view.set_pose(world_position, forward)


# --- Input --------------------------------------------------------------------------

const NAV_ACTIONS: Array[StringName] = [&"phone_up", &"phone_down", &"phone_left", &"phone_right"]
const BUTTON_ACTIONS: Array[StringName] = [&"phone_select", &"phone_back"]


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	var action: StringName = _action_for(event)
	if action == &"":
		return
	get_viewport().set_input_as_handled()
	# Holding a direction repeats; Enter, Backspace and E act once per press.
	if event.is_echo() and not NAV_ACTIONS.has(action):
		return
	handle_action(action)


func _action_for(event: InputEvent) -> StringName:
	for action: StringName in NAV_ACTIONS + BUTTON_ACTIONS:
		if event.is_action_pressed(action, true):
			return action
	# In free mode E stays with the world (the player can still interact).
	if (_alert_mode or _message_mode) and event.is_action_pressed(&"interact"):
		return &"interact"
	return &""


## Applies one phone action (phone_up/down/left/right, phone_select, phone_back, interact).
## Called by _unhandled_input; tests call it directly.
func handle_action(action: StringName) -> void:
	if not _open or not _interactive:
		return
	if _alert_mode or _message_mode:
		match action:
			&"phone_up":
				_scroll(-1)
			&"phone_down":
				_scroll(1)
			&"interact", &"phone_select", &"phone_back":
				close_phone()
		return
	if home.is_home():
		_handle_home_action(action)
	else:
		_handle_app_action(action)


func _handle_home_action(action: StringName) -> void:
	var moved: bool = false
	match action:
		&"phone_up":
			moved = home.move(0, -1)
		&"phone_down":
			moved = home.move(0, 1)
		&"phone_left":
			moved = home.move(-1, 0)
		&"phone_right":
			moved = home.move(1, 0)
		&"phone_select":
			home.open_selected()
			_play(&"select")
			_show_current_page()
		&"phone_back":
			close_phone()
	if moved:
		_play(&"nav")
		_refresh_selection()


func _handle_app_action(action: StringName) -> void:
	if home.current_app == PhoneHome.APP_CLIPS and action != &"phone_back":
		_handle_clips_action(action)
		return
	# Map: Up / Down zoom in and out instead of scrolling.
	if home.current_app == PhoneHome.APP_MAP and action in [&"phone_up", &"phone_down"]:
		if map_view.zoom(1 if action == &"phone_up" else -1):
			_play(&"nav")
		return
	match action:
		&"phone_up":
			_scroll(-1)
		&"phone_down":
			_scroll(1)
		&"phone_select":
			if home.current_app == PhoneHome.APP_FLASHLIGHT:
				var on: bool = home.toggle_flashlight()
				_play(&"select")
				_refresh_flashlight()
				flashlight_toggled.emit(on)
		&"phone_back":
			home.go_back()
			_play(&"back")
			_show_current_page()


## Clips: Down / Up swipe to the next / previous post, Enter likes it.
func _handle_clips_action(action: StringName) -> void:
	match action:
		&"phone_down", &"phone_up":
			var direction: int = 1 if action == &"phone_down" else -1
			feed.move(direction)
			clips_view.show_post(direction)
			_play(&"nav")
		&"phone_select":
			clips_view.toggle_like()
			_play(&"select")


func _scroll(direction: int) -> void:
	app_scroll.scroll_vertical += roundi(direction * 14.0 * _u)


# --- Opening, closing, animation ----------------------------------------------------

func _show_phone() -> void:
	visible = true
	_update_clock()
	_clock_time = 0.0
	set_process(true)


func _finish_alert_intro() -> void:
	_stop_vibrating()
	_set_shake(1.0)
	_set_slide(1.0)
	_set_banner(false)
	home.open_app(PhoneHome.APP_ALERTS)
	_show_current_page()
	_interactive = true


## Message mode, after the buzz: open the Chat App and start the friend typing.
func _finish_message_intro() -> void:
	_stop_vibrating()
	_set_shake(1.0)
	_set_slide(1.0)
	_set_banner(false)
	home.open_app(PhoneHome.APP_CHAT)
	_show_current_page()
	_type_next_message()


## After a pause to read a long message (PhoneChat.reading_time_before_next()) the friend types
## for TYPING_TIME, then the next message arrives; after the last one the
## phone can be closed. Without animation (tests, screenshots) every message arrives at once.
func _type_next_message() -> void:
	if not _can_animate():
		chat.deliver_all()
	if chat.is_complete():
		_chat_typing = false
		_interactive = true
		_refresh_chat()
		_refresh_hints()
		return
	_kill_tween()
	_tween = create_tween()
	# A long message gets a pause to read it before the friend starts typing again (#155).
	var reading_time: float = chat.reading_time_before_next()
	if reading_time > 0.0:
		_tween.tween_interval(reading_time)
	_tween.tween_callback(_on_typing_started)
	_tween.tween_interval(TYPING_TIME)
	_tween.tween_callback(_on_message_typed)


func _on_typing_started() -> void:
	_chat_typing = true
	_refresh_chat()


func _on_message_typed() -> void:
	chat.deliver_next()
	_chat_typing = false
	_play(&"nav")
	_refresh_chat()
	_type_next_message()
	_scroll_chat_to_end()


## Shows the newest message: waits two frames for the new bubble's size, then scrolls down.
func _scroll_chat_to_end() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		app_scroll.scroll_vertical = int(app_scroll.get_v_scroll_bar().max_value)


## While the phone rings, the alert banner takes the big clock's place.
func _set_banner(on: bool) -> void:
	banner.visible = on
	big_clock.visible = not on
	# The chat notification shows on its own, like a lock screen (the apps return after it).
	app_grid.visible = not (on and _message_mode)


func _on_closed() -> void:
	visible = false
	set_process(false)
	_set_shake(1.0)
	var was_alert: bool = _alert_mode
	var was_message: bool = _message_mode
	_alert_mode = false
	_message_mode = false
	_layout()
	home.current_app = ""
	clips_view.visible = false
	clips_view.set_active(false)
	if was_alert:
		alert_closed.emit()
	elif was_message:
		message_closed.emit()
	else:
		phone_closed.emit()


func _can_animate() -> bool:
	return animate and is_inside_tree()


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


## Slides to `target` (0 hidden, 1 up), then calls `done` if it is valid.
func _slide_to(target: float, duration: float, done: Callable) -> void:
	_kill_tween()
	if not _can_animate():
		_set_slide(target)
		if done.is_valid():
			done.call()
		return
	_tween = create_tween()
	var step: MethodTweener = _tween.tween_method(_set_slide, _slide, target, duration)
	if target > _slide:
		step.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		step.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if done.is_valid():
		_tween.tween_callback(done)


func _set_slide(value: float) -> void:
	_slide = value
	_place_phone()


## Vibration: a fast side-to-side buzz in short pulses that fades out as `t` goes 0 -> 1.
func _set_shake(t: float) -> void:
	if t >= 1.0:
		_shake_offset = Vector2.ZERO
		phone.rotation = 0.0
	else:
		var pulse: float = 1.0 if fmod(t * VIBRATE_TIME, 0.5) < 0.38 else 0.15
		var strength: float = pulse * (1.0 - t * 0.6) * _u
		var phase: float = t * VIBRATE_TIME * TAU * 22.0
		_shake_offset = Vector2(sin(phase) * 1.6 * strength, cos(phase * 1.3) * 0.5 * strength)
		phone.rotation = sin(phase * 0.5) * 0.012 * pulse
	_place_phone()


func _start_vibrating() -> void:
	_vibrating = true
	_play(&"vibrate")


func _stop_vibrating() -> void:
	_vibrating = false
	var player: AudioStreamPlayer = _players.get("vibrate")
	if player != null:
		player.stop()


## The buzz sound replays until the vibration ends (works whether or not the file loops).
func _on_vibrate_finished() -> void:
	if _vibrating:
		_play(&"vibrate")


func _process(delta: float) -> void:
	_clock_time += delta
	if _clock_time >= CLOCK_INTERVAL:
		_clock_time = 0.0
		_update_clock()


func _update_clock() -> void:
	var now: Dictionary = Time.get_time_dict_from_system()
	var text: String = "%02d:%02d" % [now["hour"], now["minute"]]
	clock_label.text = text
	big_clock.text = text


# --- Pages ---------------------------------------------------------------------------

func _show_current_page() -> void:
	var app_id: String = home.current_app
	var in_clips: bool = app_id == PhoneHome.APP_CLIPS
	home_page.visible = app_id == ""
	app_page.visible = app_id != "" and not in_clips
	shade.color.a = 0.0 if app_id == "" or in_clips else 0.72
	if clips_view != null:
		var was_in_clips: bool = clips_view.visible
		clips_view.visible = in_clips
		clips_view.set_active(in_clips)
		if in_clips and not was_in_clips:
			# After the alert, the feed opens on a post about the earthquake.
			feed.set_quake_pinned(home.alert_received)
			clips_view.show_post(0)
	for id: String in _pages:
		_pages[id].visible = id == app_id
	if app_id != "":
		header_title.text = _header_text(app_id)
		_set_icon(header_icon, app_id)
		app_scroll.scroll_vertical = 0
	_refresh_alert_state()
	_refresh_chat()
	_refresh_selection()
	_refresh_flashlight()
	_refresh_hints()
	_apply_header_style()


## Before the alert: Alerts says there are none, Shindo shows the general scale only.
func _refresh_alert_state() -> void:
	var received: bool = home.alert_received
	for row: Control in _alert_rows:
		row.visible = received
	for node: Control in _no_alert_nodes:
		node.visible = not received
	if _shindo_title != null:
		_shindo_title.text = GameText.get_text("phone.shindo.title" if received else "phone.shindo.title_general")
		_shindo_badge.visible = received
		_shindo_none.visible = not received
	if _shindo_bar != null:
		_shindo_bar.queue_redraw()
	if _alert_bar != null:
		_alert_bar.queue_redraw()


func _header_text(app_id: String) -> String:
	if app_id == PhoneHome.APP_ALERTS and home.alert_received:
		return GameText.get_text("phone.alert.title")
	return GameText.get_text("phone.app." + app_id)


func _refresh_hints() -> void:
	var in_alert: bool = _alert_mode and home.current_app == PhoneHome.APP_ALERTS
	var chat_read: bool = _message_mode and _interactive
	# Alert and message mode show only the close prompt, and nothing while the phone still rings
	# (or the friend is still typing).
	footer.visible = not (_alert_mode or _message_mode)
	close_pill.visible = in_alert or chat_read
	close_label.text = GameText.format("phone.hint.close", [InputLabels.for_action(&"interact")])
	var select_key: String = InputLabels.for_action(&"phone_select")
	var back_key: String = InputLabels.for_action(&"phone_back")
	if home.is_home():
		hint_left.text = GameText.format("phone.hint.open", [select_key])
		hint_right.text = GameText.format("phone.hint.close", [back_key])
	elif home.current_app == PhoneHome.APP_CLIPS:
		hint_left.text = "%s   %s" % [GameText.format("phone.hint.like", [select_key]),
				GameText.format("phone.hint.next", [InputLabels.for_action(&"phone_down")])]
		hint_right.text = GameText.format("phone.hint.back", [back_key])
	elif home.current_app == PhoneHome.APP_MAP:
		hint_left.text = GameText.format("phone.hint.zoom",
				[InputLabels.for_action(&"phone_up"), InputLabels.for_action(&"phone_down")])
		hint_right.text = GameText.format("phone.hint.back", [back_key])
	elif home.current_app == PhoneHome.APP_FLASHLIGHT:
		hint_left.text = GameText.format("phone.hint.toggle", [select_key])
		hint_right.text = GameText.format("phone.hint.back", [back_key])
	else:
		hint_left.text = GameText.format("phone.hint.back", [back_key])
		hint_right.text = ""
	hint_right.visible = hint_right.text != ""


func _refresh_selection() -> void:
	for i: int in _tiles.size():
		var selected: bool = i == home.selected_index
		_tiles[i].add_theme_stylebox_override("panel", _tile_style(selected))
		var name_label: Label = _tiles[i].get_node("Column/Name")
		name_label.add_theme_color_override("font_color", TEXT_COLOR if selected else MUTED_COLOR.lightened(0.1))


## Turns the phone light on or off without opening the phone (the [F] key while exploring).
func toggle_flashlight_quick() -> void:
	var on: bool = home.toggle_flashlight()
	_refresh_flashlight()
	flashlight_toggled.emit(on)


func _refresh_flashlight() -> void:
	if _flashlight_button == null:
		return
	var on: bool = home.flashlight_on
	_flashlight_label.text = GameText.get_text("phone.flashlight.on" if on else "phone.flashlight.off")
	_flashlight_label.add_theme_color_override("font_color", Color(0.25, 0.17, 0.0) if on else MUTED_COLOR)
	_flashlight_state.text = GameText.get_text("phone.flashlight.state_on" if on else "phone.flashlight.state_off")
	_flashlight_state.add_theme_color_override("font_color", LIGHT_ON_COLOR if on else MUTED_COLOR)
	var style: StyleBoxFlat = _box(LIGHT_ON_COLOR if on else Color(0.16, 0.18, 0.22), 50.0)
	style.set_border_width_all(maxi(1, roundi(0.9 * _u)))
	style.border_color = Color(1.0, 0.95, 0.75) if on else Color(0.38, 0.41, 0.48)
	if on:
		style.shadow_color = Color(1.0, 0.8, 0.25, 0.55)
		style.shadow_size = roundi(5.0 * _u)
	_flashlight_button.add_theme_stylebox_override("panel", style)


# --- Building -------------------------------------------------------------------------

func _create_sound_players() -> void:
	for sound_name: String in SOUND_NAMES:
		var path: String = SOUND_DIR + sound_name + ".wav"
		if not ResourceLoader.exists(path):
			continue
		var stream: AudioStream = load(path) as AudioStream
		if stream == null:
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "Sound_" + sound_name
		player.stream = stream
		add_child(player)
		_players[sound_name] = player
	var vibrate: AudioStreamPlayer = _players.get("vibrate")
	if vibrate != null:
		# The buzz sits under the alarm.
		vibrate.volume_db = -3.0
		vibrate.finished.connect(_on_vibrate_finished)


func _play(sound_name: StringName) -> void:
	var player: AudioStreamPlayer = _players.get(String(sound_name))
	if player != null and player.is_inside_tree():
		player.play()


func _load_icon(file_name: String) -> Texture2D:
	var path: String = ICON_DIR + file_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _build_status_icons() -> void:
	for slot: Control in [signal_slot, battery_slot]:
		var file_name: String = "status_signal.svg" if slot == signal_slot else "status_battery.svg"
		var texture: Texture2D = _load_icon(file_name)
		if texture != null:
			var rect: TextureRect = _texture_rect(texture)
			slot.add_child(rect)
		elif slot == signal_slot:
			slot.draw.connect(_draw_signal_fallback.bind(slot))
		else:
			slot.draw.connect(_draw_battery_fallback.bind(slot))
	var wall: Texture2D = _load_icon("wallpaper.svg")
	wallpaper.texture = wall if wall != null else _fallback_wallpaper()
	wallpaper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _fallback_wallpaper() -> Texture2D:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(0.13, 0.2, 0.42), Color(0.2, 0.13, 0.36), Color(0.05, 0.06, 0.12)])
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 128
	texture.fill_from = Vector2(0.1, 0.0)
	texture.fill_to = Vector2(0.9, 1.0)
	return texture


func _texture_rect(texture: Texture2D) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# The SVGs import at 128-256 px and are drawn at 20-70 px: smooth them.
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect


func _build_tiles() -> void:
	for app_id: String in PhoneHome.APP_IDS:
		var tile: PanelContainer = PanelContainer.new()
		tile.name = "Tile_" + app_id
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tile_column: VBoxContainer = VBoxContainer.new()
		tile_column.name = "Column"
		tile_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile_column.alignment = BoxContainer.ALIGNMENT_CENTER
		tile.add_child(tile_column)
		var slot: Control = Control.new()
		slot.name = "Icon"
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tile_column.add_child(slot)
		_set_icon(slot, app_id)
		_icon_slots.append(slot)
		var name_label: Label = _label(GameText.get_text("phone.app." + app_id), 3.2)
		name_label.name = "Name"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_text = true
		tile_column.add_child(name_label)
		app_grid.add_child(tile)
		_tiles.append(tile)


## Puts an app icon into `slot`: the SVG, or a coloured rounded square with the first letter.
func _set_icon(slot: Control, app_id: String) -> void:
	for child: Node in slot.get_children():
		slot.remove_child(child)
		child.queue_free()
	var texture: Texture2D = _load_icon("app_%s.svg" % app_id)
	if texture != null:
		slot.add_child(_texture_rect(texture))
		return
	var square: Panel = Panel.new()
	square.name = "Fallback"
	square.mouse_filter = Control.MOUSE_FILTER_IGNORE
	square.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	square.set_meta("app_color", APP_COLORS.get(app_id, MUTED_COLOR))
	slot.add_child(square)
	var letter: Label = Label.new()
	letter.text = GameText.get_text("phone.app." + app_id).left(1)
	letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	letter.add_theme_color_override("font_color", Color.WHITE)
	square.add_child(letter)
	_style_fallback_icon(slot)


func _style_fallback_icon(slot: Control) -> void:
	var square: Panel = slot.get_node_or_null("Fallback")
	if square == null:
		return
	var color: Color = square.get_meta("app_color")
	var style: StyleBoxFlat = _box(color, 4.0)
	style.border_width_bottom = maxi(1, roundi(0.6 * _u))
	style.border_color = color.darkened(0.3)
	square.add_theme_stylebox_override("panel", style)
	var letter: Label = square.get_child(0)
	letter.add_theme_font_size_override("font_size", maxi(8, roundi(slot.custom_minimum_size.y * 0.55)))


func _build_pages() -> void:
	_pages[PhoneHome.APP_ALERTS] = _build_alerts_page()
	_pages[PhoneHome.APP_SHINDO] = _build_shindo_page()
	_pages[PhoneHome.APP_FLASHLIGHT] = _build_flashlight_page()
	_pages[PhoneHome.APP_CONTROLS] = _build_controls_page()
	_pages[PhoneHome.APP_MAP] = _build_map_page()
	_pages[PhoneHome.APP_CHAT] = _build_chat_page()
	for app_id: String in _pages:
		_pages[app_id].name = "Page_" + app_id
		app_body.add_child(_pages[app_id])


func _build_clips() -> void:
	clips_view = PhoneClipsView.new(feed)
	clips_view.animate = animate
	clips_view.visible = false
	screen.add_child(clips_view)
	screen.move_child(clips_view, shade.get_index() + 1)


func _page_column() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return page


func _build_alerts_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	var none_title: Label = _label(GameText.get_text("phone.alert.none_title"), 4.6)
	none_title.add_theme_color_override("font_color", Color(0.62, 0.78, 1.0))
	page.add_child(none_title)
	var none_body: Label = _label(GameText.get_text("phone.alert.none_body"), 4.0)
	none_body.add_theme_color_override("font_color", MUTED_COLOR)
	none_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(none_body)
	_no_alert_nodes.append_array([none_title, none_body])
	# The alert itself, most important first: what happened, how strong, then the two facts the
	# player must not misread (no evacuation area designated, no tsunami), then the advice.
	var lead: HBoxContainer = HBoxContainer.new()
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.add_child(_alert_icon("warning", ALERT_ORANGE))
	lead.add_child(_alert_text("phone.alert.line_occurred", 2.9, TEXT_COLOR))
	_add_alert_block(page, lead)

	# Intensity card: everything centred, so the big value has room on both sides.
	var intensity: VBoxContainer = VBoxContainer.new()
	intensity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption: Label = _alert_text("phone.alert.intensity_caption", 2.6, MUTED_COLOR)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intensity.add_child(caption)
	var value: Label = _alert_text("phone.alert.intensity_value", 7.4, ALERT_ORANGE)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	intensity.add_child(value)
	_alert_bar = Control.new()
	_alert_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_bar.draw.connect(_draw_scale_bar.bind(_alert_bar))
	intensity.add_child(_alert_bar)
	var intensity_card: PanelContainer = _alert_card(intensity, ALERT_ORANGE)
	intensity_card.set_meta("margin", 1.7)
	_add_alert_block(page, intensity_card)

	# Where and how big: two compact cards side by side.
	var stats: HBoxContainer = HBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_child(_alert_fact_card("pin", ALERT_BLUE, "phone.alert.location_label", "phone.alert.location_value", 3.6))
	stats.add_child(_alert_fact_card("wave", ALERT_AMBER, "phone.alert.magnitude_label", "phone.alert.magnitude_value", 3.6))
	_add_alert_block(page, stats)

	_add_alert_block(page, _alert_fact_card("check", ALERT_GREEN,
			"phone.alert.tsunami_label", "phone.alert.tsunami_value"))

	# What to do now.
	var advice: VBoxContainer = VBoxContainer.new()
	advice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for key: String in ["phone.alert.advice_1", "phone.alert.advice_2"]:
		var line: HBoxContainer = HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(_alert_icon("bullet", ALERT_BLUE, 0.6))
		line.add_child(_alert_text(key, 3.0, TEXT_COLOR))
		advice.add_child(line)
	_add_alert_block(page, _alert_card(advice, ALERT_BLUE))
	return page


## Adds one block of the received alert; it is hidden until the alert arrives.
func _add_alert_block(page: VBoxContainer, block: Control) -> void:
	page.add_child(block)
	_alert_rows.append(block)


## A wrapping label for the alert card; its size follows the phone size and mode.
func _alert_text(key: String, size_units: float, color: Color) -> Label:
	var label: Label = _label(GameText.get_text(key), size_units)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_alert_lines.append(label)
	_alert_font_base[label] = size_units
	return label


## A dark rounded panel with a coloured left edge around `content`.
func _alert_card(content: Control, accent: Color) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.set_meta("accent", accent)
	card.add_child(content)
	_alert_cards.append(card)
	return card


## Icon on the left, then a small label over the value text.
func _alert_fact_card(icon_kind: String, accent: Color, label_key: String, value_key: String,
		value_units: float = 2.8) -> PanelContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_alert_icon(icon_kind, accent))
	var texts: VBoxContainer = VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_child(_alert_text(label_key, 2.5, accent))
	texts.add_child(_alert_text(value_key, value_units, TEXT_COLOR))
	row.add_child(texts)
	var card: PanelContainer = _alert_card(row, accent)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


## A small shape icon drawn in code (symbol glyphs do not show in the web build).
func _alert_icon(kind: String, color: Color, size_scale: float = 1.0) -> Control:
	var icon: Control = Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.set_meta("size_scale", size_scale)
	icon.draw.connect(_draw_alert_icon.bind(icon, kind, color))
	_alert_icons.append(icon)
	return icon


func _style_alert_cards() -> void:
	for card: PanelContainer in _alert_cards:
		var style: StyleBoxFlat = _box(ALERT_CARD_COLOR, 2.2)
		style.border_width_left = _px(1.0)
		style.border_color = card.get_meta("accent")
		style.set_content_margin_all(_px(card.get_meta("margin", 1.4)))
		card.add_theme_stylebox_override("panel", style)
		var inner: Node = card.get_child(0)
		if inner is BoxContainer:
			inner.add_theme_constant_override("separation", _px(1.0))
	for icon: Control in _alert_icons:
		var icon_size: int = _px(5.0 * float(icon.get_meta("size_scale", 1.0)))
		icon.custom_minimum_size = Vector2(icon_size, icon_size)
		icon.queue_redraw()
	for row: Control in _alert_rows:
		if row is HBoxContainer:
			row.add_theme_constant_override("separation", _px(1.6))


## Warning triangle, map pin, or a tick in a circle, inside the icon's square.
func _draw_alert_icon(icon: Control, kind: String, color: Color) -> void:
	var s: float = minf(icon.size.x, icon.size.y)
	if s <= 0.0:
		return
	var dark: Color = Color(0.1, 0.1, 0.12)
	var line: float = maxf(1.0, 0.12 * s)
	match kind:
		"warning":
			icon.draw_colored_polygon(PackedVector2Array([
					Vector2(0.5 * s, 0.05 * s), Vector2(0.97 * s, 0.9 * s), Vector2(0.03 * s, 0.9 * s)]), color)
			icon.draw_rect(Rect2(0.455 * s, 0.34 * s, 0.09 * s, 0.30 * s), dark)
			icon.draw_rect(Rect2(0.455 * s, 0.70 * s, 0.09 * s, 0.09 * s), dark)
		"pin":
			icon.draw_circle(Vector2(0.5 * s, 0.38 * s), 0.30 * s, color)
			icon.draw_colored_polygon(PackedVector2Array([
					Vector2(0.24 * s, 0.52 * s), Vector2(0.76 * s, 0.52 * s), Vector2(0.5 * s, 0.97 * s)]), color)
			icon.draw_circle(Vector2(0.5 * s, 0.38 * s), 0.12 * s, dark)
		"wave":
			# A seismograph trace.
			icon.draw_polyline(PackedVector2Array([
					Vector2(0.0, 0.55 * s), Vector2(0.2 * s, 0.55 * s), Vector2(0.32 * s, 0.15 * s),
					Vector2(0.5 * s, 0.9 * s), Vector2(0.65 * s, 0.3 * s), Vector2(0.78 * s, 0.55 * s),
					Vector2(1.0 * s, 0.55 * s)]), color, line)
		"bullet":
			icon.draw_circle(Vector2(0.5 * s, 0.5 * s), 0.38 * s, color)
		"check":
			icon.draw_circle(Vector2(0.5 * s, 0.5 * s), 0.47 * s, color)
			icon.draw_polyline(PackedVector2Array([
					Vector2(0.27 * s, 0.52 * s), Vector2(0.44 * s, 0.68 * s), Vector2(0.74 * s, 0.34 * s)]), dark, line)


func _build_shindo_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	_shindo_title = _label(GameText.get_text("phone.shindo.title"), 4.6)
	_shindo_title.add_theme_color_override("font_color", Color(0.62, 0.78, 1.0))
	_shindo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_shindo_title)
	_shindo_badge = _label(GameText.get_text("phone.shindo.badge"), 7.0)
	_shindo_badge.add_theme_color_override("font_color", ALERT_ORANGE)
	page.add_child(_shindo_badge)
	_shindo_none = _label(GameText.get_text("phone.shindo.none"), 3.8)
	_shindo_none.add_theme_color_override("font_color", MUTED_COLOR)
	_shindo_none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_shindo_none)
	_shindo_bar = Control.new()
	_shindo_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shindo_bar.draw.connect(_draw_scale_bar.bind(_shindo_bar))
	page.add_child(_shindo_bar)
	var caption: Label = _label(GameText.get_text("phone.shindo.scale_caption"), 3.3)
	caption.add_theme_color_override("font_color", MUTED_COLOR)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(caption)
	for key: String in SHINDO_TEXT_KEYS:
		var paragraph: Label = _label(GameText.get_text(key), 4.2)
		paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		page.add_child(paragraph)
	return page


func _build_flashlight_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	var top_gap: Control = Control.new()
	top_gap.name = "TopGap"
	top_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(top_gap)
	_flashlight_button = PanelContainer.new()
	_flashlight_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flashlight_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(_flashlight_button)
	_flashlight_label = _label("", 8.0)
	_flashlight_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flashlight_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flashlight_button.add_child(_flashlight_label)
	_flashlight_state = _label("", 4.0)
	_flashlight_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_flashlight_state)
	return page


func _build_map_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	map_view = PhoneMapView.new()
	map_view.name = "MapView"
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(map_view)
	return page


## Chat App: the friend's name with a round avatar, then their messages as bubbles (all built
## up front and shown as they arrive), then "... is typing" while the next one is on its way.
func _build_chat_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	var contact_name: String = GameText.get_text("phone.chat.contact")
	var contact: HBoxContainer = HBoxContainer.new()
	contact.name = "Contact"
	contact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(contact)
	_chat_avatar = Panel.new()
	_chat_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contact.add_child(_chat_avatar)
	_chat_avatar_letter = _label(contact_name.left(1), 4.2)
	_chat_avatar_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chat_avatar_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chat_avatar_letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chat_avatar.add_child(_chat_avatar_letter)
	var name_label: Label = _label(contact_name, 4.4)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contact.add_child(name_label)
	_chat_empty = _label(GameText.get_text("phone.chat.empty"), 3.8)
	_chat_empty.add_theme_color_override("font_color", MUTED_COLOR)
	page.add_child(_chat_empty)
	for key: String in PhoneChat.MESSAGE_KEYS:
		var bubble: PanelContainer = PanelContainer.new()
		bubble.name = "Bubble"
		bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var text: Label = _label(GameText.get_text(key), 3.3)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bubble.add_child(text)
		page.add_child(bubble)
		_chat_bubbles.append(bubble)
	_chat_typing_label = _label(GameText.format("phone.chat.typing", [contact_name]), 3.3)
	_chat_typing_label.add_theme_color_override("font_color", CHAT_TEAL.lightened(0.3))
	page.add_child(_chat_typing_label)
	return page


## Shows the messages that have arrived and the typing line.
func _refresh_chat() -> void:
	if _chat_empty == null:
		return
	for i: int in _chat_bubbles.size():
		_chat_bubbles[i].visible = i < chat.arrived_count
	_chat_empty.visible = not chat.has_messages() and not _chat_typing
	_chat_typing_label.visible = _chat_typing


func _style_chat() -> void:
	if _chat_avatar == null:
		return
	var diameter: int = _px(9.0)
	_chat_avatar.custom_minimum_size = Vector2(diameter, diameter)
	_chat_avatar.add_theme_stylebox_override("panel", _box(CHAT_TEAL, 4.5))
	_chat_avatar_letter.add_theme_color_override("font_color", Color.WHITE)
	_pages[PhoneHome.APP_CHAT].get_node("Contact").add_theme_constant_override("separation", _px(2.2))
	# Tighter than the other pages, so the whole conversation fits above the close prompt.
	_pages[PhoneHome.APP_CHAT].add_theme_constant_override("separation", _px(1.4))
	for bubble: PanelContainer in _chat_bubbles:
		# The friend's bubbles: rounded, with the sharp corner at the top left (their side).
		var style: StyleBoxFlat = _box(CHAT_BUBBLE_COLOR, 3.6)
		style.corner_radius_top_left = _px(0.8)
		style.set_content_margin_all(_px(1.8))
		style.content_margin_left = _px(2.4)
		style.border_width_left = _px(0.6)
		style.border_color = CHAT_TEAL
		bubble.add_theme_stylebox_override("panel", style)


func _build_controls_page() -> VBoxContainer:
	var page: VBoxContainer = _page_column()
	var rows: Array[Array] = [
		[[&"phone_toggle"], "phone.controls.take_out"],
		[[&"phone_up", &"phone_down", &"phone_left", &"phone_right"], "phone.controls.move"],
		[[&"phone_select"], "phone.controls.open"],
		[[&"phone_back"], "phone.controls.back"],
	]
	for row: Array in rows:
		# One key cap per key; the caps wrap onto a second line on a narrow phone.
		var entry: VBoxContainer = VBoxContainer.new()
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(entry)
		var caps: HFlowContainer = HFlowContainer.new()
		caps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(caps)
		_cap_rows.append(caps)
		for action: StringName in row[0]:
			var cap: PanelContainer = PanelContainer.new()
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.add_child(_label(InputLabels.for_action(action), 3.7))
			caps.add_child(cap)
			_key_caps.append(cap)
		var what: Label = _label(GameText.get_text(row[1]), 4.0)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.add_theme_color_override("font_color", MUTED_COLOR.lightened(0.15))
		entry.add_child(what)
	return page


## A label that ignores the mouse and whose font size is `size_units` phone units.
func _label(text: String, size_units: float) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", TEXT_COLOR)
	_fonts[label] = size_units
	return label


func _register_fonts() -> void:
	_fonts[clock_label] = 3.8
	_fonts[big_clock] = BIG_CLOCK_UNITS
	_fonts[banner_label] = 3.2
	_fonts[banner_title] = 3.9
	_fonts[header_title] = 4.4
	_fonts[hint_left] = 3.4
	_fonts[hint_right] = 3.4
	_fonts[close_label] = 4.4
	for label: Control in [clock_label, big_clock, banner_label, banner_title, header_title,
			hint_left, hint_right, close_label]:
		label.add_theme_color_override("font_color", TEXT_COLOR)
	hint_left.add_theme_color_override("font_color", MUTED_COLOR)
	hint_right.add_theme_color_override("font_color", MUTED_COLOR)
	banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.75))
	big_clock.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))


func _fill_static_text() -> void:
	_fill_banner()


## The lock-screen banner: the earthquake alert, or in message mode the Chat App notification.
func _fill_banner() -> void:
	if _message_mode:
		banner_label.text = GameText.get_text("phone.chat.banner_label")
		banner_title.text = GameText.format("phone.chat.banner_title", [GameText.get_text("phone.chat.contact")])
		banner_label.add_theme_color_override("font_color", Color(0.75, 0.97, 0.95))
	else:
		banner_label.text = GameText.get_text("phone.alert.banner_label")
		banner_title.text = GameText.get_text("phone.alert.title")
		banner_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.75))


# --- Layout and style (all sizes in phone units) ----------------------------------------

func _on_viewport_size_changed() -> void:
	_layout()


func _layout() -> void:
	var view: Vector2 = _view_size()
	var share: float = ALERT_HEIGHT_SHARE if _alert_mode or _message_mode else HEIGHT_SHARE
	var height: float = maxf(view.y * share, MIN_HEIGHT)
	for line: Label in _alert_lines:
		_fonts[line] = _alert_font_base[line] * (ALERT_MODE_SCALE if _alert_mode else 1.0)
	_u = height / 100.0
	_phone_size = Vector2(roundf(height * ASPECT), roundf(height))
	phone.pivot_offset = _phone_size * 0.5
	_place_phone()
	_apply_style()


## The visible viewport in canvas units (the base size outside the tree, e.g. in unit tests).
func _view_size() -> Vector2:
	if not is_inside_tree():
		return Vector2(1152, 648)
	return get_viewport().get_visible_rect().size


## Anchored to the bottom-right corner; slides down by its own height plus the edge gap.
func _place_phone() -> void:
	if phone == null:
		return
	var view: Vector2 = _view_size()
	var edge: float = roundf(view.y * EDGE_SHARE)
	var hidden_shift: float = (1.0 - _slide) * (_phone_size.y + edge + 8.0 * _u)
	phone.offset_left = -edge - _phone_size.x + _shake_offset.x
	phone.offset_right = -edge + _shake_offset.x
	phone.offset_top = -edge - _phone_size.y + hidden_shift + _shake_offset.y
	phone.offset_bottom = -edge + hidden_shift + _shake_offset.y


func _box(color: Color, radius_units: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(radius_units * _u))
	style.anti_aliasing = true
	return style


func _px(units: float) -> int:
	return maxi(1, roundi(units * _u))


func _apply_style() -> void:
	for control: Control in _fonts:
		control.add_theme_font_size_override("font_size", maxi(8, roundi(_fonts[control] * _u)))

	# Body: dark metal with a thin lighter rim and a soft shadow.
	var body: StyleBoxFlat = _box(BODY_COLOR, 9.0)
	body.set_border_width_all(_px(0.55))
	body.border_color = BEZEL_COLOR
	body.shadow_color = Color(0, 0, 0, 0.45)
	body.shadow_size = _px(3.0)
	body.shadow_offset = Vector2(0, _px(1.0))
	phone.add_theme_stylebox_override("panel", body)
	for side: String in ["left", "right", "top", "bottom"]:
		bezel.add_theme_constant_override("margin_" + side, _px(2.0))
	screen.add_theme_stylebox_override("panel", _box(Color.BLACK, 7.2))

	# Camera pill at the top centre of the screen.
	var notch_size: Vector2 = Vector2(_px(13.0), _px(3.4))
	notch.offset_left = -notch_size.x * 0.5
	notch.offset_right = notch_size.x * 0.5
	notch.offset_top = _px(1.6)
	notch.offset_bottom = _px(1.6) + notch_size.y
	notch.add_theme_stylebox_override("panel", _box(Color(0.02, 0.02, 0.03), 2.0))

	layout.add_theme_constant_override("margin_left", _px(3.6))
	layout.add_theme_constant_override("margin_right", _px(3.6))
	layout.add_theme_constant_override("margin_top", _px(1.4))
	layout.add_theme_constant_override("margin_bottom", _px(2.6))
	column.add_theme_constant_override("separation", _px(1.6))
	footer.add_theme_constant_override("separation", 0)
	status_bar.add_theme_constant_override("separation", _px(1.2))
	status_bar.custom_minimum_size.y = _px(6.0)
	signal_slot.custom_minimum_size = Vector2(_px(5.2), _px(4.4))
	battery_slot.custom_minimum_size = Vector2(_px(6.4), _px(4.4))
	signal_slot.queue_redraw()
	battery_slot.queue_redraw()

	home_page.add_theme_constant_override("separation", _px(1.5))
	var banner_style: StyleBoxFlat = _box(Color(0.04, 0.3, 0.32) if _message_mode else Color(0.55, 0.08, 0.06), 3.0)
	banner_style.border_width_left = _px(1.1)
	banner_style.border_color = CHAT_TEAL.lightened(0.25) if _message_mode else ALERT_ORANGE
	banner_style.set_content_margin_all(_px(2.2))
	banner.add_theme_stylebox_override("panel", banner_style)

	app_grid.add_theme_constant_override("h_separation", _px(2.0))
	app_grid.add_theme_constant_override("v_separation", _px(1.0))
	for slot: Control in _icon_slots:
		slot.custom_minimum_size = Vector2(_px(ICON_UNITS), _px(ICON_UNITS))
		_style_fallback_icon(slot)
	for tile: PanelContainer in _tiles:
		var tile_column: VBoxContainer = tile.get_node("Column")
		tile_column.add_theme_constant_override("separation", _px(0.6))
	_refresh_selection()

	header_row.add_theme_constant_override("separation", _px(2.0))
	# Tighter lines for the two-line headings.
	header_title.add_theme_constant_override("line_spacing", -_px(1.0))
	banner_title.add_theme_constant_override("line_spacing", -_px(1.0))
	header_icon.custom_minimum_size = Vector2(_px(7.5), _px(7.5))
	_style_fallback_icon(header_icon)
	_apply_header_style()
	app_body.add_theme_constant_override("separation", _px(2.0))
	_style_scroll_bar()
	for page: Control in _pages.values():
		page.add_theme_constant_override("separation", _px(2.2))
	# The alert has more blocks than the other pages: a little tighter, so it fits without scrolling.
	_pages[PhoneHome.APP_ALERTS].add_theme_constant_override("separation", _px(1.0))
	_style_alert_cards()
	_style_chat()
	if map_view != null:
		map_view.custom_minimum_size.y = _px(52.0)
	if _shindo_bar != null:
		_shindo_bar.custom_minimum_size.y = _px(7.0)
		_shindo_bar.queue_redraw()
	if _alert_bar != null:
		_alert_bar.custom_minimum_size.y = _px(3.2)
		_alert_bar.queue_redraw()
	if _flashlight_button != null:
		var diameter: int = _px(34.0)
		_flashlight_button.custom_minimum_size = Vector2(diameter, diameter)
		var top_gap: Control = _pages[PhoneHome.APP_FLASHLIGHT].get_node("TopGap")
		top_gap.custom_minimum_size.y = _px(7.0)
		_refresh_flashlight()
	for caps: HFlowContainer in _cap_rows:
		caps.add_theme_constant_override("h_separation", _px(1.2))
		caps.add_theme_constant_override("v_separation", _px(1.0))
		caps.get_parent().add_theme_constant_override("separation", _px(0.6))
	for cap: PanelContainer in _key_caps:
		var cap_style: StyleBoxFlat = _box(Color(1, 1, 1, 0.1), 1.4)
		cap_style.set_border_width_all(_px(0.3))
		cap_style.border_width_bottom = _px(0.8)
		cap_style.border_color = Color(1, 1, 1, 0.35)
		cap_style.content_margin_left = _px(2.0)
		cap_style.content_margin_right = _px(2.0)
		cap_style.content_margin_top = _px(0.4)
		cap_style.content_margin_bottom = _px(0.4)
		cap.add_theme_stylebox_override("panel", cap_style)

	if clips_view != null:
		clips_view.apply_unit(_u)

	var pill: StyleBoxFlat = _box(ALERT_RED, 4.0)
	pill.set_border_width_all(_px(0.4))
	pill.border_color = ALERT_ORANGE
	pill.content_margin_left = _px(5.0)
	pill.content_margin_right = _px(5.0)
	pill.content_margin_top = _px(1.0)
	pill.content_margin_bottom = _px(1.0)
	close_pill.add_theme_stylebox_override("panel", pill)


## A thin bar that only shows when the page is longer than the screen.
func _style_scroll_bar() -> void:
	var bar: VScrollBar = app_scroll.get_v_scroll_bar()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track: StyleBoxFlat = _box(Color(1, 1, 1, 0.08), 1.0)
	track.content_margin_left = _px(0.5)
	track.content_margin_right = _px(0.5)
	var grabber: StyleBoxFlat = _box(Color(1, 1, 1, 0.55), 1.0)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, grabber)
	app_scroll.add_theme_constant_override("scrollbar_h_separation", _px(1.2))


func _apply_header_style() -> void:
	if app_header == null:
		return
	var app_id: String = home.current_app
	var style: StyleBoxFlat
	# The red warning header only once there is an alert to show.
	if app_id == PhoneHome.APP_ALERTS and home.alert_received:
		style = _box(ALERT_RED, 3.0)
		style.border_width_bottom = _px(1.0)
		style.border_color = ALERT_ORANGE
		header_title.add_theme_font_size_override("font_size", maxi(8, roundi(4.0 * _u)))
	else:
		style = _box(Color(0.13, 0.14, 0.19, 0.95), 3.0)
		style.border_width_bottom = _px(0.6)
		style.border_color = APP_COLORS.get(app_id, MUTED_COLOR)
		header_title.add_theme_font_size_override("font_size", maxi(8, roundi(_fonts[header_title] * _u)))
	style.set_content_margin_all(_px(1.8))
	app_header.add_theme_stylebox_override("panel", style)


func _tile_style(selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = _box(Color(1, 1, 1, 0.2) if selected else Color(0, 0, 0, 0.18), 4.0)
	style.set_border_width_all(_px(0.6))
	style.border_color = Color(1, 1, 1, 0.9) if selected else Color(1, 1, 1, 0.06)
	style.set_content_margin_all(_px(TILE_MARGIN_UNITS))
	if selected:
		style.shadow_color = Color(1, 1, 1, 0.18)
		style.shadow_size = _px(1.5)
	return style


# --- Drawn fallbacks and decorations ----------------------------------------------------

func _draw_signal_fallback(slot: Control) -> void:
	var bars: int = 4
	var gap: float = slot.size.x * 0.08
	var bar_width: float = (slot.size.x - gap * (bars - 1)) / bars
	for i: int in bars:
		var bar_height: float = slot.size.y * (0.35 + 0.65 * float(i) / (bars - 1))
		var rect: Rect2 = Rect2(i * (bar_width + gap), slot.size.y - bar_height, bar_width, bar_height)
		slot.draw_rect(rect, TEXT_COLOR)


func _set_battery_level(value: float) -> void:
	battery_level = value
	battery_slot.queue_redraw()


func _draw_battery_fallback(slot: Control) -> void:
	var tip: float = slot.size.x * 0.1
	var body: Rect2 = Rect2(0, slot.size.y * 0.1, slot.size.x - tip, slot.size.y * 0.8)
	var line: float = maxf(1.0, 0.3 * _u)
	slot.draw_rect(body, TEXT_COLOR, false, line)
	slot.draw_rect(Rect2(body.end.x, slot.size.y * 0.35, tip, slot.size.y * 0.3), TEXT_COLOR)
	var inner: Rect2 = body.grow(-line * 1.6)
	inner.size.x *= battery_level
	var fill: Color = Color(0.45, 0.9, 0.5) if battery_level > 0.2 else Color(0.95, 0.35, 0.3)
	slot.draw_rect(inner, fill)


## The shindo scale 0 - 7 as ten blocks from calm green to red; 5 Upper is raised and outlined.
func _draw_scale_bar(bar: Control) -> void:
	var gap: float = maxf(1.0, 0.5 * _u)
	var block: float = (bar.size.x - gap * (SHINDO_LEVELS - 1)) / SHINDO_LEVELS
	for i: int in SHINDO_LEVELS:
		var t: float = float(i) / (SHINDO_LEVELS - 1)
		var color: Color = Color(0.3, 0.75, 0.45).lerp(Color(0.95, 0.75, 0.2), minf(t * 1.6, 1.0))
		color = color.lerp(Color(0.88, 0.2, 0.15), clampf((t - 0.55) * 2.2, 0.0, 1.0))
		# 5 Upper is only raised once the alert has reported it.
		var highlighted: bool = home.alert_received and i == SHINDO_HIGHLIGHT
		var height: float = bar.size.y * (1.0 if highlighted else 0.55)
		var rect: Rect2 = Rect2(i * (block + gap), bar.size.y - height, block, height)
		if not highlighted:
			color.a = 0.55
		bar.draw_rect(rect, color)
		if highlighted:
			bar.draw_rect(rect, Color.WHITE, false, maxf(1.0, 0.4 * _u))
