class_name ProcAudio
extends RefCounted
## Tiny procedural sounds so the kitchen props need no audio assets.
## (16-bit mono PCM built at runtime; works in the single-threaded WebGL export.)

const MIX_RATE: int = 22050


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


## Microwave "ding" (two bells).
static func ding() -> AudioStreamWAV:
	var n: int = int(MIX_RATE * 0.9)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t: float = float(i) / MIX_RATE
		var local_t: float = t if t < 0.45 else t - 0.45
		var env: float = exp(-local_t * 7.0)
		s[i] = (sin(TAU * 1568.0 * t) + 0.35 * sin(TAU * 3136.0 * t)) * env * 0.35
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


## Microwave motor hum, loops (exact number of cycles so the loop is seamless).
static func hum_loop() -> AudioStreamWAV:
	var n: int = MIX_RATE
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t: float = float(i) / MIX_RATE
		s[i] = (sin(TAU * 100.0 * t) * 0.6 + sin(TAU * 200.0 * t) * 0.25) * 0.22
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
