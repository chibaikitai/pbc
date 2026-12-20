# Game Text (English)

Player-facing English text for the screens, written for issue #34. **No code here.**
When a screen is built, copy its text into the central text resource
(`assets/data/screen_texts.gd`, or the scoring text file for Screens 07 and 20) under the
suggested key, so text stays out of gameplay logic (CLAUDE.md §5).

| File | Screen (issue) | Suggested key(s) |
|---|---|---|
| [missions.md](missions.md) | 03 Mission 1 intro (#4), 13 Mission 2 intro (#14) | `mission1_intro`, `mission2_intro` |
| [profile.md](profile.md) | 05 Profile overlay (#6) | `profile_*` |
| [safety_check.md](safety_check.md) | 10 Safety check (#11) | `safety_check` |
| [smartphone_alert.md](smartphone_alert.md) | 11 Smartphone alert (#12) | `phone_alert` |
| [fire_announcement.md](fire_announcement.md) | 12 Nearby fire noticed (#13) | `screen.fire_notice` |
| [home_fire.md](home_fire.md) | Apartment fire and time slip (after leaving the building) | `screen.home_fire.*`, `mission_prevent_*` |
| [item_feedback.md](item_feedback.md) | 07 Preparation result (#8) | `item_feedback.<item_id>` |
| [education_review.md](education_review.md) | 20 Final result and review (#21) | `review_*` |

## Writing rules

- **Plain, short English** for international students: one idea per sentence, common words,
  present tense, "you" for the player. Avoid idioms. Explain Japanese terms the first time
  (for example, *shindo*).
- **Say only what the scenario knows.** Use "seems", "may" and "appears" when the player
  cannot be sure (for example, after the shaking stops).
- **Never reveal item priority** in Screens 04 and 06. The reasons in `item_feedback.md`
  appear only after packing (Screen 07) and in the review (Screen 20).
- **Fact-check against official guidance** and list the sources at the bottom of each file.
  Lines marked **[SOURCE NEEDED]** could not be checked against an official page yet.
- Scenario place names (parks, schools) are **fictional**.

## Sources used across these files

Accessed 2026-12-18.

- **[JMA]** Japan Meteorological Agency, "Tables explaining the JMA Seismic Intensity Scale".
  https://www.jma.go.jp/jma/en/Activities/inttable.html
- **[TMG-Action]** Tokyo Metropolitan Government (TMG), 「地震発生時の行動から生活再建までのポイント」
  (Points from the moment an earthquake strikes to rebuilding your life).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
- **[TMG-Quake]** TMG, 「地震が発生したら」 (When an earthquake happens).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005954.html
- **[TMG-Outside]** TMG, 「外出時の行動シミュレーション」 (Action simulation when you are out).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1000280.html
- **[TMG-Sites]** TMG, 「避難所及び避難場所」 (Evacuation shelters and evacuation sites).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1000316.html
- **[TMG-Fire]** TMG, 「出火防止対策」 (Fire prevention measures).
  https://www.bousai.metro.tokyo.lg.jp/1028034/index.html
- **[TMG-Home]** TMG, 「災害が起きる前に（自宅編）」 (Before a disaster: at home).
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000027/1000286.html
- **[TMG-Condo]** TMG, 「マンション防災」 (Disaster preparedness for apartment buildings).
  https://www.bousai.metro.tokyo.lg.jp/kyojyo/1023239/index.html
- **[FDMA]** Fire and Disaster Management Agency, Earthquake Disaster Manual (English and Japanese)
  and its check sheets. https://www.fdma.go.jp/relocation/bousai_manual/e/index.html
- **[Team items]** The team's 29-item list (`docs/ITEMS.md`), whose correct items come from
  the Asobi Bosai Project emergency bag checklist.

## 日本語版 / Japanese version

[ja/](ja/README.md) has a Japanese draft of every file here (a machine draft, waiting for a native
speaker to make it natural). The English files are the source: change them first.
