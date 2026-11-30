extends SceneTree
# Compose music tracks (env IDS="1,6,9") and time each; also report length, peak and RMS.
func _init() -> void:
	var M: Script = load("res://scripts/music.gd")
	var m: Node = Node.new()
	m.set_script(M)
	for s in OS.get_environment("IDS").split(","):
		var id := int(s)
		var t0 := Time.get_ticks_msec()
		var w: AudioStreamWAV = m.call("_compose_for", id)
		var ms := Time.get_ticks_msec() - t0
		var d := w.data
		var ch := 2 if w.stereo else 1
		var frames := d.size() / (2 * ch)
		var peak := 0.0
		var sq := 0.0
		for i in range(0, d.size() / 2, 7):
			var v := float(d.decode_s16(i * 2)) / 32768.0
			peak = maxf(peak, absf(v))
			sq += v * v
		var rms := sqrt(sq / float(d.size() / 14))
		print("MTIME track %d: %d ms, %.1f s, %s, peak %.2f, rms %.3f (%.1f dBFS)" % [id, ms, float(frames) / float(w.mix_rate), "stereo" if w.stereo else "mono", peak, rms, 20.0 * log(rms) / log(10.0)])
	m.free()
	quit()
