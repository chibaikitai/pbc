class_name PastEarthquakes
extends RefCounted
## Text and data for the "Past Earthquakes" tab of the Learn More panel (Screen 20, #21).
## Every number comes from an official source listed in docs/content/past_earthquakes.md;
## keep both in step. Photo credits: assets/images/earthquakes/CREDITS.md.
## Plain ASCII only (no macrons or symbols): the web build's font has no other glyphs.

const UI: Dictionary[String, String] = {
	"tab_topics": "Staying Safe",
	"tab_quakes": "Past Earthquakes",
	"back": "Back",
	"facts": "Key facts",
	"what_happened": "What happened",
	"lessons": "Lessons for today",
	"prev": "Previous",
	"next": "Next",
	"photo_counter": "Photo %d of %d",
	"archive": "See photos and records: %s",
	"archive_note": "Opens an official website in your browser. Most pages are in Japanese.",
	"sources": "Sources: %s",
}

## One entry per earthquake, oldest first. "stats" are the three big numbers at the top of
## the page (from "facts"); "photos" entries: path, caption, credit.
const QUAKES: Array[Dictionary] = [
	{
		"id": "kanto_1923",
		"year": 1923,
		"name": "Great Kanto Earthquake",
		"subtitle": "1 September 1923, 11:58 - Magnitude 7.9",
		"tagline": "Fires spread across Tokyo and Yokohama.",
		"accent": Color("e07a3f"),
		"stats": [["Magnitude", "7.9"], ["Strongest shaking", "6 (old scale)"], ["Dead and missing", "105,385"]],
		"facts": [
			["Strongest shaking", "6, the top of the scale at that time (about shindo 7 by today's scale on the Sagami Bay coast and in southern Boso)"],
			["Dead and missing", "105,385"],
			["Died in fires", "91,781"],
			["Houses burned", "212,353"],
			["Houses destroyed by the shaking", "109,713"],
		],
		"story": "The earthquake struck just before noon, when many people were cooking lunch. Fires started in many places at once and spread through crowded wooden neighborhoods. About 92,000 of the 105,000 people who died were killed by fire, not by the shaking.",
		"lessons": "Stop fires from starting and from spreading. Earthquake-resistant buildings and open spaces such as parks and wide roads slow fires and give people a safe place to go. Neighbors helping each other saves lives.",
		"archive_name": "JMA photo album",
		"archive_url": "https://www.data.jma.go.jp/eqev/data/1923_09_01_kantoujishin/album.html",
		"sources": "Japan Meteorological Agency (2023); Cabinet Office disaster lessons report (2006)",
		"photos": [
			{"path": "res://assets/images/earthquakes/kanto_1923_1.jpg", "caption": "Total destruction in Tokyo after the 1923 Great Kanto earthquake.", "credit": "Photo: Unknown author, public domain, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/kanto_1923_2.jpg", "caption": "The Imperial Theatre in Tokyo, badly damaged and on fire after the 1923 earthquake.", "credit": "Photo: Unknown author, public domain, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/kanto_1923_3.jpg", "caption": "Destruction in Tokyo after the 1923 Great Kanto earthquake.", "credit": "Photo: Unknown author, public domain, via Wikimedia Commons"},
		],
	},
	{
		"id": "hanshin_1995",
		"year": 1995,
		"name": "Great Hanshin-Awaji Earthquake",
		"subtitle": "17 January 1995, 05:46 - Magnitude 7.3",
		"tagline": "Old houses collapsed on people while they slept.",
		"accent": Color("d95b5b"),
		"stats": [["Magnitude", "7.3"], ["Strongest shaking", "Shindo 7"], ["Dead", "6,434"]],
		"facts": [
			["Strongest shaking", "Shindo 7 in parts of Kobe, Ashiya, Nishinomiya, Takarazuka and northern Awaji Island"],
			["Dead", "6,434 (including about 900 who died later from the hard life after the disaster)"],
			["Missing", "3"],
			["Houses destroyed", "104,906"],
			["Buildings burned down", "7,036"],
		],
		"story": "The earthquake hit before dawn, while most people were asleep. Most of the people who died were crushed by collapsed houses or fallen furniture, and more than 90% of them died by 6:00, within about 15 minutes of the shaking. Fires then burned more than 7,000 buildings.",
		"lessons": "The houses that collapsed were mostly old ones built before today's earthquake-resistance standards. Make your home earthquake-resistant, and fix furniture to the wall, especially where you sleep.",
		"archive_name": "JMA photo album",
		"archive_url": "https://www.data.jma.go.jp/eqev/data/1995_01_17_hyogonanbu/album.html",
		"sources": "Fire and Disaster Management Agency final report (2006); Cabinet Office lessons archive",
		"photos": [
			{"path": "res://assets/images/earthquakes/hanshin_1995_1.jpg", "caption": "The collapsed Hanshin Expressway near Iwaya Intersection, Nada Ward, Kobe, on the day of the earthquake.", "credit": "Photo: Kobe City (Record of 1.17), CC BY 2.1 JP, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/hanshin_1995_2.jpg", "caption": "Smoke from the fires after the Great Hanshin-Awaji earthquake, seen from Port Island in Kobe.", "credit": "Photo: Kobe City (Record of 1.17), CC BY 2.1 JP, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/hanshin_1995_3.jpg", "caption": "A building damaged by the 1995 earthquake in Morinan-machi, Higashinada Ward, Kobe.", "credit": "Photo: Kobe City (Record of 1.17), CC BY 2.1 JP, via Wikimedia Commons"},
		],
	},
	{
		"id": "tohoku_2011",
		"year": 2011,
		"name": "Great East Japan Earthquake",
		"subtitle": "11 March 2011, 14:46 - Magnitude 9.0",
		"tagline": "A huge tsunami struck the Pacific coast.",
		"accent": Color("3a8fd9"),
		"stats": [["Magnitude", "9.0"], ["Strongest shaking", "Shindo 7"], ["Dead and missing", "22,336"]],
		"facts": [
			["Strongest shaking", "Shindo 7 in Kurihara, Miyagi"],
			["Dead", "19,787"],
			["Missing", "2,549"],
			["Houses destroyed", "122,204"],
			["Tsunami", "9.3 m or more observed at Soma, Fukushima"],
			["Numbers as of", "1 March 2026"],
		],
		"story": "It was one of the largest earthquakes ever recorded. Tsunami waves reached the Pacific coast of eastern Japan and swept away whole towns. More than 90% of the people who died drowned.",
		"lessons": "On the coast, if you feel strong shaking or shaking that lasts a long time, evacuate to high ground right away, on foot, on your own, without waiting. (In this game's earthquake there was no tsunami risk, but always check the alert.)",
		"archive_name": "FDMA record of the disaster",
		"archive_url": "https://www.fdma.go.jp/disaster/higashinihon/post.html",
		"sources": "Fire and Disaster Management Agency report 166 (2026); Cabinet Office White Paper (2011)",
		"photos": [
			{"path": "res://assets/images/earthquakes/tohoku_2011_1.jpg", "caption": "Vehicles and debris fill a canal in downtown Ofunato, Iwate, after the 2011 earthquake and tsunami.", "credit": "Photo: U.S. Navy, Matthew M. Bradley, public domain, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/tohoku_2011_2.jpg", "caption": "A large ferry left inland among destroyed houses in Miyako, Iwate, after the 2011 tsunami.", "credit": "Photo: U.S. Marine Corps, Garry Welch, public domain, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/tohoku_2011_3.jpg", "caption": "An aerial view of Ishinomaki, Miyagi, one week after the 2011 earthquake and tsunami.", "credit": "Photo: U.S. Marine Corps, Ethan Johnson, public domain, via Wikimedia Commons"},
		],
	},
	{
		"id": "kumamoto_2016",
		"year": 2016,
		"name": "Kumamoto Earthquakes",
		"subtitle": "14 and 16 April 2016 - Magnitude 6.5 and 7.3",
		"tagline": "Shindo 7 struck twice in 28 hours.",
		"accent": Color("5aa469"),
		"stats": [["Magnitude", "7.3"], ["Strongest shaking", "Shindo 7, twice"], ["Dead", "273"]],
		"facts": [
			["First earthquake", "14 April, 21:26, magnitude 6.5"],
			["Second earthquake", "16 April, 01:25, magnitude 7.3"],
			["Strongest shaking", "Shindo 7 twice in Mashiki (and in Nishihara on 16 April), the first time shindo 7 was recorded twice in a row"],
			["Dead", "273, of whom about 218 died later from the hard life after the earthquakes"],
			["Houses destroyed", "8,667"],
		],
		"story": "A shindo 7 earthquake hit Mashiki at night on 14 April, and 28 hours later an even stronger one hit the same area. Many houses that had survived the first earthquake collapsed in the second. After the earthquakes, many people slept in their cars, and some developed dangerous blood clots (economy-class syndrome). Most of the deaths came after the shaking.",
		"lessons": "A strong earthquake can be followed by an even stronger one. Houses built before the 1981 building standards collapsed much more often. Take care of your health while you live in a shelter or a car: move your body and drink water.",
		"archive_name": "FDMA rescue photos",
		"archive_url": "https://www.fdma.go.jp/disaster/photo/post2.html",
		"sources": "Fire and Disaster Management Agency report 121 (2019); Cabinet Office report (2016) and White Paper (2017)",
		"photos": [
			{"path": "res://assets/images/earthquakes/kumamoto_2016_1.jpg", "caption": "The northwest turret of Kumamoto Castle, damaged by the two big earthquakes of April 2016.", "credit": "Photo: Hyolee2, CC BY-SA 3.0, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/kumamoto_2016_2.jpg", "caption": "A collapsed stone wall at Kumamoto Castle after the 2016 Kumamoto earthquakes.", "credit": "Photo: Hyolee2, CC BY-SA 3.0, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/kumamoto_2016_3.jpg", "caption": "A house destroyed by the 2016 Kumamoto earthquake.", "credit": "Photo: Hajime NAKANO, CC BY 2.0, via Wikimedia Commons"},
		],
	},
	{
		"id": "noto_2024",
		"year": 2024,
		"name": "Noto Peninsula Earthquake",
		"subtitle": "1 January 2024, 16:10 - Magnitude 7.6",
		"tagline": "Houses collapsed, and fire burned Wajima's morning market.",
		"accent": Color("9b6bd3"),
		"stats": [["Magnitude", "7.6"], ["Strongest shaking", "Shindo 7"], ["Dead", "720"]],
		"facts": [
			["Strongest shaking", "Shindo 7 in Wajima and Shika"],
			["Dead", "720, of whom 492 died later from the hard life after the earthquake"],
			["Missing", "2"],
			["Houses destroyed", "6,536"],
			["Tsunami", "Flooding of 4 m or more in Suzu and Noto"],
			["Ground uplift", "Up to about 4 m in western Wajima"],
			["Numbers as of", "31 March 2026"],
		],
		"story": "The earthquake struck on New Year's Day. Many old houses collapsed, and most of the people who died in the shaking were crushed or trapped under them. A fire burned about 240 buildings around Wajima's morning market. Only about half of the houses in the area were earthquake-resistant, compared with 87% across Japan. More people died later, from illness and hard shelter life, than in the shaking itself.",
		"lessons": "Earthquake-resistant houses and fixed furniture save lives. Keep supplies at home. Seismic circuit breakers, which cut the power when strong shaking is detected, help prevent electrical fires. Better shelter life helps prevent deaths after the disaster.",
		"archive_name": "FDMA Fire White Paper 2024",
		"archive_url": "https://www.fdma.go.jp/publication/hakusho/r6/report1/67963.html",
		"sources": "Fire and Disaster Management Agency report 123 (2026); Japan Meteorological Agency; Cabinet Office working group (2024)",
		"photos": [
			{"path": "res://assets/images/earthquakes/noto_2024_1.jpg", "caption": "A building in Wajima that toppled over in the 2024 Noto Peninsula earthquake.", "credit": "Photo: Araisyohei, CC BY-SA 4.0, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/noto_2024_2.jpg", "caption": "The Asaichi (morning market) street in Wajima, destroyed by the fire after the 2024 earthquake.", "credit": "Photo: Hurohukidaikon, CC BY 4.0, via Wikimedia Commons"},
			{"path": "res://assets/images/earthquakes/noto_2024_3.jpg", "caption": "Nagahashi Fishing Port in Suzu, where the seabed was lifted up and exposed by the 2024 earthquake.", "credit": "Photo: Yasu, CC BY-SA 3.0, via Wikimedia Commons"},
		],
	},
]


## The entry for an ID, or an empty Dictionary when there is none.
static func get_quake(quake_id: String) -> Dictionary:
	for quake: Dictionary in QUAKES:
		if quake["id"] == quake_id:
			return quake
	return {}
