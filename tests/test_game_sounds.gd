extends "res://tests/unit_test_base.gd"
## The generated sounds (GameSounds): each exists, is audible, does not clip, has the right length
## and loops cleanly. Checked by numbers; how they sound is judged by ear.

const IDS: Array[StringName] = [&"city", &"bell", &"pickup", &"quake", &"siren", &"ambulance_siren", &"heartbeat",
		&"rewind", &"minigame_start", &"minigame_complete", &"stairs", &"notify", &"zip", &"door"]


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(wav.data.size() / 2)
	for i: int in out.size():
		out[i] = wav.data.decode_s16(i * 2) / 32768.0
	return out


func test_every_sound_is_audible_and_not_clipped() -> void:
	for id: StringName in IDS:
		var wav: AudioStreamWAV = GameSounds.stream(id)
		var s: PackedFloat32Array = _samples(wav)
		var peak: float = 0.0
		for v: float in s:
			peak = maxf(peak, absf(v))
		check(s.size() > 1000, "%s has samples" % id)
		check(peak > 0.3 and peak < 0.95, "%s peak %.2f is audible, not clipped" % [id, peak])
		check(GameSounds.VOLUME_DB.has(id), "%s has a volume" % id)


func test_loops_are_flagged() -> void:
	for id: StringName in IDS:
		var wav: AudioStreamWAV = GameSounds.stream(id)
		var looping: bool = wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		check_eq(looping, GameSounds.is_looping(id), "%s loop flag" % id)


func test_lengths() -> void:
	var rate: float = GameSounds.MIX_RATE
	check(absf(_samples(GameSounds.stream(&"heartbeat")).size() / rate - GameSounds.HEARTBEAT_SECONDS) < 0.01,
			"heartbeat length")
	check(absf(_samples(GameSounds.stream(&"siren")).size() / rate - GameSounds.SIREN_SECONDS) < 0.01,
			"siren length")
	check(absf(_samples(GameSounds.stream(&"rewind")).size() / rate - GameSounds.REWIND_SECONDS) < 0.01,
			"rewind length")


func test_loops_have_no_click_at_the_seam() -> void:
	for id: StringName in [&"heartbeat", &"stairs"]:
		var s: PackedFloat32Array = _samples(GameSounds.stream(id))
		check(absf(s[0] - s[s.size() - 1]) < 0.2, "%s seam is smooth" % id)
	var city: PackedFloat32Array = _samples(GameSounds.stream(&"city"))
	var step: float = absf(city[0] - city[city.size() - 1])
	check(step < 0.5, "city seam is smooth")


func test_one_shots_end_quietly() -> void:
	for id: StringName in [&"bell", &"pickup", &"minigame_start", &"minigame_complete", &"rewind", &"notify", &"zip", &"door", &"siren", &"ambulance_siren"]:
		var s: PackedFloat32Array = _samples(GameSounds.stream(id))
		check(absf(s[s.size() - 1]) < 0.05, "%s ends quietly" % id)


func test_sounds_are_cached() -> void:
	check(GameSounds.stream(&"bell") == GameSounds.stream(&"bell"), "same stream twice")


func test_siren_passes_are_distinct_non_looping_and_fade_in() -> void:
	var fire: AudioStreamWAV = GameSounds.stream(&"siren")
	var ambulance: AudioStreamWAV = GameSounds.stream(&"ambulance_siren")
	check(fire.data != ambulance.data, "the fire engine and ambulance use distinct sounds")
	for wav: AudioStreamWAV in [fire, ambulance]:
		check_eq(wav.loop_mode, AudioStreamWAV.LOOP_DISABLED, "each vehicle passes once")
		var samples: PackedFloat32Array = _samples(wav)
		var beginning_peak: float = 0.0
		for i: int in int(GameSounds.MIX_RATE * 0.15):
			beginning_peak = maxf(beginning_peak, absf(samples[i]))
		check(beginning_peak < 0.05, "the vehicle fades in from afar")
