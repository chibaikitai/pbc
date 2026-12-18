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
| 6 | `fire_announcement_6` | Stay calm and follow instructions. |

Notes:
- Keep each subtitle on screen long enough to read: about 3 seconds per line.
- The announcement deliberately gives no hint about the elevator or the stairs, so that choice
  stays a test (team decision). The review (Screen 20) explains why to use the stairs.
- Audio must start from a user action (WebGL rule in CLAUDE.md), for example the
  "Continue" key on the previous screen.

## Sources

Accessed 2026-12-18.

- TMG, 「地震発生時の行動から生活再建までのポイント」: when a large fire threatens the area and
  you feel in danger, evacuate.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
