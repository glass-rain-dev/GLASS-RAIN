extends SceneTree
# A voice, looked at without ears (headless): synthesizes each sound in NAMES
# (default wyn_roar), writes it to tools/probes/out/<name>.wav, and prints per
# STEP seconds (default 0.1) its loudness (RMS dB), its pitch (the shortest
# lag whose autocorrelation is near the best, 60-400 Hz, and how voiced that
# window is), and the share of its energy in each band (sub, low, low-mid,
# mid, high-mid, air). Then the whole sound's RMS and peak: a rising cry reads
# as a pitch column that climbs; a dull one as all its energy under 700 Hz.
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var Sfx: Script = load("res://scripts/sfx.gd")
	var names := (OS.get_environment("NAMES") if OS.get_environment("NAMES") != "" else "wyn_roar").split(",")
	var step := float(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 0.1
	for nm: String in names:
		var t0 := Time.get_ticks_msec()
		var s: AudioStreamWAV = Sfx._stream(nm)
		var ms := Time.get_ticks_msec() - t0
		s.save_to_wav(OUT + nm + ".wav")
		var d := s.data
		var rate := float(s.mix_rate)
		var n := d.size() / 2
		var x := PackedFloat32Array()
		x.resize(n)
		var tot := 0.0
		var peak := 0.0
		for i in n:
			x[i] = float(d.decode_s16(i * 2)) / 32768.0
			tot += x[i] * x[i]
			peak = maxf(peak, absf(x[i]))
		print("VOX %s: %.2f s, built in %d ms, RMS %.1f dB, peak %.2f" % [nm, float(n) / rate, ms, 10.0 * log(tot / n + 1e-12) / log(10.0), peak])
		# bands from a chain of one-pole low-passes
		var cuts := [80.0, 250.0, 700.0, 2000.0, 5000.0]
		var a := []
		for f in cuts:
			a.append(1.0 - exp(-TAU * float(f) / rate))
		var lp := [0.0, 0.0, 0.0, 0.0, 0.0]
		var hop := int(step * rate)
		var win := 1024
		var lo := int(rate / 400.0)
		var hi := int(rate / 60.0)
		print("VOX   t      dB    f0   voiced  sub  low lmid  mid hmid  air")
		var at := 0
		while at + hop <= n:
			var e := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
			var rms := 0.0
			for i in range(at, at + hop):
				var v := x[i]
				rms += v * v
				var below := 0.0
				for k in 5:
					lp[k] += float(a[k]) * (v - float(lp[k]))
					var band := float(lp[k]) - below
					e[k] += band * band
					below = float(lp[k])
				e[5] += (v - below) * (v - below)
			rms = sqrt(rms / hop)
			var et := 0.0
			for k in 6:
				et += float(e[k])
			# pitch from the middle of the hop
			var c := at + hop / 2 - win / 2
			var best := 0.0
			var rs := PackedFloat32Array()
			rs.resize(hi + 1)
			if c >= 0 and c + win + hi < n:
				for lag in range(lo, hi + 1):
					var num := 0.0
					var e0 := 0.0
					var e1 := 0.0
					for i in range(c, c + win, 2):
						num += x[i] * x[i + lag]
						e0 += x[i] * x[i]
						e1 += x[i + lag] * x[i + lag]
					rs[lag] = num / sqrt(e0 * e1 + 1e-12)
					best = maxf(best, rs[lag])
			var f0 := 0.0
			if best > 0.3:
				for lag in range(lo, hi + 1):
					if rs[lag] >= best * 0.88 and (lag == hi or rs[lag] >= rs[lag + 1]) and rs[lag] >= rs[lag - 1]:
						f0 = rate / lag
						break
			var sh := ""
			for k in 6:
				sh += " %4.0f" % (100.0 * float(e[k]) / maxf(et, 1e-12))
			print("VOX %5.2f  %6.1f  %4.0f  %5.2f %s" % [float(at) / rate, 20.0 * log(rms + 1e-9) / log(10.0), f0, best, sh])
			at += hop
	quit()
