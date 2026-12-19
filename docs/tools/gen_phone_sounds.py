"""Generate the smartphone sound effects (assets/audio/phone/*.wav) by synthesis.

Standard library only. Run from the repository root:

    python3 -I docs/tools/gen_phone_sounds.py

All sounds are original (no recorded material, no real alert chime or ringtone).
Output: 16-bit PCM mono, 22050 Hz. alert.wav peaks at about -3 dBFS; the UI sounds are
quieter on purpose. vibrate.wav is a seamless loop (whole number of cycles of every
partial, envelope reaches zero at both ends); its loop is enabled in vibrate.wav.import.
The script is deterministic (fixed random seed), so re-running it gives identical files.
"""

import math
import os
import random
import struct
import wave

RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "phone")
TAU = 2.0 * math.pi


def db_to_gain(db: float) -> float:
    return 10.0 ** (db / 20.0)


def bandlimited(phase: float, freq: float, kind: str) -> float:
    """Additive square/saw with partials below Nyquist (no aliasing)."""
    total = 0.0
    n = 1
    while n * freq < RATE * 0.45:
        if kind == "square":
            if n % 2 == 1:
                total += math.sin(n * phase) / n
        else:  # saw
            total += math.sin(n * phase) / n * (1 if n % 2 else -1)
        n += 1
    return total * (4.0 / math.pi if kind == "square" else 2.0 / math.pi)


def normalise(samples: list, peak_db: float) -> list:
    peak = max(abs(s) for s in samples) or 1.0
    gain = db_to_gain(peak_db) / peak
    return [s * gain for s in samples]


def fade(samples: list, fade_in: float = 0.004, fade_out: float = 0.008) -> list:
    n_in = max(1, int(fade_in * RATE))
    n_out = max(1, int(fade_out * RATE))
    out = list(samples)
    for i in range(min(n_in, len(out))):
        out[i] *= i / n_in
    for i in range(min(n_out, len(out))):
        out[-1 - i] *= i / n_out
    return out


def write(name: str, samples: list) -> None:
    path = os.path.join(OUT_DIR, name)
    frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(round(s * 32767))))) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)
    print("%-11s %6.3f s %7d bytes" % (name, len(samples) / RATE, os.path.getsize(path)))


def tone_env(t: float, length: float, attack: float = 0.004, release: float = 0.012) -> float:
    if t < 0.0 or t >= length:
        return 0.0
    a = min(1.0, t / attack)
    r = min(1.0, (length - t) / release)
    return a * r


def make_alert() -> list:
    """Harsh repeating pattern: two short high pulses then a longer, lower falling tone.

    Each 0.5 s cycle: A (1480 Hz) 0.09 s, gap, A 0.09 s, gap, B 1110 -> 990 Hz 0.18 s, rest.
    Square + saw mix with a fast 32 Hz vibrato-ish warble on B for an urgent, buzzy feel.
    """
    length = 3.0
    cycle = 0.5
    events = [  # (start, duration, f_start, f_end)
        (0.00, 0.09, 1480.0, 1480.0),
        (0.12, 0.09, 1480.0, 1480.0),
        (0.24, 0.18, 1110.0, 990.0),
    ]
    n = int(length * RATE)
    out = [0.0] * n
    for c in range(int(length / cycle)):
        base = c * cycle
        for start, dur, f0, f1 in events:
            phase = 0.0
            i0 = int((base + start) * RATE)
            for k in range(int(dur * RATE)):
                i = i0 + k
                if i >= n:
                    break
                t = k / RATE
                f = f0 + (f1 - f0) * (t / dur)
                if f0 != f1:
                    f *= 1.0 + 0.012 * math.sin(TAU * 32.0 * t)
                phase += TAU * f / RATE
                v = 0.6 * bandlimited(phase, f, "square") + 0.4 * bandlimited(phase * 1.003, f, "saw")
                out[i] += v * tone_env(t, dur)
    return fade(normalise(out, -3.0), 0.003, 0.02)


def make_vibrate() -> list:
    """0.5 s seamless loop: 0.38 s motor buzz then silence, like a phone buzzing on a table.

    Every partial has a whole number of cycles in 0.5 s (fundamental 170 Hz = 85 cycles),
    and the envelope is zero at both ends, so the loop point is click-free.
    """
    length = 0.5
    n = int(length * RATE)
    buzz_len = 0.38
    rng = random.Random(7)
    out = [0.0] * n
    for i in range(n):
        t = i / RATE
        if t >= buzz_len:
            continue
        env = math.sin(math.pi * min(1.0, t / buzz_len)) ** 0.35
        rattle = 0.75 + 0.25 * math.sin(TAU * 34.0 * t)  # 17 cycles of rattle AM
        x = TAU * 170.0 * t
        v = (math.sin(x) + 0.45 * math.sin(2 * x + 0.3) + 0.25 * math.sin(3 * x + 1.1)
             + 0.12 * math.sin(4 * x))
        v += 0.08 * (rng.random() * 2.0 - 1.0)  # table rattle grit
        out[i] = v * env * rattle
    return normalise(out, -6.0)


def swish(length: float, f_lo: float, f_hi: float, up: bool, peak_db: float) -> list:
    """Filtered-noise swish with a gliding resonant band plus a faint sine."""
    rng = random.Random(11 if up else 13)
    n = int(length * RATE)
    out = []
    lp = bp = 0.0
    phase = 0.0
    for i in range(n):
        p = i / n
        g = p if up else 1.0 - p
        f = f_lo * (f_hi / f_lo) ** g
        # state-variable filter (resonant band-pass) over white noise
        fc = 2.0 * math.sin(math.pi * f / RATE)
        q = 0.35
        noise = rng.random() * 2.0 - 1.0
        hp = noise - lp - q * bp
        bp += fc * hp
        lp += fc * bp
        phase += TAU * f / RATE
        env = math.sin(math.pi * p) ** 1.5
        out.append((bp * 0.8 + 0.25 * math.sin(phase)) * env)
    return fade(normalise(out, peak_db), 0.003, 0.01)


def blip(notes: list, peak_db: float, brightness: float) -> list:
    """Sequence of short sine+harmonic blips. notes: list of (freq, duration)."""
    out = []
    for freq, dur in notes:
        phase = 0.0
        m = int(dur * RATE)
        for k in range(m):
            t = k / RATE
            phase += TAU * freq / RATE
            env = min(1.0, t / 0.002) * math.exp(-t / (dur * 0.35))
            v = math.sin(phase) + brightness * math.sin(2 * phase) + brightness * 0.4 * math.sin(3 * phase)
            out.append(v * env)
    return fade(normalise(out, peak_db), 0.001, 0.006)


def make_nav() -> list:
    """Very short soft tick: a damped 2.4 kHz ping with a tiny noise click."""
    rng = random.Random(5)
    n = int(0.04 * RATE)
    out = []
    for i in range(n):
        t = i / RATE
        v = math.sin(TAU * 2400.0 * t) * math.exp(-t / 0.006)
        v += 0.3 * (rng.random() * 2.0 - 1.0) * math.exp(-t / 0.0015)
        out.append(v)
    return fade(normalise(out, -16.0), 0.0005, 0.005)


def make_chat() -> list:
    """Chat App message chime ("pururun"): a quick bright trill that hops between two notes,
    then a short rising ping. Friendly and clearly different from the harsh alert."""
    notes = []
    for i in range(8):
        notes.append((1568.0 if i % 2 == 0 else 1976.0, 0.038))
    notes.append((2349.0, 0.05))
    notes.append((3136.0, 0.16))
    out = []
    for freq, length in notes:
        n = int(length * RATE)
        for i in range(n):
            t = i / RATE
            env = tone_env(t, length, 0.002, 0.01)
            if length > 0.1:
                env *= math.exp(-t / 0.07)
            v = math.sin(TAU * freq * t) + 0.18 * math.sin(TAU * freq * 2.0 * t)
            out.append(v * env)
    return fade(normalise(out, -8.0), 0.001, 0.02)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    write("alert.wav", make_alert())
    write("vibrate.wav", make_vibrate())
    write("open.wav", swish(0.15, 500.0, 3200.0, True, -13.0))
    write("close.wav", swish(0.15, 450.0, 2800.0, False, -13.0))
    write("nav.wav", make_nav())
    write("select.wav", blip([(1320.0, 0.035), (1980.0, 0.045)], -12.0, 0.25))
    write("back.wav", blip([(740.0, 0.06)], -13.0, 0.15))
    write("chat.wav", make_chat())


if __name__ == "__main__":
    main()
