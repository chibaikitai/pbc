extends "res://tests/unit_test_base.gd"
## The character's hitorigoto hints: the text table, which hint comes next, the name tag, the
## "walked into the building" rule, and the once-per-run bookkeeping of the Monologue box.

const MonologueScript: GDScript = preload("res://scripts/ui/monologue.gd")
const GameStateScript: GDScript = preload("res://autoloads/game_state.gd")


func _is_plain_text(text: String) -> bool:
	# Only characters of the web build's built-in font: printable ASCII.
	for i: int in text.length():
		var code: int = text.unicode_at(i)
		if code < 32 or code > 126:
			return false
	return true


func test_every_line_is_plain_english_text() -> void:
	var all_lines: Array[String] = []
	all_lines.append_array(MonologueTexts.REDO)
	all_lines.append_array(MonologueTexts.ENTER_BUILDING)
	all_lines.append_array(MonologueTexts.SCHOOL_CROWD)
	all_lines.append_array(MonologueTexts.NEXT_HINTS.values())
	for line: String in all_lines:
		check(not line.strip_edges().is_empty(), "empty monologue line")
		check(_is_plain_text(line), "line has characters the web font lacks: %s" % line)
		check(line.length() <= 90, "line too long for the box: %s" % line)


func test_there_are_a_couple_of_random_entry_lines() -> void:
	check(MonologueTexts.ENTER_BUILDING.size() >= 2, "need a couple of entry lines")
	check(MonologueTexts.REDO.size() >= 1, "need a redo line")
	check(MonologueTexts.SCHOOL_CROWD.size() >= 1, "need a school crowd line")


func test_next_hint_follows_the_order_and_skips_done_steps() -> void:
	check_eq(MonologueTexts.next_hint_key(true, false, false, false), &"breaker", "breaker first")
	check_eq(MonologueTexts.next_hint_key(true, true, false, false), &"gas", "then the gas")
	check_eq(MonologueTexts.next_hint_key(true, true, true, false), &"bag", "then the bag")
	check_eq(MonologueTexts.next_hint_key(true, true, true, true), &"", "all done: nothing")
	check_eq(MonologueTexts.next_hint_key(true, false, true, false), &"breaker", "gas done, breaker not")


func test_no_hint_outside_the_fire_phase() -> void:
	check_eq(MonologueTexts.next_hint_key(false, false, false, false), &"", "no hint in PREP")


func test_every_hint_key_has_text() -> void:
	for key: StringName in [&"breaker", &"gas", &"bag"]:
		check(MonologueTexts.NEXT_HINTS.has(key), "missing hint text for %s" % key)


func test_name_tag_uses_the_typed_name_or_the_default() -> void:
	check_eq(MonologueTexts.tag_name("Aidan"), "Aidan", "typed name")
	check_eq(MonologueTexts.tag_name("  Aidan  "), "Aidan", "trimmed")
	check_eq(MonologueTexts.tag_name(""), MonologueTexts.DEFAULT_NAME, "empty falls back")
	check_eq(MonologueTexts.tag_name("   "), MonologueTexts.DEFAULT_NAME, "blank falls back")


func test_walking_into_the_building_is_ground_floor_and_past_the_front_wall() -> void:
	check(not MonologueTexts.is_inside_building(Vector3(2.2, -14.85, -14.6)), "start spot is outside")
	check(MonologueTexts.is_inside_building(Vector3(2.2, -14.85, -1.0)), "lobby is inside")
	check(not MonologueTexts.is_inside_building(Vector3(2.2, 0.1, -1.0)), "6F is not the entrance")


func test_game_state_keeps_the_name_across_runs() -> void:
	var state: Node = GameStateScript.new()
	state.set(&"character_name", "Aidan")
	state.call(&"reset_run")
	check_eq(state.get(&"character_name"), "Aidan", "reset_run keeps the name")
	state.free()


func test_each_key_speaks_once_per_run() -> void:
	var box: Monologue = MonologueScript.new()
	check(box.claim(&"enter_building"), "first claim speaks")
	check(not box.claim(&"enter_building"), "second claim stays quiet")
	box.reset()
	check(box.claim(&"enter_building"), "a new run may speak again")
	box.free()


func test_say_sets_the_line_and_the_tag_from_the_game_state() -> void:
	var state: Node = GameStateScript.new()
	state.set(&"character_name", "Aidan")
	var box: Monologue = MonologueScript.new()
	box.state_override = state
	box.say(ids(["Hello there."]))
	check_eq(box.current_line, "Hello there.", "line is showing")
	check_eq(box.current_name, "Aidan", "tag follows the typed name")
	check(box.is_talking(), "talking while a line shows")
	box.reset()
	check(not box.is_talking(), "reset empties the box")
	box.free()
	state.free()


func test_say_once_picks_one_of_the_lines_only_once() -> void:
	var box: Monologue = MonologueScript.new()
	box.say_once(&"enter_building", MonologueTexts.ENTER_BUILDING)
	check(MonologueTexts.ENTER_BUILDING.has(box.current_line), "one of the entry lines")
	var first: String = box.current_line
	box.reset()
	box.say_once(&"enter_building", MonologueTexts.ENTER_BUILDING)
	check(MonologueTexts.ENTER_BUILDING.has(box.current_line), "a new run speaks again")
	check(not first.is_empty(), "had a first line")
	box.say_once(&"enter_building", MonologueTexts.ENTER_BUILDING)
	box.free()
