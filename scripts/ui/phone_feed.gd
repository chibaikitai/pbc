class_name PhoneFeed
extends RefCounted
## Rules of the phone's Clips app (a short-video feed, Screen 11 / #12), kept apart from its
## presentation (PhoneClipsView). Up / Down move through the posts (the feed loops), Enter
## likes or unlikes the current post. Once the earthquake alert has arrived, a post about
## the earthquake is pinned to the top. No nodes, so unit tests can use it directly.
##
## The posts are made up for the game: the creators, captions and numbers are not real.
## Each post's text lives in GameText under phone.clips.<id>.user / .caption / .music, and
## its picture is assets/icons/phone/clips/post_<id>.svg.

const QUAKE_POST: String = "quake"
## The feed in order, before the earthquake.
const FEED_ORDER: Array[String] = ["ramen", "bag", "cat", "dance", "shelf", "onigiri", "skyline", "drill"]

## Likes, comments and shares shown for each post (before the player's own like).
const STATS: Dictionary[String, Array] = {
	"ramen": [48213, 1204, 356],
	"bag": [126480, 3311, 18902],
	"cat": [902117, 15880, 40233],
	"dance": [33750, 845, 210],
	"shelf": [71904, 2290, 9655],
	"onigiri": [15488, 3907, 402],
	"skyline": [208311, 1876, 5120],
	"drill": [54026, 1532, 7741],
	"quake": [3912, 2873, 1490],
}

## Each post's colour: its creator's avatar, and the background if the picture is missing.
const COLORS: Dictionary[String, Color] = {
	"ramen": Color(0.86, 0.36, 0.42),
	"bag": Color(0.2, 0.62, 0.45),
	"cat": Color(0.95, 0.6, 0.2),
	"dance": Color(0.62, 0.35, 0.9),
	"shelf": Color(0.55, 0.42, 0.3),
	"onigiri": Color(0.25, 0.55, 0.85),
	"skyline": Color(0.95, 0.5, 0.25),
	"drill": Color(0.9, 0.72, 0.15),
	"quake": Color(0.85, 0.2, 0.15),
}

## Index into post_ids() of the post on screen.
var index: int = 0
## Post ids the player has liked.
var liked: Dictionary[String, bool] = {}
## True once the earthquake alert has arrived: the earthquake post is first in the feed.
var quake_pinned: bool = false


func post_ids() -> Array[String]:
	var ids: Array[String] = []
	if quake_pinned:
		ids.append(QUAKE_POST)
	ids.append_array(FEED_ORDER)
	return ids


func current_id() -> String:
	var ids: Array[String] = post_ids()
	return ids[clampi(index, 0, ids.size() - 1)]


## Moves to the next (+1) or previous (-1) post; the feed loops at both ends.
func move(direction: int) -> void:
	var count: int = post_ids().size()
	index = posmod(index + direction, count)


## Pins or unpins the earthquake post. Pinning shows it first, so the feed starts at the top.
func set_quake_pinned(on: bool) -> void:
	if on == quake_pinned:
		return
	quake_pinned = on
	index = 0


## Likes or unlikes the current post. Returns true if it is now liked.
func toggle_like() -> bool:
	var id: String = current_id()
	if liked.get(id, false):
		liked.erase(id)
		return false
	liked[id] = true
	return true


func is_liked(id: String) -> bool:
	return liked.get(id, false)


func like_count(id: String) -> int:
	return int(STATS[id][0]) + (1 if is_liked(id) else 0)


func comment_count(id: String) -> int:
	return int(STATS[id][1])


func share_count(id: String) -> int:
	return int(STATS[id][2])


## Short counts as the app shows them: 845, 15.4K, 902.1K, 1.2M.
static func format_count(count: int) -> String:
	if count < 1000:
		return str(count)
	if count < 1000000:
		return _one_decimal(count / 1000.0) + "K"
	return _one_decimal(count / 1000000.0) + "M"


## One decimal place, rounded down, without a trailing ".0" (15.0 -> "15", 15.48 -> "15.4").
static func _one_decimal(value: float) -> String:
	var tenths: int = floori(value * 10.0 + 0.0001)
	if tenths % 10 == 0:
		return str(tenths / 10)
	return "%d.%d" % [tenths / 10, tenths % 10]
