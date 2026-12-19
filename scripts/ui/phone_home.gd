class_name PhoneHome
extends RefCounted
## Rules of the smartphone (Screen 11, #12), kept apart from its presentation (Smartphone).
## The home screen is a grid of apps; the arrow keys move the selection (clamped at the
## edges, no wrap), Enter opens the selected app and Back returns to the home screen.
## Also holds the phone flashlight's on/off state. No nodes, so unit tests can use it directly.

const APP_ALERTS: String = "alerts"
const APP_SHINDO: String = "shindo"
const APP_FLASHLIGHT: String = "flashlight"
const APP_CONTROLS: String = "controls"
const APP_CLIPS: String = "clips"
const APP_MAP: String = "map"
## Chat App: messages from the player's friend (PhoneChat). The first one arrives in the lobby.
const APP_CHAT: String = "chat"

## The apps in reading order (left to right, top to bottom). Ids are fixed by the contract.
## The Chat App sits near the top (next to Alerts); Shindo moved to the last row in its place.
const APP_IDS: Array[String] = [APP_ALERTS, APP_CHAT, APP_FLASHLIGHT, APP_CONTROLS, APP_CLIPS, APP_MAP,
		APP_SHINDO]
const COLUMNS: int = 2

## Index into APP_IDS of the highlighted app.
var selected_index: int = 0
## The open app's id, or "" on the home screen.
var current_app: String = ""
var flashlight_on: bool = false
## False until the earthquake alert arrives: before that, Alerts is empty and Shindo shows
## only the general scale, so the phone never reports an earthquake that has not happened.
var alert_received: bool = false


static func rows() -> int:
	return ceili(float(APP_IDS.size()) / COLUMNS)


## Moves the selection by whole cells. Returns true if the selection changed.
func move(dx: int, dy: int) -> bool:
	var column: int = selected_index % COLUMNS
	var row: int = selected_index / COLUMNS
	var new_column: int = clampi(column + dx, 0, COLUMNS - 1)
	var new_row: int = clampi(row + dy, 0, rows() - 1)
	var new_index: int = new_row * COLUMNS + new_column
	# A short last row: stay put rather than land on an empty cell.
	if new_index >= APP_IDS.size() or new_index == selected_index:
		return false
	selected_index = new_index
	return true


func selected_app_id() -> String:
	return APP_IDS[selected_index]


## Selects an app by id. Returns false for an unknown id.
func select_app(app_id: String) -> bool:
	var index: int = APP_IDS.find(app_id)
	if index < 0:
		return false
	selected_index = index
	return true


func is_home() -> bool:
	return current_app == ""


## Opens the selected app and returns its id.
func open_selected() -> String:
	current_app = selected_app_id()
	return current_app


## Opens an app by id (the alert opens Alerts on its own). Returns false for an unknown id.
func open_app(app_id: String) -> bool:
	if not select_app(app_id):
		return false
	current_app = app_id
	return true


## Back from an app to the home screen. Returns false when already home
## (the caller then puts the phone away).
func go_back() -> bool:
	if is_home():
		return false
	current_app = ""
	return true


## Returns the new state.
func toggle_flashlight() -> bool:
	flashlight_on = not flashlight_on
	return flashlight_on


## Back to the home screen with the first app selected (the flashlight state is kept).
func reset_navigation() -> void:
	selected_index = 0
	current_app = ""
