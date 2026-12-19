# Nearby Fire Noticed (Screen 12, #13) — key `screen.fire_notice`

There is **no building announcement** (team decision). "Follow instructions" would contradict
the player's own choices, and a fire near the building would not trigger one.

Flow, after the player closes the phone alert with [E]:

1. The fire starts (`FireGlow` red glow, `FireFlames` flames and smoke) and at the same time the
   view turns by itself to the window (about 1.2 s), so the house is already burning when the
   view gets there. The player cannot move meanwhile.
2. About 1.5 s after the view stops this text appears at the bottom of the screen for 3.5 s:

> It looks like there is a fire nearby...

3. Screen 13 (Mission 2 Introduction) pops up. The view stays turned to the window.

Notes:
- The text gives no hint about the elevator or the stairs, so that choice stays a test
  (team decision). The review (Screen 20) explains why to use the stairs.
- English only: Japanese does not show in the web build (see CLAUDE.md).

## Sources

Accessed 2026-12-18.

- TMG, 「地震発生時の行動から生活再建までのポイント」: when a large fire threatens the area and
  you feel in danger, evacuate.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
