extends "res://tests/unit_test_base.gd"
## PhoneFeed: the rules of the phone's Clips app (order, looping, likes, the earthquake post).


func test_every_post_has_stats_and_a_colour() -> void:
	for id: String in PhoneFeed.FEED_ORDER + [PhoneFeed.QUAKE_POST]:
		check(PhoneFeed.STATS.has(id) and PhoneFeed.STATS[id].size() == 3, "stats for " + id)
		check(PhoneFeed.COLORS.has(id), "colour for " + id)
	check(not PhoneFeed.FEED_ORDER.has(PhoneFeed.QUAKE_POST), "the earthquake post is not in the normal feed")


func test_move_loops_both_ways() -> void:
	var feed: PhoneFeed = PhoneFeed.new()
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[0], "starts at the top")
	feed.move(1)
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[1], "next")
	feed.move(-2)
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[-1], "previous from the top loops to the end")
	feed.move(1)
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[0], "next from the end loops to the top")


func test_likes() -> void:
	var feed: PhoneFeed = PhoneFeed.new()
	var id: String = feed.current_id()
	var base: int = PhoneFeed.STATS[id][0]
	check_eq(feed.like_count(id), base, "base count")
	check(feed.toggle_like(), "liked")
	check(feed.is_liked(id), "is liked")
	check_eq(feed.like_count(id), base + 1, "one more like")
	feed.move(1)
	check(not feed.is_liked(feed.current_id()), "likes are per post")
	feed.move(-1)
	check(not feed.toggle_like(), "unliked")
	check_eq(feed.like_count(id), base, "back to the base count")


func test_quake_post_is_pinned_first() -> void:
	var feed: PhoneFeed = PhoneFeed.new()
	feed.move(3)
	feed.set_quake_pinned(true)
	check_eq(feed.index, 0, "pinning jumps to the top")
	check_eq(feed.current_id(), PhoneFeed.QUAKE_POST, "earthquake post first")
	check_eq(feed.post_ids().size(), PhoneFeed.FEED_ORDER.size() + 1, "one extra post")
	feed.move(1)
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[0], "then the normal feed")
	feed.set_quake_pinned(true)
	check_eq(feed.current_id(), PhoneFeed.FEED_ORDER[0], "pinning again keeps the place")


func test_format_count() -> void:
	check_eq(PhoneFeed.format_count(845), "845", "under a thousand")
	check_eq(PhoneFeed.format_count(1000), "1K", "a thousand")
	check_eq(PhoneFeed.format_count(15488), "15.4K", "rounded down to one decimal")
	check_eq(PhoneFeed.format_count(902117), "902.1K", "hundreds of thousands")
	check_eq(PhoneFeed.format_count(1250000), "1.2M", "millions")
