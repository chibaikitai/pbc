class_name ProcAudio
extends RefCounted
## Tiny procedural sounds so the kitchen props need no audio assets.
## (16-bit mono PCM built at runtime; works in the single-threaded WebGL export.)

const MIX_RATE: int = 22050
## Length of the microwave hum loop; a whole number of periods of every hum component.
const HUM_SECONDS: int = 2


static func _make(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


## Microwave "done" signal: the Japanese "pi, pi, pi" - three short soft beeps from a piezo buzzer.
## Each beep is a ~2.1 kHz tone with a little 3rd harmonic (piezo character, not a harsh square)
## and raised-cosine attack/release, so it starts and ends at zero with no clicks.
static func ding() -> AudioStreamWAV:
	const FREQ: float = 2093.0  # C7, typical microwave buzzer pitch
	const BEEP: float = 0.16  # seconds per beep
	const GAP: float = 0.12  # silence between beeps
	const RAMP: float = 0.008  # attack/release time
	const COUNT: int = 3
	var n: int = int(MIX_RATE * (COUNT * BEEP + (COUNT - 1) * GAP + 0.05))
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var k: int = int(t / (BEEP + GAP))
		var local_t: float = t - k * (BEEP + GAP)
		if k >= COUNT or local_t >= BEEP:
			continue  # PackedFloat32Array starts at 0.0
		var env: float = 1.0
		if local_t < RAMP:
			env = 0.5 - 0.5 * cos(PI * local_t / RAMP)
		elif local_t > BEEP - RAMP:
			env = 0.5 - 0.5 * cos(PI * (BEEP - local_t) / RAMP)
		var tone: float = sin(TAU * FREQ * local_t) + 0.12 * sin(TAU * FREQ * 3.0 * local_t)
		s[i] = tone * env * 0.4
	return _make(s, false)


## Water running: low-passed noise, loops.
static func water_loop() -> AudioStreamWAV:
	var n: int = MIX_RATE
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var y: float = 0.0
	for i in n:
		y += 0.35 * (rng.randf_range(-1.0, 1.0) - y)
		s[i] = y * 0.55
	return _make(s, true)


## Microwave running sound, loops: transformer hum (60 Hz mains plus harmonics, the 120 Hz buzz
## loudest), a soft band-passed fan whoosh, and a slow swell from the turntable.
## Seamless loop: every tone is a whole number of Hz and the turntable swell is 0.5 Hz, so all of
## them repeat exactly in HUM_SECONDS; the noise is crossfaded from its own tail into its head.
static func hum_loop() -> AudioStreamWAV:
	var n: int = MIX_RATE * HUM_SECONDS
	var fade: int = int(MIX_RATE * 0.1)
	# Fan: white noise -> one-pole high-pass (~150 Hz) -> two one-pole low-passes (~700 Hz).
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var noise := PackedFloat32Array()
	noise.resize(n + fade)
	var hp_a: float = exp(-TAU * 150.0 / MIX_RATE)
	var lp_a: float = 1.0 - exp(-TAU * 700.0 / MIX_RATE)
	var prev_x: float = 0.0
	var hp: float = 0.0
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in n + fade:
		var x: float = rng.randf_range(-1.0, 1.0)
		hp = hp_a * (hp + x - prev_x)
		prev_x = x
		lp1 += lp_a * (hp - lp1)
		lp2 += lp_a * (lp1 - lp2)
		noise[i] = lp2
	# Fold the extra tail onto the start so the last sample runs straight into the first.
	for i in fade:
		var w: float = float(i) / fade
		noise[i] = noise[i] * sqrt(w) + noise[n + i] * sqrt(1.0 - w)
	# Harmonic levels and fixed phases (spread so the peaks do not stack up).
	var freqs: Array[float] = [60.0, 120.0, 180.0, 240.0, 360.0]
	var amps: Array[float] = [0.45, 0.6, 0.16, 0.1, 0.04]
	var phases: Array[float] = [0.0, 1.3, 2.1, 0.7, 2.9]
	var s := PackedFloat32Array()
	s.resize(n)
	var peak: float = 0.0
	for i in n:
		var t: float = float(i) / MIX_RATE
		var hum: float = 0.0
		for h in freqs.size():
			hum += amps[h] * sin(TAU * freqs[h] * t + phases[h])
		var turntable: float = 1.0 + 0.12 * sin(TAU * 0.5 * t)
		s[i] = (hum + noise[i] * 1.6) * turntable
		peak = maxf(peak, absf(s[i]))
	# Normalise to -6 dBFS so the level is predictable; the player volume sets the loudness.
	for i in n:
		s[i] *= 0.5 / peak
	return _make(s, true)


## Short click for the stove igniter / knob.
static func click() -> AudioStreamWAV:
	var n: int = int(MIX_RATE * 0.12)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in n:
		var t: float = float(i) / MIX_RATE
		s[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.5
	return _make(s, false)


static func player_for(stream: AudioStream, parent: Node3D, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.unit_size = 3.0
	p.max_distance = 15.0
	parent.add_child(p)
	return p
