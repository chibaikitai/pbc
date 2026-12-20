# Education Review (Screen 20, #21) — keys `review_*`

Shown on the final result screen. Each section is shown when it applies to the player's run
(the scoring module, #31, decides which). Keep the order below.

## Headings

| Key | Text |
|---|---|
| `review_title_clear` | GAME CLEAR! |
| `review_title_game_over` | GAME OVER |
| `review_preparation` | Preparation Score |
| `review_response` | Response Score |
| `review_overall` | Overall Evaluation |
| `review_learn` | What to remember |
| `review_play_again` | Play Again |
| `review_return_title` | Return to Title |

## What *shindo* 5 Upper means — key `review_shindo`

> Japan measures shaking with a scale from 0 to 7, called *shindo*.
> In this game, the shaking was 5 Upper.
> At 5 Upper, many people find it hard to move without holding onto something.
> Dishes and books fall, TVs can fall, and furniture that is not fixed may fall over.
> Windows may break, and weak concrete-block walls may fall down.

## Taking cover — keys `review_cover_done` / `review_cover_missed`

**Took cover:**
> You took cover. When the shaking starts, your safety comes first.
> Get under a strong table, or move to a place where nothing can fall on you,
> fall over onto you, or slide into you. Stay there until the shaking stops.

**Did not take cover:**
> You did not take cover. When the shaking starts, protect yourself first.
> Get under a strong table, or move to a place where nothing can fall on you,
> fall over onto you, or slide into you. Stay there until the shaking stops.

## Do not rush outside — key `review_no_rush`

> Do not run outside during or right after the shaking.
> Roof tiles, window glass and signs can fall from buildings.

## Gas and breaker — keys `review_gas_breaker_done` / `review_gas_breaker_missed`

**Did both:**
> You turned off the breaker and closed the gas before you left. Well done.
> Many earthquake fires are caused by electricity, including fires that start
> when the power comes back on. Turning off the breaker helps prevent them.

**Missed one or both:**
> Before you evacuate, turn off the breaker and close the gas valve.
> Many earthquake fires are caused by electricity, including fires that start
> when the power comes back on.

**Gas meter fact (optional, add to either):**
> In strong shaking, gas meters with safety devices usually stop the gas by themselves.
> It is still important to close the gas valve before you leave.

## When to skip the gas and breaker — key `review_urgent`

> Your life comes first.
> If a fire is coming close, or you feel you are in danger, do not stop for the gas or breaker.
> Leave right away and go to a safe place.

## Why not the elevator — keys `review_stairs_done` / `review_elevator_trap`

**Used the stairs:**
> You used the stairs. Well done.
> In strong shaking, elevators stop automatically, and they may stay stopped until
> they are checked. People can be trapped inside.

**Took the elevator (Game Over review):**
> You were trapped in the elevator.
> In strong shaking, elevators stop automatically, and they may stay stopped until
> they are checked. Use the stairs when you evacuate.
> If you are ever in an elevator when shaking starts, press all the floor buttons and
> get off at the first floor where it stops. If you are trapped, use the intercom to call for help.

## Shoes and broken glass — keys `review_shoes_on` / `review_glass_cut`

After the quake the mirror falls and glass lies on the floor. Putting the shoes back on gives +5
points (`review_shoes_on`). Stepping on the glass without shoes costs 5 points once, however many
times it happens (`review_glass_cut`). With shoes on there is no penalty and no line.

> You put your shoes back on before you left. Good thinking.
> After an earthquake the floor is covered with broken glass, so wear shoes with thick soles
> before you walk around.

> You stepped on broken glass without shoes. Broken glass cuts feet badly, and a cut makes it
> hard to evacuate. Put your shoes on before you walk around.

## Warm clothes — key `review_coat_on`

Shown only when the player took the coat from the clothes rack and put it on. It gives
no points, so a player who skipped it is not told off.

> You put on a coat before you left. Good thinking.
> After an earthquake you may wait outside or in a cold shelter for a long time, and
> long sleeves also protect your arms from broken glass.

## Moving through smoke — key `review_smoke`

> Smoke from fires often kills.
> If there is smoke, cover your mouth and nose with a handkerchief or towel.
> Keep low as you move, because smoke rises.

## Where to go — key `review_where_to_go`

> If a big fire threatens your area and you feel in danger, go to a temporary gathering place
> or an evacuation site.
> Check where they are before a disaster, for example on the Tokyo Disaster Prevention Map.

## Sources

Accessed 2026-12-18.

- JMA, "Tables explaining the JMA Seismic Intensity Scale": the 0–7 scale and the 5 Upper
  description (people, indoor and outdoor); gas meters with safety devices trip at about
  intensity 5 Lower or more; elevators with earthquake control devices stop automatically at
  about 5 Lower or more, and service may stay stopped until safety is confirmed.
  https://www.jma.go.jp/jma/en/Activities/inttable.html
- TMG, 「地震発生時の行動から生活再建までのポイント」: put your safety first; shelter under a
  strong table or in a space where things will not fall, topple or move; do not run outside
  (falling tiles, glass and signs); when evacuation is needed, turn off the breaker and close
  the gas main valve before you go; if a large fire threatens the area and you feel in danger,
  evacuate to a temporary gathering place or evacuation site.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
- TMG, 「出火防止対策」: about 60% of earthquake fires are said to be caused by electricity,
  including fires that start when power is restored after a blackout.
  https://www.bousai.metro.tokyo.lg.jp/1028034/index.html
- TMG, 「外出時の行動シミュレーション」: in an elevator, press all the floor buttons and get off at
  the first floor where it stops; if trapped, report it with the intercom.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1000280.html
- FDMA, Earthquake Disaster Manual, "When a fire breaks out": "The smoke from fires often kills";
  cover your mouth and nose with a handkerchief or towel, and keep low as you move (smoke rises).
  https://www.fdma.go.jp/relocation/bousai_manual/e/lat/later32.html
- FDMA, Earthquake Disaster Manual, "When leaving your house": turn off the power breaker and
  close the main gas valve before leaving the house.
  https://www.fdma.go.jp/relocation/bousai_manual/e/lat/later31.html
- FDMA, Earthquake Disaster Manual, "Elevators": press the buttons for all floors and get off at
  the first floor where it stops; many people may be trapped and rescue may not be immediate;
  use the emergency call button.
  https://www.fdma.go.jp/relocation/bousai_manual/e/occ/occurrence180.html
- TMG, 「避難所及び避難場所」: the Tokyo Disaster Prevention Map for finding evacuation sites.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1000316.html
