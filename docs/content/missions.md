# Mission Introductions (Screens 03 and 13)

## Screen 03: Mission 1 Introduction (#4) — key `mission1_intro`

**Title:** Mission 1: Prepare

**Body:**

> You are an international student. You live alone in a small apartment in Tokyo.
> Big earthquakes can happen in Japan at any time.
> Search your room for disaster supplies and pack your emergency bag.
> Your bag has only 30 spaces, so choose carefully.
> You have limited time.

**Continue prompt:** [E] Start

Notes:
- This replaces the current placeholder in `assets/data/screen_texts.gd` (same key).
- The game now starts on the street outside the apartment building, so the in-game text also
  says you are on your way home (Room 601, 6F) and should go home first. The HUD then shows
  "Go to your home: Room 601, 6F" (top left) until the player walks into the flat, and the
  phone's Map marks the building as YOUR HOME.
- "You have limited time" stays vague on purpose, because the timer length is not final (#4).

## Screen 13: Mission 2 Introduction (#14) — key `mission2_intro`

**Title:** Mission 2: Prepare to Evacuate

**Body:**

> A fire has started near your building.
> It is not safe to stay here.
> Get ready to leave your apartment, and find a safe way out of the building.
> Take your emergency bag with you.

**Continue prompt:** [E] Start

Notes:
- The body does not say what to do with the gas, the breaker or the elevator. Those are the
  player's choices, and the review (Screen 20) explains them.

## Sources

Accessed 2026-12-18.

- TMG, 「地震発生時の行動から生活再建までのポイント」: if a large fire threatens the area
  and you feel in danger, evacuate to a temporary gathering place or evacuation site.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
- Team items list (`docs/ITEMS.md`): 5 × 8 bag = 40 spaces.
