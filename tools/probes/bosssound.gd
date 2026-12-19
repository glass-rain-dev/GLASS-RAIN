extends SceneTree
# Run headless. Check the streams as the game receives them, including
# the cache, sample rate, headroom for volleys and the furnace loop seam.
const Sfx = preload("res://scripts/sfx.gd")
const Bank = preload("res://scripts/boss_sound.gd")
var _failed := false

func _check(ok: bool, key: String, what: String) -> void:
	if not ok:
		push_error(key + " " + what)
		_failed = true

func _init() -> void:
	var start := Time.get_ticks_msec()
	for key: String in Bank.CUES:
		_check(Sfx.WARM.count(key) == 1, key, "missing or duplicated in Sfx.WARM")
		var s := Sfx._stream(key)
		_check(Sfx._stream(key) == s, key, "not cached")
		_check(s.mix_rate == Bank.RATE and not s.stereo and s.format == AudioStreamWAV.FORMAT_16_BITS, key, "wrong format")
		var data := s.data
		var n := data.size() / 2
		var loop := key == "fortress_beam"
		var expected := float(Bank.CUES[key][0]) - (.16 if loop else 0.0)
		_check(absf(s.get_length() - expected) < .001, key, "unexpected length")
		if loop:
			_check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_begin == 0 and s.loop_end == n, key, "loop extent")
		else:
			_check(s.loop_mode == AudioStreamWAV.LOOP_DISABLED and data.decode_s16(0) == 0 and data.decode_s16(2*n-2) == 0, key, "one-shot endpoints")
		var energy := 0.0
		var best := 0.0
		var peak := 0.0
		var window := s.mix_rate / 10
		var step := 0.0
		var previous := 0.0
		for i in n:
			var sample := data.decode_s16(2*i) / 32768.0
			energy += sample * sample
			if i >= window:
				var out := data.decode_s16(2*(i-window)) / 32768.0
				energy -= out * out
			best = maxf(best, energy)
			peak = maxf(peak, absf(sample))
			if i > 0:
				step += (sample - previous) * (sample - previous)
			previous = sample
		if loop:
			var seam := absf(previous - data.decode_s16(0) / 32768.0)
			_check(seam < 4.0 * sqrt(step / (n - 1)), key, "loop discontinuity")
		var db := linear_to_db(sqrt(best / window))
		_check(absf(db - float(Bank.CUES[key][1])) < 1.5, key, "unexpected loudness %.1f dB" % db)
		_check(peak < .90, key, "peak over ceiling")
	print("Boss audio: %d cues checked in %d ms, passed %s" % [Bank.CUES.size(), Time.get_ticks_msec() - start, not _failed])
	quit(1 if _failed else 0)
