extends "res://tests/unit_test_base.gd"
## ProcAudio microwave sounds (#78): no clipping, no DC, a click-free loop seam and beeps
## that start and end at silence.


func _samples(wav: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(wav.data.size() >> 1)
	for i in out.size():
		out[i] = wav.data.decode_s16(i * 2) / 32768.0
	return out


func _peak(s: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for v: float in s:
		peak = maxf(peak, absf(v))
	return peak


func test_hum_loop_is_seamless_and_not_clipped() -> void:
	var wav: AudioStreamWAV = ProcAudio.hum_loop()
	var s: PackedFloat32Array = _samples(wav)
	check_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "hum loops")
	check_eq(wav.loop_end, s.size(), "loop covers the whole buffer")
	var peak: float = _peak(s)
	check(peak < 0.9 and peak > 0.1, "hum peak in range: %f" % peak)
	var sum: float = 0.0
	var max_step: float = 0.0
	for i in s.size():
		sum += s[i]
		if i > 0:
			max_step = maxf(max_step, absf(s[i] - s[i - 1]))
	check(absf(sum / s.size()) < 0.005, "hum has no DC offset")
	var seam: float = absf(s[0] - s[s.size() - 1])
	check(seam <= max_step, "loop seam %f is no bigger than a normal step %f" % [seam, max_step])


func test_beeps_are_clean() -> void:
	var s: PackedFloat32Array = _samples(ProcAudio.ding())
	var peak: float = _peak(s)
	check(peak < 0.9 and peak > 0.1, "beep peak in range: %f" % peak)
	check(absf(s[0]) < 0.01 and absf(s[1]) < 0.01, "starts silent (soft attack)")
	check(absf(s[s.size() - 1]) < 0.001, "ends silent (no click at the end)")
	# Three separate beeps: count silent-to-sound transitions over 5 ms windows.
	var window: int = int(ProcAudio.MIX_RATE * 0.005)
	var beeps: int = 0
	var sounding: bool = false
	for start in range(0, s.size() - window, window):
		var loud: bool = false
		for i in range(start, start + window):
			if absf(s[i]) > 0.05:
				loud = true
				break
		if loud and not sounding:
			beeps += 1
		sounding = loud
	check_eq(beeps, 3, "pi-pi-pi")
