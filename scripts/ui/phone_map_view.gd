class_name PhoneMapView
extends Control
## The smartphone's Map app (Screen 11, #12): the town map centred on the player, with an
## arrow for where the player is facing, like a street map app. The map image comes from
## docs/models/make_phone_map.py (roads, buildings, the player's building marked YOUR HOME,
## the store and the school name; it does not show the shelter or the way there); redraw it
## when the town layout changes.
##
## Map orientation: up on the screen is world +Z (the school side of the apartment) and
## right is world -X. The phone never reads the player itself: ScreenFlow passes the pose
## through Smartphone.set_map_pose() while the phone is out.

const MAP_PATH: String = "res://assets/images/phone/town_map.png"
## The world point at the image's top-left corner and the image scale. Must match
## make_phone_map.py (MAP_LEFT_X, MAP_TOP_Z, PIXELS_PER_METRE).
const MAP_LEFT_X: float = 80.0
const MAP_TOP_Z: float = 85.0
const PIXELS_PER_METRE: float = 6.0
## How many metres of the town fit across the map at each zoom step; ZOOM_DEFAULT is the start.
const VIEW_WIDTHS: Array[float] = [150.0, 90.0, 50.0]
const ZOOM_DEFAULT: int = 1

const BACKGROUND: Color = Color(0.1, 0.12, 0.14)
const YOU_COLOR: Color = Color(0.2, 0.55, 1.0)
const YOU_RING: Color = Color(1, 1, 1)

var zoom_index: int = ZOOM_DEFAULT
var _map: Texture2D = null
var _position: Vector3 = Vector3.ZERO
var _forward: Vector3 = Vector3(0, 0, -1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if ResourceLoader.exists(MAP_PATH):
		_map = load(MAP_PATH)


## Where the player is and the way they face (any vector; only x and z are used).
func set_pose(world_position: Vector3, forward: Vector3) -> void:
	_position = world_position
	if Vector2(forward.x, forward.z).length() > 0.001:
		_forward = forward
	if is_visible_in_tree():
		queue_redraw()


## Steps the zoom (+1 = closer). Returns true if it changed.
func zoom(step: int) -> bool:
	var new_index: int = clampi(zoom_index + step, 0, VIEW_WIDTHS.size() - 1)
	if new_index == zoom_index:
		return false
	zoom_index = new_index
	queue_redraw()
	return true


## A world position in map image pixels.
static func world_to_map(world_position: Vector3) -> Vector2:
	return Vector2(MAP_LEFT_X - world_position.x, MAP_TOP_Z - world_position.z) * PIXELS_PER_METRE


## A world direction as a screen direction on the map (normalised).
static func heading_on_map(forward: Vector3) -> Vector2:
	return Vector2(-forward.x, -forward.z).normalized()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _map == null or size.x <= 0.0:
		return
	var metres_to_screen: float = size.x / VIEW_WIDTHS[zoom_index]
	var image_to_screen: float = metres_to_screen / PIXELS_PER_METRE
	var you: Vector2 = world_to_map(_position)
	# Centre the map on the player, but never scroll past the map's edges: near an edge
	# the player's arrow moves off the centre instead.
	var half: Vector2 = size * 0.5 / image_to_screen
	var map_size: Vector2 = _map.get_size()
	var view_centre: Vector2 = Vector2(
			clampf(you.x, half.x, maxf(half.x, map_size.x - half.x)),
			clampf(you.y, half.y, maxf(half.y, map_size.y - half.y)))
	var origin: Vector2 = size * 0.5 - view_centre * image_to_screen
	draw_texture_rect(_map, Rect2(origin, map_size * image_to_screen), false)
	_draw_you(origin + you * image_to_screen)


## The player: a blue dot with a white ring and a pointed arrow towards the facing.
func _draw_you(centre: Vector2) -> void:
	var radius: float = maxf(5.0, size.x * 0.035)
	var dir: Vector2 = heading_on_map(_forward)
	var side: Vector2 = Vector2(-dir.y, dir.x)
	var outline: PackedVector2Array = PackedVector2Array([
		centre + dir * radius * 2.9, centre + side * radius * 1.25, centre - side * radius * 1.25])
	draw_colored_polygon(outline, YOU_RING)
	draw_circle(centre, radius * 1.3, YOU_RING)
	var arrow: PackedVector2Array = PackedVector2Array([
		centre + dir * radius * 2.4, centre + side * radius * 0.85, centre - side * radius * 0.85])
	draw_colored_polygon(arrow, YOU_COLOR)
	draw_circle(centre, radius, YOU_COLOR)
