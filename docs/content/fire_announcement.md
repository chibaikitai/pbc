# Nearby-Fire Announcement (Screen 12, #13) — keys `fire_announcement_*`

The building's emergency announcement. Each line is one subtitle, shown in order.
The audio, if recorded, should say the same words.

| # | Key | Subtitle |
|---|---|---|
| 1 | `fire_announcement_1` | *(alarm sound)* |
| 2 | `fire_announcement_2` | Attention, please. This is an emergency announcement. |
| 3 | `fire_announcement_3` | A fire has broken out in a building near this apartment. |
| 4 | `fire_announcement_4` | The fire may spread. |
| 5 | `fire_announcement_5` | All residents, please prepare to evacuate now. |
| 6 | `fire_announcement_6` | Elevators may stop. Use the stairs. |
| 7 | `fire_announcement_7` | Stay calm and follow instructions. |

Notes:
- Keep each subtitle on screen long enough to read: about 3 seconds per line, longer for line 6.
- Line 6 gives a hint about the stairs. If the team wants the elevator choice to be a test
  with no hint, remove line 6, and the review (Screen 20) will still explain it.
- Audio must start from a user action (WebGL rule in CLAUDE.md), for example the
  "Continue" key on the previous screen.

## Sources

Accessed 2026-12-18.

- JMA, "Tables explaining the JMA Seismic Intensity Scale": at about intensity 5 Lower or more,
  elevators with earthquake control devices stop automatically, and service may stay stopped
  until safety is confirmed.
  https://www.jma.go.jp/jma/en/Activities/inttable.html
- TMG, 「地震発生時の行動から生活再建までのポイント」: when a large fire threatens the area and
  you feel in danger, evacuate.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
