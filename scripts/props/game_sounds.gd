class_name GameSounds
extends RefCounted
## The game's sound effects, all built in code (16-bit mono PCM, like ProcAudio), so there are no
## audio assets to import or export and it works in the single-threaded WebGL build. Every sound is
## built once and cached. Tone, length and loudness are the named constants below: change those to
## tune a sound by ear. Looping sounds start and end near silence or are cross-faded, so they loop
## without a click. Which sound plays when is SoundDirector's job (rules in SoundRules).

const MIX_RATE: int = 22050
const TAU_F: float = TAU

## Volume (dB) for each sound when it plays; quiet beds (crowd, heartbeat, siren) sit low.
const VOLUME_DB: Dictionary = {
	&"crowd": -20.0,
	&"bell": -8.0,
	&"pickup": -10.0,
	&"quake": -8.0,
	&"siren": -24.0,
	&"heartbeat": -22.0,
	&"rewind": -9.0,
	&"minigame_start": -10.0,
	&"minigame_complete": -8.0,
	&"stairs": -12.0,
}

## Sounds that loop while they play.
const LOOPING: Array[StringName] = [&"crowd", &"quake", &"siren", &"heartbeat", &"stairs"]

const CROWD_SECONDS: float = 4.0
const QUAKE_SECONDS: float = 4.0
const SIREN_SECONDS: float = 3.0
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
		&"crowd":
			return _make(_crowd(), true)
		&"bell":
			return _make(_bell(), false)
		&"pickup":
			return _make(_pickup(), false)
		&"quake":
			return _make(_quake(), true)
		&"siren":
			return _make(_siren(), true)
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


## People talking far away: band-limited noise with a slow wobble in loudness, like a crowd murmur.
static func _crowd() -> PackedFloat32Array:
	var s: PackedFloat32Array = _noise(CROWD_SECONDS + 0.4, 11)
	_lowpass(s, 1100.0)
	_highpass(s, 180.0)
	var wobble: PackedFloat32Array = _noise(CROWD_SECONDS + 0.4, 29)
	_lowpass(wobble, 4.0)
	_normalize(wobble, 1.0)
	for i: int in s.size():
		s[i] *= 0.55 + 0.45 * absf(wobble[i])
	s = _make_seamless(s, 0.4)
	_normalize(s, 0.7)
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


## A fire engine siren heard from afar: a slow wail between about 450 and 950 Hz, muffled.
## The wail's period equals the loop length and 700 Hz * 3 s is a whole number of cycles, so it loops.
static func _siren() -> PackedFloat32Array:
	var s: PackedFloat32Array = _zeros(SIREN_SECONDS)
	var depth: float = 250.0
	var base: float = 700.0
	var period: float = SIREN_SECONDS
	for i: int in s.size():
		var t: float = float(i) / MIX_RATE
		var phase: float = TAU_F * (base * t - depth * period / TAU_F * cos(TAU_F * t / period))
		s[i] = sin(phase) + 0.25 * sin(2.0 * phase)
	_lowpass(s, 1400.0)
	_normalize(s, 0.8)
	return s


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
