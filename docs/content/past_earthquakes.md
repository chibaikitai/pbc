# Past Earthquakes (Screen 20 Details, #21) — `PastEarthquakes` in `assets/data/past_earthquakes.gd`

The **Past Earthquakes** tab of the Learn More panel. One page per earthquake: photos with
credits, key facts, what happened, lessons, and a button that opens an official archive in the
browser (videos and more photos are there, not in the game, to keep the web build small).
The top of each page shows three big numbers (`stats`): magnitude, strongest shaking, and deaths
(for 2011: dead and missing, 19,787 + 2,549 = 22,336).
Keep this file and `past_earthquakes.gd` in step. Every number below is from an official source
listed under the earthquake. Text uses only plain ASCII letters (no macrons) because of the web
font rule in `docs/GODOT_RULES.md`.

Photo credits are in `assets/images/earthquakes/CREDITS.md`.

## 1923 Great Kanto Earthquake — `kanto_1923`

- **Subtitle:** 1 September 1923, 11:58 - Magnitude 7.9
- **Card line:** Fires spread across Tokyo and Yokohama.
- **Facts:** Strongest shaking: 6, the top of the scale at that time (about shindo 7 by
  today's scale on the Sagami Bay coast and in southern Boso). Dead and missing: 105,385.
  Died in fires: 91,781. Houses burned: 212,353. Houses destroyed by the shaking: 109,713.
- **What happened:** The earthquake struck just before noon, when many people were cooking
  lunch. Fires started in many places at once and spread through crowded wooden neighborhoods.
  About 92,000 of the 105,000 people who died were killed by fire, not by the shaking.
- **Lessons:** Stop fires from starting and from spreading. Earthquake-resistant buildings
  and open spaces such as parks and wide roads slow fires and give people a safe place to go.
  Neighbors helping each other saves lives.
- **Archive:** JMA photo album (Japanese)
  https://www.data.jma.go.jp/eqev/data/1923_09_01_kantoujishin/album.html
- **Sources:** JMA, 関東大震災から100年 (2023): date, time, magnitude, shindo, 「昼食の時間と重なった事から、多くの火災」
  https://www.data.jma.go.jp/eqev/data/1923_09_01_kantoujishin/gaiyo.html ;
  Cabinet Office, 災害教訓の継承に関する専門調査会報告書 1923 関東大震災 第1編 (2006), table 1-1:
  deaths by cause and house damage; lessons (fire, open spaces, mutual help).
  https://www.bousai.go.jp/kyoiku/kyokun/kyoukunnokeishou/rep/1923_kanto_daishinsai/

## 1995 Great Hanshin-Awaji Earthquake — `hanshin_1995`

- **Subtitle:** 17 January 1995, 05:46 - Magnitude 7.3
- **Card line:** Old houses collapsed on people while they slept.
- **Facts:** Strongest shaking: shindo 7 in parts of Kobe, Ashiya, Nishinomiya, Takarazuka and
  northern Awaji Island. Dead: 6,434 (including about 900 who died later from the hard life
  after the disaster). Missing: 3. Houses destroyed: 104,906. Buildings burned down: 7,036.
- **What happened:** The earthquake hit before dawn, while most people were asleep. Most of
  the people who died were crushed by collapsed houses or fallen furniture, and more than 90%
  of them died by 6:00, within about 15 minutes of the shaking. Fires then burned more than
  7,000 buildings.
- **Lessons:** The houses that collapsed were mostly old ones built before today's
  earthquake-resistance standards. Make your home earthquake-resistant, and fix furniture to
  the wall, especially where you sleep.
- **Archive:** JMA photo album (Japanese)
  https://www.data.jma.go.jp/eqev/data/1995_01_17_hyogonanbu/album.html
- **Sources:** FDMA, 阪神・淡路大震災について（確定報）(2006-05-19): time, magnitude, shindo 7 areas,
  deaths, missing, houses destroyed, buildings burned. https://www.fdma.go.jp/disaster/info/ ;
  Cabinet Office, 阪神・淡路大震災教訓情報資料集 1-1-2 and 1-1-3: 「家屋の倒壊や家具などの転倒による圧迫死」,
  more than 90% died by 6:00, about 900 disaster-related deaths; older buildings collapsed.
  https://www.bousai.go.jp/kyoiku/kyokun/hanshin_awaji/

## 2011 Great East Japan Earthquake — `tohoku_2011`

- **Subtitle:** 11 March 2011, 14:46 - Magnitude 9.0
- **Card line:** A huge tsunami struck the Pacific coast.
- **Facts:** Strongest shaking: shindo 7 in Kurihara, Miyagi. Dead: 19,787. Missing: 2,549.
  Houses destroyed: 122,204. Tsunami: 9.3 m or more observed at Soma, Fukushima.
  (Numbers as of 1 March 2026.)
- **What happened:** It was one of the largest earthquakes ever recorded. Tsunami waves
  reached the Pacific coast of eastern Japan and swept away whole towns. More than 90% of the
  people who died drowned.
- **Lessons:** On the coast, if you feel strong shaking or shaking that lasts a long time,
  evacuate to high ground right away, on foot, on your own, without waiting. (In this game's
  earthquake there was no tsunami risk, but always check the alert.)
- **Archive:** FDMA record of the Great East Japan Earthquake (Japanese)
  https://www.fdma.go.jp/disaster/higashinihon/post.html
- **Sources:** FDMA, 平成23年東北地方太平洋沖地震（東日本大震災）について（第166報）(2026-03-09, as of
  2026-03-01): time, Mw, shindo, deaths, missing, houses, tsunami height.
  https://www.fdma.go.jp/disaster/higashinihon/ ; Cabinet Office, 平成23年版防災白書:
  「死因の90%以上が溺死」 https://www.bousai.go.jp/kaigirep/hakusho/h23/ ; Cabinet Office expert
  committee outline (2011-09-28): evacuate on foot, at once, on your own.
  https://www.bousai.go.jp/kaigirep/chousakai/tohokukyokun/

## 2016 Kumamoto Earthquakes — `kumamoto_2016`

- **Subtitle:** 14 and 16 April 2016 - Magnitude 6.5 and 7.3
- **Card line:** Shindo 7 struck twice in 28 hours.
- **Facts:** First earthquake: 14 April, 21:26, magnitude 6.5. Second earthquake: 16 April,
  01:25, magnitude 7.3. Strongest shaking: shindo 7 twice in Mashiki (and in Nishihara on 16
  April), the first time shindo 7 was recorded twice in a row. Dead: 273, of whom about 218
  died later from the hard life after the earthquakes. Houses destroyed: 8,667.
- **What happened:** A shindo 7 earthquake hit Mashiki at night on 14 April, and 28 hours
  later an even stronger one hit the same area. Many houses that had survived the first
  earthquake collapsed in the second. After the earthquakes, many people slept in their cars,
  and some developed dangerous blood clots (economy-class syndrome). Most of the deaths came
  after the shaking.
- **Lessons:** A strong earthquake can be followed by an even stronger one. Houses built
  before the 1981 building standards collapsed much more often. Take care of your health
  while you live in a shelter or a car: move your body and drink water.
- **Archive:** FDMA rescue photos (Japanese) https://www.fdma.go.jp/disaster/photo/post2.html
- **Sources:** FDMA, 熊本県熊本地方を震源とする地震（第121報）(2019-04-12): times, magnitudes,
  deaths (273; 215 + 3 disaster-related, our sum about 218), houses destroyed.
  https://www.fdma.go.jp/disaster/info/ ; Cabinet Office, 熊本地震を踏まえた応急対策・生活支援策検討WG報告
  (2016-12-20) and 平成29年版防災白書: shindo 7 twice, 28 hours apart; older buildings;
  economy-class syndrome. https://www.bousai.go.jp/
- **Note:** FDMA also lists an unrelated 2026 earthquake named 令和8年熊本地震. These numbers
  are for 2016 only.

## 2024 Noto Peninsula Earthquake — `noto_2024`

- **Subtitle:** 1 January 2024, 16:10 - Magnitude 7.6
- **Card line:** Houses collapsed, and fire burned Wajima's morning market.
- **Facts:** Strongest shaking: shindo 7 in Wajima and Shika. Dead: 720, of whom 492 died
  later from the hard life after the earthquake. Missing: 2. Houses destroyed: 6,536.
  Tsunami: flooding of 4 m or more in Suzu and Noto. Ground uplift: up to about 4 m in western
  Wajima. (Numbers as of 31 March 2026.)
- **What happened:** The earthquake struck on New Year's Day. Many old houses collapsed, and
  most of the people who died in the shaking were crushed or trapped under them. A fire burned
  about 240 buildings around Wajima's morning market. Only about half of the houses in the
  area were earthquake-resistant, compared with 87% across Japan. More people died later,
  from illness and hard shelter life, than in the shaking itself.
- **Lessons:** Earthquake-resistant houses and fixed furniture save lives. Keep supplies at
  home. Seismic circuit breakers, which cut the power when strong shaking is detected, help
  prevent electrical fires. Better shelter life helps prevent deaths after the disaster.
- **Archive:** FDMA Fire White Paper 2024, feature on the Noto earthquake (Japanese)
  https://www.fdma.go.jp/publication/hakusho/r6/report1/67963.html
- **Sources:** FDMA, 令和6年能登半島地震による被害及び消防機関等の対応状況等（第123報）(2026-03-31):
  deaths, disaster-related deaths, missing, houses destroyed. https://www.fdma.go.jp/disaster/info/ ;
  JMA: time, magnitude, shindo 7 in Wajima and Shika. https://www.data.jma.go.jp/ ;
  Cabinet Office, 令和6年能登半島地震を踏まえた有効・具体的な防災対策の取りまとめ (WG, Nov 2024):
  crushed/trapped under houses, Wajima morning market fire (about 240 buildings), tsunami 4 m+,
  uplift about 4 m, earthquake-resistance rate about half vs 87% nationally, seismic circuit
  breakers, shelter life. https://www.bousai.go.jp/
