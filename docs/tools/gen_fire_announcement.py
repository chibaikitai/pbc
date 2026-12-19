"""Generate the nearby-fire announcement audio (Screen 12, #13) in assets/audio/fire/.

Standard library only. Run from the repository root:

    python3 -I docs/tools/gen_fire_announcement.py              # alarm + voice
    python3 -I docs/tools/gen_fire_announcement.py --alarm-only # alarm only
    python3 -I docs/tools/gen_fire_announcement.py --preview out.wav

alarm.wav is an original electric fire bell ("jiririri"), made by synthesis: a striker
hitting a metal gong about 20 times a second, modelled with damped resonators (no recorded
material). It is deterministic (fixed random seed).

line_2.wav ... line_6.wav are the Japanese announcement lines, spoken by Windows' built-in
text-to-speech voice "Microsoft Haruka Desktop" (ja-JP, System.Speech). The script calls
powershell.exe, so it runs on Windows or in WSL on Windows. The raw speech is trimmed,
faded and normalised here. The text of each line is in LINES below and in
docs/content/fire_announcement.md; keep both and the English subtitles (GameText
screen.fire_announcement.*) in sync.

--preview writes one WAV of the whole announcement with the same timing as the game
(FireAnnouncementScreen.line_seconds(): clip length + LINE_GAP, at least LINE_SECONDS).

Output: 16-bit PCM mono, 22050 Hz. Peaks: alarm -5 dBFS, voice -3 dBFS.
"""

import math
import os
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import wave

RATE = 22050
TAU = 2.0 * math.pi
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT_DIR = os.path.join(ROOT, "assets", "audio", "fire")
VOICE = "Microsoft Haruka Desktop"
VOICE_RATE = -1  # System.Speech rate, -10..10: a little slower than normal, announcer pace.

# Must match FireAnnouncementScreen.LINE_SECONDS / LINE_GAP.
LINE_SECONDS = 3.0
LINE_GAP = 0.4

# (file, Japanese text). Line 1 is the alarm. English subtitles: GameText screen.fire_announcement.*
LINES = [
    ("line_2.wav", "ご注意ください。こちらは、緊急放送です。"),
    ("line_3.wav", "このマンションの近くの建物で、火災が発生しました。"),
    ("line_4.wav", "火が燃え広がるおそれがあります。"),
    ("line_5.wav", "居住者の皆様は、ただちに避難の準備をしてください。"),
    ("line_6.wav", "落ち着いて、指示に従ってください。"),
]
CLIP_ORDER = ["alarm.wav"] + [name for name, _ in LINES]


def db_to_gain(db: float) -> float:
    return 10.0 ** (db / 20.0)


def normalise(samples: list, peak_db: float) -> list:
    peak = max(abs(s) for s in samples) or 1.0
    gain = db_to_gain(peak_db) / peak
    return [s * gain for s in samples]


def fade(samples: list, fade_in: float, fade_out: float) -> list:
    n_in = max(1, int(fade_in * RATE))
    n_out = max(1, int(fade_out * RATE))
    out = list(samples)
    for i in range(min(n_in, len(out))):
        out[i] *= i / n_in
    for i in range(min(n_out, len(out))):
        out[-1 - i] *= i / n_out
    out[0] = 0.0
    out[-1] = 0.0
    return out


def read_wav(path: str) -> list:
    with wave.open(path, "rb") as w:
        if w.getsampwidth() != 2 or w.getnchannels() != 1 or w.getframerate() != RATE:
            raise SystemExit("%s: expected 16-bit mono %d Hz, got %s" % (path, RATE, w.getparams()))
        data = w.readframes(w.getnframes())
    return [v / 32768.0 for v in struct.unpack("<%dh" % (len(data) // 2), data)]


def write_wav(path: str, samples: list) -> None:
    frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(round(s * 32767))))) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)
    print("%-11s %6.3f s %7d bytes" % (os.path.basename(path), len(samples) / RATE, os.path.getsize(path)))


# --- Alarm --------------------------------------------------------------------------------


def make_alarm() -> list:
    """Electric fire bell: 2.8 s of ringing, then the gong rings out (about 0.45 s).

    A striker hits the gong 21 times a second with a short noise burst. The gong is four
    damped two-pole resonators at inharmonic bell ratios, so the strikes blend into the
    familiar rattling ring. A slow 0.9 s swell in strike strength keeps it from sounding
    static. Normalised to -5 dBFS: dense and loud, but under the voice's -3 dBFS peaks.
    """
    rng = random.Random(1966)
    ring = 2.8
    total = ring + 0.45
    n = int(total * RATE)
    strike_rate = 21.0
    # (frequency Hz, decay time s, gain): bright bell partials of a small fire bell.
    partials = [(1210.0, 0.35, 1.0), (2790.0, 0.22, 0.55), (4130.0, 0.14, 0.35), (6020.0, 0.08, 0.18)]
    # Excitation: a 3 ms noise burst at every strike, slightly uneven like a real striker.
    excite = [0.0] * n
    t = 0.0
    while t < ring:
        start = int(t * RATE)
        strength = (0.8 + 0.2 * math.sin(TAU * t / 0.9)) * (0.9 + 0.2 * rng.random())
        for k in range(int(0.003 * RATE)):
            if start + k < n:
                excite[start + k] += strength * (rng.random() * 2.0 - 1.0) * (1.0 - k / (0.003 * RATE))
        t += (1.0 / strike_rate) * (0.97 + 0.06 * rng.random())
    out = [0.0] * n
    for freq, decay, gain in partials:
        r = math.exp(-1.0 / (decay * RATE))
        c = 2.0 * r * math.cos(TAU * freq / RATE)
        r2 = r * r
        y1 = y2 = 0.0
        for i in range(n):
            y = excite[i] + c * y1 - r2 * y2
            y2 = y1
            y1 = y
            out[i] += gain * y
    # The striker's own buzz: a quiet 21 Hz rattle that stops with the ringing.
    for i in range(int(ring * RATE)):
        tt = i / RATE
        out[i] *= 0.85 + 0.15 * math.sin(TAU * strike_rate * tt)
    out = normalise(out, -5.0)
    return fade(out, 0.004, 0.12)


# --- Voice --------------------------------------------------------------------------------


def to_windows_path(path: str) -> str:
    if os.name == "nt":
        return path
    return subprocess.check_output(["wslpath", "-w", path], text=True).strip()


def speak_raw(text: str, wav_path: str) -> None:
    """Speaks `text` with the Windows voice into `wav_path` (16-bit mono 22050 Hz)."""
    txt_path = wav_path + ".txt"
    with open(txt_path, "w", encoding="utf-8") as f:
        f.write(text)
    script = (
        "Add-Type -AssemblyName System.Speech;"
        "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer;"
        "$s.SelectVoice('%s'); $s.Rate = %d;"
        "$fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(%d,"
        " [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,"
        " [System.Speech.AudioFormat.AudioChannel]::Mono);"
        "$s.SetOutputToWaveFile('%s', $fmt);"
        "$s.Speak((Get-Content -Raw -Encoding UTF8 '%s'));"
        "$s.Dispose()"
    ) % (VOICE, VOICE_RATE, RATE, to_windows_path(wav_path), to_windows_path(txt_path))
    exe = shutil.which("powershell.exe") or shutil.which("powershell")
    if exe is None:
        raise SystemExit("powershell.exe not found: the voice needs Windows text-to-speech "
                         "(run with --alarm-only to make only the alarm)")
    subprocess.run([exe, "-NoProfile", "-Command", script], check=True)


def shorten_pauses(samples: list, longest: float = 0.45) -> list:
    """Cuts pauses inside a line (the voice pauses over 1 s between sentences) to `longest`.

    Works on 10 ms blocks; a block is silent below -50 dBFS, so the cut is inaudible. The
    middle of a long pause is removed, so the end of one word and the start of the next stay.
    """
    block = int(0.01 * RATE)
    keep = int(longest / 0.01)
    blocks = [samples[i:i + block] for i in range(0, len(samples), block)]
    silent = [max(abs(s) for s in b) < 0.003 for b in blocks]
    out = []
    i = 0
    while i < len(blocks):
        if not silent[i]:
            out += blocks[i]
            i += 1
            continue
        j = i
        while j < len(blocks) and silent[j]:
            j += 1
        run = blocks[i:j]
        if len(run) > keep:
            run = run[:keep // 2] + run[len(run) - (keep - keep // 2):]
        for b in run:
            out += b
        i = j
    return out


def clean_voice(samples: list) -> list:
    """Trims the silence around the speech (keeps 60 ms either side), shortens long pauses,
    fades and normalises."""
    threshold = 0.01
    first = next(i for i, s in enumerate(samples) if abs(s) > threshold)
    last = len(samples) - 1 - next(i for i, s in enumerate(reversed(samples)) if abs(s) > threshold)
    pad = int(0.06 * RATE)
    trimmed = samples[max(0, first - pad):min(len(samples), last + pad)]
    return fade(normalise(shorten_pauses(trimmed), -3.0), 0.015, 0.04)


# --- Preview --------------------------------------------------------------------------------


def write_preview(path: str) -> None:
    out = []
    for name in CLIP_ORDER:
        clip = read_wav(os.path.join(OUT_DIR, name))
        length = len(clip) / RATE
        slot = max(LINE_SECONDS, length + LINE_GAP)
        out += clip + [0.0] * (int(round(slot * RATE)) - len(clip))
    write_wav(path, out)


def main() -> None:
    args = sys.argv[1:]
    os.makedirs(OUT_DIR, exist_ok=True)
    if "--preview" in args:
        write_preview(os.path.abspath(args[args.index("--preview") + 1]))
        return
    write_wav(os.path.join(OUT_DIR, "alarm.wav"), make_alarm())
    if "--alarm-only" in args:
        return
    # In WSL, Windows reads the temp folder through \\wsl.localhost (wslpath -w).
    with tempfile.TemporaryDirectory() as tmp:
        for name, text in LINES:
            raw = os.path.join(tmp, name)
            speak_raw(text, raw)
            write_wav(os.path.join(OUT_DIR, name), clean_voice(read_wav(raw)))


if __name__ == "__main__":
    main()
