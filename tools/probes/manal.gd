extends SceneTree
# Compose one track (env ID, BARS = its bar count, BPM) and look at it the way a
# mix engineer would without ears: save it as a .wav, then per two bars the
# loudness, the share of energy in each band (sub, low, low-mid, mid, high-mid,
# air), the stereo width; the loop seam; the sharpest discontinuities (clicks)
# that do not sit on a 16th-note grid line; DC.
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var id := int(OS.get_environment("ID")) if OS.get_environment("ID") != "" else 1
	var bpm := float(OS.get_environment("BPM")) if OS.get_environment("BPM") != "" else 130.0
	var m: Node = Node.new()
	m.set_script(load("res://scripts/music.gd"))
	var w: AudioStreamWAV = m.call("_compose_for", id)
	m.free()
	var name := OS.get_environment("NAME") if OS.get_environment("NAME") != "" else "track%d" % id
	w.save_to_wav(OUT + name + ".wav")
	var d := w.data
	var rate := float(w.mix_rate)
	var st := w.stereo
	var frames := d.size() / (4 if st else 2)
	var L := PackedFloat32Array(); L.resize(frames)
	var R := PackedFloat32Array(); R.resize(frames)
	for i in frames:
		L[i] = float(d.decode_s16(i * 4 if st else i * 2)) / 32768.0
		R[i] = float(d.decode_s16(i * 4 + 2)) / 32768.0 if st else L[i]
	var bar := 240.0 / bpm
	var seg := int(bar * 2.0 * rate)
	# bands from a chain of one-pole low-passes on the mid signal
	var cuts := [80.0, 250.0, 700.0, 2000.0, 5000.0]
	var a := []
	for f in cuts:
		a.append(1.0 - exp(-TAU * float(f) / rate))
	var lp := [0.0, 0.0, 0.0, 0.0, 0.0]
	var names := ["sub<80", "low<250", "lmid<700", "mid<2k", "hmid<5k", "air"]
	print("ANAL %s: %.1f s, %d frames" % [name, float(frames) / rate, frames])
	var s := 0
	var dc := 0.0
	while s + seg <= frames:
		var e := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var tot := 0.0
		var side := 0.0
		var pk := 0.0
		for i in range(s, s + seg):
			var mid := (L[i] + R[i]) * 0.5
			var sd := (L[i] - R[i]) * 0.5
			dc += mid
			tot += mid * mid
			side += sd * sd
			pk = maxf(pk, maxf(absf(L[i]), absf(R[i])))
			var prev := 0.0
			var x := mid
			for k in 5:
				lp[k] += float(a[k]) * (x - float(lp[k]))
			var b0: float = lp[0]
			e[0] += b0 * b0
			for k in range(1, 5):
				var v: float = float(lp[k]) - float(lp[k - 1])
				e[k] += v * v
			var hi: float = x - float(lp[4])
			e[5] += hi * hi
		var rms := sqrt(tot / float(seg))
		var parts := ""
		var es := 0.0
		for v in e:
			es += float(v)
		for k in 6:
			parts += "%s %2.0f%%  " % [names[k], 100.0 * float(e[k]) / maxf(es, 1e-9)]
		print("  bars %2d-%2d: rms %5.1f dBFS peak %.2f width %3.0f%% | %s" % [int(float(s) / rate / bar), int(float(s) / rate / bar) + 1, 20.0 * log(maxf(rms, 1e-6)) / log(10.0), pk, 100.0 * sqrt(side / maxf(tot, 1e-12)), parts])
		s += seg
	print("  DC %.4f, seam jump L %.3f R %.3f" % [dc / float(frames), absf(L[0] - L[frames - 1]), absf(R[0] - R[frames - 1])])
	# clicks: big second differences away from the 16th grid (drum hits live on it)
	var six := bar / 16.0
	var worst := []
	for i in range(2, frames):
		var d2 := absf(L[i] - 2.0 * L[i - 1] + L[i - 2])
		if d2 > 0.12:
			var tt := float(i) / rate
			var g := fposmod(tt, six)
			if g > 0.004 and six - g > 0.004:
				worst.append([d2, tt])
	worst.sort_custom(func(x, y): return x[0] > y[0])
	print("  off-grid sharp edges: %d; worst %s" % [worst.size(), str(worst.slice(0, 6).map(func(x): return "%.2f@%.2fs" % [x[0], x[1]]))])
	quit()
