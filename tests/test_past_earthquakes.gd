extends "res://tests/unit_test_base.gd"
## PastEarthquakes data for the Learn More panel (#21).

const EXPECTED_IDS: Array[String] = ["kanto_1923", "hanshin_1995", "tohoku_2011", "kumamoto_2016", "noto_2024"]
const TEXT_FIELDS: Array[String] = ["name", "subtitle", "tagline", "story", "lessons", "archive_name", "archive_url", "sources"]


func _ascii_only(text: String) -> bool:
	for i: int in text.length():
		if text.unicode_at(i) > 126 and text[i] != "\n":
			return false
	return true


func test_five_earthquakes_in_order() -> void:
	var found: Array[String] = []
	var last_year: int = 0
	for quake: Dictionary in PastEarthquakes.QUAKES:
		found.append(quake["id"])
		check(int(quake["year"]) > last_year, "%s is after the previous one" % quake["id"])
		last_year = quake["year"]
	check_eq(found, EXPECTED_IDS, "earthquake IDs")


func test_every_page_is_complete() -> void:
	for quake: Dictionary in PastEarthquakes.QUAKES:
		var id: String = quake["id"]
		for field: String in TEXT_FIELDS:
			var value: String = quake.get(field, "")
			check(value != "", "%s has %s" % [id, field])
			check(_ascii_only(value), "%s %s uses only plain ASCII (web font)" % [id, field])
		check(String(quake["archive_url"]).begins_with("https://"), "%s archive is https" % id)
		check(quake["accent"] is Color, "%s has an accent color" % id)
		var facts: Array = quake["facts"]
		check(facts.size() >= 4, "%s has at least 4 facts" % id)
		for fact: Array in facts:
			check(fact.size() == 2 and fact[0] != "" and fact[1] != "", "%s fact has a label and a value" % id)
			check(_ascii_only(fact[0]) and _ascii_only(fact[1]), "%s fact is plain ASCII" % id)


func test_photos_exist_and_have_credits() -> void:
	for quake: Dictionary in PastEarthquakes.QUAKES:
		var photos: Array = quake["photos"]
		check(photos.size() >= 2, "%s has at least 2 photos" % quake["id"])
		for photo: Dictionary in photos:
			var path: String = photo.get("path", "")
			check(ResourceLoader.exists(path), "photo file %s exists" % path)
			check(String(photo.get("credit", "")).contains("Wikimedia Commons"), "%s has a credit line" % path)
			check(String(photo.get("caption", "")) != "", "%s has a caption" % path)
			check(_ascii_only(photo.get("caption", "")) and _ascii_only(photo.get("credit", "")), "%s text is plain ASCII" % path)


func test_lookup_by_id() -> void:
	check_eq(PastEarthquakes.get_quake("noto_2024")["year"], 2024, "lookup")
	check(PastEarthquakes.get_quake("nope").is_empty(), "unknown id")


func test_ui_text_is_ascii() -> void:
	for key: String in PastEarthquakes.UI:
		check(_ascii_only(PastEarthquakes.UI[key]), "UI %s" % key)
	for section: Array in ScoreTexts.LEARN_MORE:
		check(_ascii_only(section[1]) and _ascii_only(section[2]), "Staying Safe %s is plain ASCII" % section[0])
