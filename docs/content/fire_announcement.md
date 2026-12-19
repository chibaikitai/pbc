# Nearby-Fire Announcement (Screen 12, #13) — keys `fire_announcement_*`

The building's emergency announcement. Each line is one subtitle, shown in order, while its
audio clip plays. The subtitles are English (`GameText`), the audio is Japanese.

| # | Key | Subtitle | Audio (`assets/audio/fire/`) | Japanese (spoken) |
|---|---|---|---|---|
| 1 | `fire_announcement_1` | *(alarm sound)* | `alarm.wav` | *(fire bell, about 3 s)* |
| 2 | `fire_announcement_2` | Attention, please. This is an emergency announcement. | `line_2.wav` | ご注意ください。こちらは、緊急放送です。 |
| 3 | `fire_announcement_3` | A fire has broken out in a building near this apartment. | `line_3.wav` | このマンションの近くの建物で、火災が発生しました。 |
| 4 | `fire_announcement_4` | The fire may spread. | `line_4.wav` | 火が燃え広がるおそれがあります。 |
| 5 | `fire_announcement_5` | All residents, please prepare to evacuate now. | `line_5.wav` | 居住者の皆様は、ただちに避難の準備をしてください。 |
| 6 | `fire_announcement_6` | Stay calm and follow instructions. | `line_6.wav` | 落ち着いて、指示に従ってください。 |

Notes:
- Each subtitle stays on screen for its clip's length plus 0.4 s (`LINE_GAP`), and never less
  than 3 s (`LINE_SECONDS`), so it is long enough to read. The whole announcement takes about
  24 s. A missing clip leaves its line silent for 3 s.
- The announcement deliberately gives no hint about the elevator or the stairs, so that choice
  stays a test (team decision). The review (Screen 20) explains why to use the stairs.
- Audio must start from a user action (WebGL rule in CLAUDE.md). `ScreenFlow` starts the
  screen right after the player closes the phone alert with a key (or with F10).

## Audio

- `alarm.wav`: an original electric fire bell ("jiririri"), made by synthesis. No recording.
- `line_2.wav` to `line_6.wav`: Windows' built-in Japanese text-to-speech voice
  "Microsoft Haruka Desktop" (ja-JP), rate -1 (a little slower than normal), trimmed,
  long pauses shortened to 0.45 s, normalised to -3 dBFS.
- Format: 16-bit PCM mono, 22050 Hz, about 1 MB in all.

To change a line, edit the Japanese text in `LINES` in `docs/tools/gen_fire_announcement.py`
and in the table above, then run from the repository root (Windows, or WSL on Windows, with
the Haruka voice installed: Settings > Time & language > Speech):

```bash
python3 -I docs/tools/gen_fire_announcement.py               # alarm + voice
python3 -I docs/tools/gen_fire_announcement.py --alarm-only  # alarm only, any OS
python3 -I docs/tools/gen_fire_announcement.py --preview /tmp/fire_preview.wav  # whole announcement
```

Then run the headless import and commit the `.wav` files with their `.import` sidecars.
To use a human recording instead, save it over the same file name (16-bit mono WAV, a short
silence at both ends); the subtitle timing follows the clip's length.

## Sources

Accessed 2026-12-18.

- TMG, 「地震発生時の行動から生活再建までのポイント」: when a large fire threatens the area and
  you feel in danger, evacuate.
  https://www.bousai.metro.tokyo.lg.jp/bousai/1000026/1005642.html
