class_name GameSounds
extends RefCounted
## The game's sound effects, all built in code (16-bit mono PCM, like ProcAudio), so there are no
## audio assets to import or export and it works in the single-threaded WebGL build. Every sound is
## built once and cached. Tone, length and loudness are the named constants below: change those to
## tune a sound by ear. Looping sounds start and end near silence or are cross-faded, so they loop
## without a click. Which sound plays when is SoundDirector's job (rules in SoundRules).

const MIX_RATE: int = 22050
const TAU_F: float = TAU

## Volume (dB) for each sound when it plays; quiet beds (city, heartbeat, siren) sit low.
const VOLUME_DB: Dictionary = {
	&"city": -20.0,
	&"notify": -9.0,
	&"zip": -10.0,
	&"door": -8.0,
	&"bell": -8.0,
	&"pickup": -10.0,
	&"quake": -8.0,
	&"siren": -20.0,
	&"ambulance_siren": -21.0,
	&"heartbeat": -22.0,
	&"rewind": -9.0,
	&"minigame_start": -10.0,
	&"minigame_complete": -8.0,
	&"stairs": -12.0,
}

## Sounds that loop while they play.
const LOOPING: Array[StringName] = [&"city", &"quake", &"heartbeat", &"stairs"]

const CITY_SECONDS: float = 6.0
const QUAKE_SECONDS: float = 4.0
const SIREN_SECONDS: float = 4.2
const HEARTBEAT_SECONDS: float = 0.86
const STAIRS_SECONDS: float = 0.64
const REWIND_SECONDS: float = 3.0

static var _cache: Dictionary = {}


## The cached stream for a sound id (a key of VOLUME_DB).
static func stream(id: StringName) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var wav: AudioStreamWAV = _build(id)
	_cache[id] = wav
	return wav


static func is_looping(id: StringName) -> bool:
	return LOOPING.has(id)


## Plays a sound once from `owner` (any node in the tree) and frees the player afterwards.
## Does nothing outside the tree (unit tests).
static func play_once(owner: Node, id: StringName) -> void:
	if owner == null or not owner.is_inside_tree():
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream(id)
	player.volume_db = float(VOLUME_DB.get(id, -10.0))
	player.finished.connect(player.queue_free)
	owner.get_tree().root.add_child(player)
	player.play()


static func _build(id: StringName) -> AudioStreamWAV:
	match id:
		&"city":
			return _make(_city(), true)
		&"notify":
			return _make(_notify(), false)
		&"zip":
			return _make(_zip(), false)
		&"door":
			return _make(_door(), false)
		&"bell":
			return _make(_bell(), false)
		&"pickup":
			return _make(_pickup(), false)
		&"quake":
			return _make(_quake(), true)
		&"siren":
			return _make(_siren(false), false)
		&"ambulance_siren":
			return _make(_siren(true), false)
		&"heartbeat":
			return _make(_heartbeat(), true)
		&"rewind":
			return _make(_rewind(), false)
		&"minigame_start":
			return _make(_minigame_start(), false)
		&"minigame_complete":
			return _make(_minigame_complete(), false)
		&"stairs":
			return _make(_stairs(), true)
	return _make(PackedFloat32Array([0.0]), false)


static func _make(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func _zeros(seconds: float) -> PackedFloat32Array:
	var s: PackedFloat32Array = PackedFloat32Array()
	s.resize(int(MIX_RATE * seconds))
	return s


## One-pole low-pass filter (cutoff in Hz), in place.
static func _lowpass(s: PackedFloat32Array, cutoff: float) -> void:
	var a: float = 1.0 - exp(-TAU_F * cutoff / MIX_RATE)
	var y: float = 0.0
	for i: int in s.size():
		y += a * (s[i] - y)
		s[i] = y


## Removes what is below `cutoff` Hz (a low-pass subtracted from the signal), in place.
static func _highpass(s: PackedFloat32Array, cutoff: float) -> void:
	var low: PackedFloat32Array = s.duplicate()
	_lowpass(low, cutoff)
	for i: int in s.size():
		s[i] -= low[i]


static func _normalize(s: PackedFloat32Array, peak: float) -> void:
	var top: float = 0.0
	for v: float in s:
		top = maxf(top, absf(v))
	if top <= 0.0001:
		return
	var k: float = peak / top
	for i: int in s.size():
		s[i] *= k


## Cross-fades the end of a looped noise into its start so the loop has no seam.
static func _make_seamless(s: PackedFloat32Array, fade_seconds: float) -> PackedFloat32Array:
	var fade: int = int(MIX_RATE * fade_seconds)
	var n: int = s.size() - fade
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		out[i] = s[i]
	for i: int in fade:
		var w: float = float(i) / fade
		out[i] = s[i] * w + s[n + i] * (1.0 - w)
	return out


static func _noise(seconds: float, seed_value: int) -> PackedFloat32Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var s: PackedFloat32Array = _zeros(seconds)
	for i: int in s.size():
		s[i] = rng.randf_range(-1.0, 1.0)
	return s


# --- The sounds -------------------------------------------------------------------------------


## The city far away: a low steady traffic hum with a few cars passing by (each a slow swell of
## filtered noise) and a faint high airy layer. Loops (cross-faded), the cars stay away from the seam.
static func _city() -> PackedFloat32Array:
	var seconds: float = CITY_SECONDS + 0.5
	var hum: PackedFloat32Array = _noise(seconds, 11)
	_lowpass(hum, 320.0)
	_normalize(hum, 1.0)
	var air: PackedFloat32Array = _noise(seconds, 23)
	_lowpass(air, 3000.0)
	_highpass(air, 1500.0)
	var s: PackedFloat32Array = _zeros(seconds)
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		s[i] = hum[i] * (0.8 + 0.2 * sin(TAU_F * 0.35 * t)) + air[i] * 0.06
	# Cars passing: (start second, length, loudness, pitch cutoff in Hz).
	var cars: Array[Vector4] = [Vector4(1.0, 2.2, 0.5, 700.0), Vector4(3.8, 1.8, 0.35, 900.0),
			Vector4(5.0, 1.4, 0.3, 600.0)]
	for car: Vector4 in cars:
		var pass_noise: PackedFloat32Array = _noise(car.y, 100 + int(car.x * 10.0))
		_lowpass(pass_noise, car.w)
		_highpass(pass_noise, 150.0)
		_normalize(pass_noise, 1.0)
		var start: int = int(car.x * MIX_RATE)
		for i: int in pass_noise.size():
			if start + i >= s.size():
				break
			var p: float = float(i) / pass_noise.size()
			s[start + i] += pass_noise[i] * sin(PI * p) * sin(PI * p) * car.z
	s = _make_seamless(s, 0.5)
	_normalize(s, 0.7)
	return s


## Notification: a soft two-note chime (G5 then D6) for a message or mission screen.
static func _notify() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(0.9)
	_add_note(s, 783.99, 0.0, 0.5, 0.6)
	_add_note(s, 1174.66, 0.16, 0.7, 0.5)
	_normalize(s, 0.8)
	return s


## Elevator "ding": a bright bell tone with an inharmonic overtone that fades out.
static func _bell() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(1.4)
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		var env: float = exp(-3.2 * t)
		var tone: float = sin(TAU_F * 988.0 * t) + 0.35 * sin(TAU_F * 2093.0 * t) \
				+ 0.18 * sin(TAU_F * 2760.0 * t)
		s[i] = tone * env * minf(t / 0.004, 1.0)
	_normalize(s, 0.8)
	return s


## Picking something up: a short cloth rustle and a soft thump.
static func _pickup() -> PackedFloat32Array:
	var s: PackedFloat32Array = _noise(0.3, 5)
	_lowpass(s, 2500.0)
	_highpass(s, 300.0)
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		var rustle: float = exp(-9.0 * t) * minf(t / 0.01, 1.0)
		var thump: float = sin(TAU_F * 120.0 * t) * exp(-28.0 * t) * 0.9
		s[i] = s[i] * rustle + thump
	_normalize(s, 0.75)
	return s


## Earthquake: a deep rumble with a slow heave (low-passed noise plus a low hum).
static func _quake() -> PackedFloat32Array:
	var s: PackedFloat32Array = _noise(QUAKE_SECONDS + 0.5, 17)
	_lowpass(s, 140.0)
	_normalize(s, 1.0)
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		s[i] = s[i] * (0.75 + 0.25 * sin(TAU_F * 1.7 * t)) + 0.35 * sin(TAU_F * 43.0 * t)
	s = _make_seamless(s, 0.5)
	_normalize(s, 0.9)
	return s


## A distant vehicle approaches and recedes. The ambulance alternates two notes, while the
## fire engine sweeps continuously. Integrating pitch into phase avoids clicks between notes.
static func _siren(ambulance: bool) -> PackedFloat32Array:
	var samples: PackedFloat32Array = _zeros(SIREN_SECONDS)
	var phase: float = 0.0
	for i: int in samples.size():
		var t: float = float(i) / MIX_RATE
		var progress: float = float(i) / float(samples.size() - 1)
		var note: float = 610.0 + 220.0 * sin(TAU_F * t / 2.8)
		if ambulance:
			var alternate: float = clampf(sin(TAU_F * t / 0.92) * 4.0, -1.0, 1.0)
			note = 720.0 + 110.0 * alternate
		var passing_pitch: float = lerpf(1.06, 0.90, smoothstep(0.35, 0.68, progress))
		phase += TAU_F * note * passing_pitch / MIX_RATE
		var envelope: float = pow(sin(PI * progress), 2.0)
		samples[i] = envelope * (sin(phase) + 0.20 * sin(2.0 * phase))
	_lowpass(samples, 1400.0)
	_normalize(samples, 0.8)
	return samples


## A dim heartbeat: "lub-dub" every 0.86 s (about 70 per minute). Starts and ends in silence.
static func _heartbeat() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(HEARTBEAT_SECONDS)
	for beat: Vector2 in [Vector2(0.0, 1.0), Vector2(0.24, 0.7)]:
		var start: int = int(beat.x * MIX_RATE)
		for i: int in int(0.22 * MIX_RATE):
			if start + i >= s.size():
				break
			var t: float = float(i) / MIX_RATE
			var env: float = exp(-22.0 * t) * minf(t / 0.006, 1.0)
			s[start + i] += beat.y * env * (sin(TAU_F * 52.0 * t) + 0.4 * sin(TAU_F * 78.0 * t))
	_normalize(s, 0.9)
	return s


## Time running backwards: a rising sweep that speeds up, with a ticking underneath, then a soft end.
static func _rewind() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(REWIND_SECONDS)
	var n: int = s.size()
	var phase: float = 0.0
	var tick_gap: float = 0.25
	var next_tick: float = 0.0
	for i: int in n:
		var t: float = float(i) / MIX_RATE
		var p: float = t / REWIND_SECONDS
		var freq: float = 180.0 + 1500.0 * p * p
		phase += TAU_F * freq / MIX_RATE
		var env: float = minf(p / 0.1, 1.0) * (1.0 - smoothstep(0.88, 1.0, p))
		s[i] = (sin(phase) * 0.5 + sin(phase * 1.5) * 0.2) * env * (0.3 + 0.7 * p)
		if t >= next_tick:
			for k: int in int(0.02 * MIX_RATE):
				if i + k < n:
					s[i + k] += sin(TAU_F * 900.0 * k / MIX_RATE) * exp(-k / (0.004 * MIX_RATE)) * 0.5
			tick_gap = maxf(tick_gap * 0.9, 0.05)
			next_tick = t + tick_gap
	_normalize(s, 0.8)
	return s


## Minigame start: two quick rising notes (C5, then G5).
static func _minigame_start() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(0.45)
	_add_note(s, 523.25, 0.0, 0.22, 0.6)
	_add_note(s, 783.99, 0.14, 0.3, 0.6)
	_normalize(s, 0.8)
	return s


## Minigame complete: a bright rising arpeggio (C5, E5, G5, C6).
static func _minigame_complete() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(1.3)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
	for k: int in notes.size():
		_add_note(s, notes[k], 0.12 * k, 0.6 if k < 3 else 0.9, 0.55)
	_normalize(s, 0.85)
	return s


static func _add_note(s: PackedFloat32Array, freq: float, start_s: float, length_s: float,
		gain: float) -> void:
	var start: int = int(start_s * MIX_RATE)
	for i: int in int(length_s * MIX_RATE):
		if start + i >= s.size():
			break
		var t: float = float(i) / MIX_RATE
		var env: float = exp(-4.5 * t) * minf(t / 0.006, 1.0)
		s[start + i] += gain * env * (sin(TAU_F * freq * t) + 0.25 * sin(TAU_F * freq * 2.0 * t))


## A bag zip: a fast run of tiny ticks that rises in pitch and speed, with a short close at the end.
## It starts after a short pause so it lines up with the bag opening animation (the zipper moves
## from about 0.17 s to 0.33 s).
static func _zip() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(0.5)
	var grit: PackedFloat32Array = _noise(0.5, 77)
	_highpass(grit, 2500.0)
	var start: float = 0.14
	var length: float = 0.24
	var phase: float = 0.0
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		if t < start or t > start + length:
			continue
		var p: float = (t - start) / length
		phase += (55.0 + 70.0 * p) / MIX_RATE
		var tick: float = exp(-9.0 * fposmod(phase, 1.0))
		var env: float = minf(p / 0.08, 1.0) * (1.0 - smoothstep(0.85, 1.0, p))
		s[i] = grit[i] * tick * env + sin(TAU_F * (1800.0 + 2200.0 * p) * t) * tick * env * 0.15
	# The slider coming to rest.
	for k: int in int(0.04 * MIX_RATE):
		var i2: int = int((start + length) * MIX_RATE) + k
		if i2 < s.size():
			s[i2] += sin(TAU_F * 1400.0 * k / MIX_RATE) * exp(-k / (0.008 * MIX_RATE)) * 0.3
	_normalize(s, 0.8)
	return s


## A front door: the latch clicks, the hinge gives a short low creak, and the door settles with a
## soft thud.
static func _door() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(0.9)
	# Latch click.
	for k: int in int(0.03 * MIX_RATE):
		var t: float = float(k) / MIX_RATE
		s[k] += (sin(TAU_F * 1900.0 * t) + 0.5 * sin(TAU_F * 3100.0 * t)) * exp(-t / 0.004) * 0.5
	# Hinge creak: a slow wobbling tone, a little rough.
	var creak: PackedFloat32Array = _noise(0.5, 91)
	_lowpass(creak, 900.0)
	for i: int in creak.size():
		var t: float = float(i) / MIX_RATE + 0.05
		var p: float = float(i) / creak.size()
		var f: float = 210.0 + 50.0 * sin(TAU_F * 5.0 * t) + 70.0 * p
		var env: float = sin(PI * p)
		var idx: int = i + int(0.05 * MIX_RATE)
		if idx < s.size():
			s[idx] += (sin(TAU_F * f * t) * 0.35 + creak[i] * 0.8) * env * 0.5
	# Soft thud as the door stops.
	var at: int = int(0.6 * MIX_RATE)
	for k: int in int(0.25 * MIX_RATE):
		if at + k >= s.size():
			break
		var t: float = float(k) / MIX_RATE
		s[at + k] += sin(TAU_F * 70.0 * t) * exp(-16.0 * t) * 0.9
	_normalize(s, 0.8)
	return s


## Footsteps going down stairs: two dull steps per loop, the second a little lower.
static func _stairs() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(STAIRS_SECONDS)
	var steps: Array[Vector2] = [Vector2(0.0, 1.0), Vector2(0.32, 0.85)]
	for step: Vector2 in steps:
		var start: int = int(step.x * MIX_RATE)
		var thud: PackedFloat32Array = _noise(0.14, 41 + int(step.x * 100.0))
		_lowpass(thud, 700.0 * step.y)
		for i: int in thud.size():
			if start + i >= s.size():
				break
			var t: float = float(i) / MIX_RATE
			var env: float = exp(-26.0 * t) * minf(t / 0.003, 1.0)
			s[start + i] += (thud[i] * 2.0 + sin(TAU_F * 85.0 * step.y * t) * 0.8) * env * step.y
	_normalize(s, 0.85)
	return s
