# Smartphone Alert (Screen 11, #12) — keys `phone.alert.*`

Scenario facts that must all be visible: **location Tokyo**, **magnitude 5.8**,
**maximum seismic intensity 5+**, **no tsunami warning**.

## Phone screen (updated by KONATSU's text)

> **EARTHQUAKE INFORMATION**
>
> An earthquake has occurred.
>
> Location: Tokyo
> Magnitude: 5.8
> Maximum Seismic Intensity: 5+
>
> No tsunami warning has been issued.
>
> Check your surroundings.
> Be prepared for aftershocks.

**Dismiss prompt:** [E] Close

## How the alert is laid out (cards and icons)

Same words, split so the key facts can be read at a glance (no long block of text):

1. Header bar: EARTHQUAKE INFORMATION. Under it a warning triangle and "An earthquake has occurred."
2. Intensity card (orange), centred: "Maximum Seismic Intensity", **5+** in large type, and the
   shindo scale bar (0 to 7) with the 5-upper block raised.
3. Two small cards side by side: Location (pin icon) "Tokyo" and Magnitude (seismograph icon) "5.8".
4. Tsunami card (green, tick icon): "No tsunami warning has been issued."
5. Advice card (blue, two bullets): "Check your surroundings." and "Be prepared for aftershocks."

Icons are drawn in code (triangle, pin, trace, tick, dot), because symbol characters do not show
in the web build. Text keys: `phone.alert.*` in `GameText`.

Notes:
- The intensity is written **5+** here, as in the team's text. The rest of the game (Shindo app,
  Learn More, review) uses the official English name **5 Upper** (JMA). They mean the same level
  (5 Upper = 5強). Decide whether to write "5 Upper" in the alert too, so players see one name.
- "No tsunami warning has been issued" states only what the alert contains. It does not promise
  there will be no tsunami.

## What "5 Upper" means (small help text, optional)

> Japan measures shaking with a scale from 0 to 7, called *shindo*.
> At 5 Upper, many people find it hard to move without holding onto something.
> Things fall from shelves, and furniture that is not fixed may fall over.

Note: the official English name of this level is **"5 Upper"** (not "5 Strong").

## Sources

Accessed 2026-12-18.

- JMA, "Tables explaining the JMA Seismic Intensity Scale": the official levels 0, 1, 2, 3, 4,
  5 Lower, 5 Upper, 6 Lower, 6 Upper and 7. At 5 Upper, "Many people find it hard to move;
  walking is difficult without holding onto something stable", "Dishes in cupboards and items on
  bookshelves are more likely to fall. TVs may fall from their stands, and unsecured furniture
  may topple over."
  https://www.jma.go.jp/jma/en/Activities/inttable.html
- TMG, 「地震が発生したら」: check officially announced information and act calmly.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005954.html
