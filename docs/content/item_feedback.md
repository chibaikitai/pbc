# Item Feedback (Screen 07, #8; also Screen 20) — keys `item_feedback.<item_id>`

One short explanation for each of the 29 items, shown **after** packing.

- For a useful item the player left out, show the line with **"You left out:"** before it.
- For a trap item the player packed, show it with **"You packed:"** before it.
- **Never show these lines, or the item groups below, in Screens 04 and 06**, because they
  reveal the hidden priority. The groups are here only for the team.

IDs match `scripts/data/item_catalog.gd` and `docs/ITEMS.md`.

## Useful items (feedback when left out)

| ID | Feedback |
|---|---|
| `water_500ml` | Water: after a strong earthquake, the water supply may stop. Small bottles are light enough to carry. |
| `no_cook_food` | No-cook food: gas and electricity may stop, and shops may have no supplies for days. Energy bars and pull-tab cans need no cooking or tools. |
| `flashlight` | Flashlight: blackouts are common after strong shaking. You need light to move safely at night. |
| `power_bank` | Power bank: your phone is how you get news and contact family. It may be days before you can charge it. |
| `portable_toilet` | Portable toilet: in an apartment building, flushing a toilet may push dirty water into homes below if the pipes are damaged. |
| `valuables` | Cash and ID: card payments may not work during a blackout. Keep coins too, and bring your ID or a copy of it. |
| `first_aid` | First aid kit: broken glass and fallen objects cause many small injuries. |
| `regular_medication` | Medication: it may be hard to see a doctor or get medicine for days. |
| `clothing` | Spare clothes: clean underwear and socks help you stay healthy while you are away from home. |
| `rain_cold_gear` | Rain and cold gear: you may have to wait outside or in a cold shelter. A foil blanket and hand warmers keep you warm. |
| `portable_radio` | Radio: it gives you official news even when the internet and power are down. |
| `work_gloves` | Work gloves: they protect your hands from broken glass and sharp debris. |
| `toiletries` | Toiletries: you may not be able to take a bath. Wet wipes help you stay clean. |
| `toilet_paper` | Toilet paper: shelters and stores may run out. |
| `towel` | Towel: in smoke, cover your mouth and nose with it. It also keeps you dry and warm. |
| `whistle` | Whistle: if you are trapped, a whistle lets people know where you are. |
| `pen_notebook` | Pen and notebook: write down important information and leave messages when phones do not work. |

## Trap items (feedback when packed)

| ID | Feedback |
|---|---|
| `cashless_card_case` | Cashless cards: credit cards and e-money may not work during a blackout. Bring cash instead. |
| `canned_food_needs_opener` | Canned food without a pull tab: you cannot open it without a can opener. Choose pull-tab cans. |
| `microwave_rice` | Microwavable rice: you cannot heat it when the power and gas are off. |
| `charging_cables` | Charging cables: without a power bank or electricity, cables cannot charge your phone. |
| `cup_noodles` | Cup noodles: you need hot water, and you may not be able to boil any. |
| `water_2l` | A case of 2-liter bottles: it is too heavy to carry while you evacuate. Small bottles are better. |
| `scented_candles` | Candles: aftershocks can knock them over and start a fire. Use a flashlight instead. |
| `guitar` | Guitar: it is far too big. It leaves no room for the things you need. |
| `game_console` | Game console: it does not work in a blackout, and it is heavy. |
| `manga_stack` | Manga: a stack of books is heavy and slows you down. |
| `glass_mug` | Glass mug: it can break while you move and cut you. |
| `photo_album` | Photo album: thick paper is very heavy. Keep digital copies of important photos. |

## Summary lines

| Key | Text |
|---|---|
| `item_feedback.all_useful` | You packed many useful items. Well done! |
| `item_feedback.no_traps` | You did not pack any items that would slow you down. |
| `item_feedback.space_tip` | Your bag has limited space. Light, small, useful items help you the most. |

## Sources

Accessed 2026-12-18.

- JMA, "Tables explaining the JMA Seismic Intensity Scale": at about intensity 5 Lower or more,
  water supply may be suspended and blackouts may occur, and gas meters with safety devices stop
  the gas supply (water, flashlight, no-cook food, microwavable rice, cup noodles, power bank,
  charging cables, game console).
  https://www.jma.go.jp/jma/en/Activities/inttable.html
- TMG, 「災害が起きる前に（自宅編）」: for several days after a disaster, necessary supplies may not
  be delivered (no-cook food, medication); keep slippers or sneakers and a flashlight ready for
  blackouts at night (flashlight).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000027/1000286.html
- TMG, 「マンション防災」: in an apartment building, do not flush the toilet if the drain pipes may
  be damaged, because dirty water can overflow on lower floors; use a portable toilet (portable toilet).
  https://www.bousai.metro.tokyo.lg.jp/kyojyo/1023239/index.html
- TMG, 「地震発生時の行動から生活再建までのポイント」: watch out for fallen furniture and broken glass
  (first aid, work gloves); get correct information from the radio, TV, fire station and
  government (radio).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
- TMG, 「地震が発生したら」: phone lines become hard to use in a disaster; use the disaster message
  dial, message boards and social media (power bank, pen and notebook).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005954.html
- TMG, 「出火防止対策」: about 60% of earthquake fires are said to be caused by electricity
  (context for fire risk; candles are covered by the team list below).
  https://www.bousai.metro.tokyo.lg.jp/1028034/index.html
- Team items list (`docs/ITEMS.md`): the reasons for every trap item, and the correct items,
  chosen from the Asobi Bosai Project emergency bag checklist.
- FDMA, 非常用持出品チェックシート (Emergency carry-out items check sheet): cash, 10-yen coins,
  health insurance card and driver's licence, with copies or notes of their numbers (valuables);
  underwear and socks (clothing); cold-weather jacket, rain gear, blanket and disposable hand
  warmers (rain and cold gear); wet tissues (toiletries); first aid kit and regular medicine;
  flashlight, portable radio, thick gloves and a portable toilet; food you can eat as it is,
  for at least 3 days.
  https://www.fdma.go.jp/relocation/bousai_manual/too/pdf/mocidashi.pdf
- FDMA, 常時携行品チェックシート (Items to always carry): a whistle lets people know where you are
  when you are trapped (whistle).
  https://www.fdma.go.jp/relocation/bousai_manual/too/pdf/carry.pdf
- FDMA, 備蓄品チェックシート (Stockpile check sheet): wet tissues for when you cannot bathe (toiletries).
  https://www.fdma.go.jp/relocation/bousai_manual/too/pdf/store.pdf
- FDMA, Earthquake Disaster Manual, "When a fire breaks out": cover your mouth and nose with a
  handkerchief or towel in smoke (towel).
  https://www.fdma.go.jp/relocation/bousai_manual/e/lat/later32.html
- **[SOURCE NEEDED]** Toilet paper: not on the official checklists that could be reached.
