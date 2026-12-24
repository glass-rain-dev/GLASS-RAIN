extends RefCounted
# ACT II's sounds (2026-12-24), made where the rest are (sfx.gd: its worker makes
# them as the game boots, `make` for a key of CUES): the drowned and the water
# on them, the blade, and REMEMBRANCE: time dragged down, the world heard
# through it, and time let go again. Nothing here is a tone: air, water, struck
# steel, in sfx.gd's own shapes.

const Sfx = preload("res://scripts/sfx.gd")

# How loud each is made (sfx.gd _level); a loop is [dB, true].
const CUES := {
	"drown_hover": [-20.0, true], "drown_drop": [-13.0, false],
	"sword_swing": [-15.0, false], "sword_hit": [-9.5, false], "sword_crit": [-7.5, false],
	"rem_in": [-9.0, false], "rem_loop": [-21.0, true], "rem_out": [-10.0, false], "rem_full": [-15.0, false],
	"rem_him": [-14.0, false],
}

static func make(key: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	match key:
		"drown_hover":
			# a body of water held in the air: it heaves, runs and bubbles
			buf.resize(Sfx._at(3.4))
			_wash(buf, 0, 3.4, 0.5, 260.0, 900.0, 0.55)
			_wash(buf, 0, 3.4, 0.3, 1500.0, 2600.0, 0.35)
			for k in 34:
				_bubble(buf, Sfx._at(randf() * 3.2), randf_range(260.0, 900.0), randf_range(0.1, 0.32))
			return _ring(buf, 0.5, key)
		"drown_drop":
			# it lets go: a slap of it, then what comes down after
			buf.resize(Sfx._at(0.9))
			Sfx._slap(buf, 0, 0.8, 90.0)
			_splash(buf, 0, 0.55, 0.9)
			for k in 12:
				_bubble(buf, Sfx._at(0.06 + 0.6 * pow(randf(), 1.4)), randf_range(500.0, 1500.0), randf_range(0.08, 0.26))
		"sword_swing":
			# an edge through the air, close by, and the hum of it going past
			buf.resize(Sfx._at(0.34))
			_wash(buf, 0, 0.3, 0.8, 900.0, 3400.0, 0.8, true)
			_wash(buf, Sfx._at(0.02), 0.26, 0.5, 2600.0, 6200.0, 0.75, true)
			Sfx._whine(buf, Sfx._at(0.01), 0.3, 1500.0, 640.0, 0.22, 0.9975)
		"sword_hit":
			buf.resize(Sfx._at(0.5))
			_slice(buf, 0, 0.85)
			Sfx._slap(buf, Sfx._at(0.012), 0.9, 64.0)
			Sfx._knock(buf, Sfx._at(0.004), 3100.0, 0.2, 16.0, 0.6, 5)
		"sword_crit":
			# the same, all the way through: the blow under it twice as big, and the
			# steel left ringing
			buf.resize(Sfx._at(1.1))
			_slice(buf, 0, 1.0)
			Sfx._slap(buf, Sfx._at(0.01), 1.0, 46.0)
			Sfx._slap(buf, Sfx._at(0.03), 0.8, 78.0)
			Sfx._knock(buf, Sfx._at(0.006), 2350.0, 0.5, 5.0, 0.66, 6)
			Sfx._knock(buf, Sfx._at(0.012), 4200.0, 0.3, 7.0, 0.6, 5)
			_splash(buf, Sfx._at(0.03), 0.3, 0.4)
		"rem_in":
			# the breath in, and everything dropping away under it
			buf.resize(Sfx._at(2.0))
			_wash(buf, 0, 0.32, 0.7, 500.0, 3800.0, 0.8, true)
			_fall(buf, Sfx._at(0.26), 1.5, 1.0, 210.0, 26.0)
			Sfx._slap(buf, Sfx._at(0.27), 1.0, 38.0)
			_wash(buf, Sfx._at(0.28), 1.6, 0.42, 2400.0, 130.0, 0.7)
			Sfx._knock(buf, Sfx._at(0.27), 1180.0, 0.28, 4.0, 0.7, 6)
		"rem_loop":
			# under it: air a long way down, and something vast turning over
			buf.resize(Sfx._at(6.0))
			_wash(buf, 0, 6.0, 0.9, 90.0, 150.0, 0.4)
			_wash(buf, 0, 6.0, 0.4, 300.0, 460.0, 0.75)
			for k in 4:
				_fall(buf, Sfx._at(0.4 + 1.3 * float(k)), 0.7, 0.28, 62.0, 34.0)
			return _ring(buf, 0.9, key)
		"rem_out":
			# it all coming back up to speed, and landing
			buf.resize(Sfx._at(1.1))
			_wash(buf, 0, 0.55, 0.8, 150.0, 3600.0, 0.7, true)
			_fall(buf, 0, 0.5, 0.6, 34.0, 170.0)
			Sfx._slap(buf, Sfx._at(0.5), 1.0, 60.0)
			_wash(buf, Sfx._at(0.5), 0.5, 0.4, 3000.0, 900.0, 0.5)
		"rem_full":
			# a charge come whole: two drops onto something hollow, and its ring
			buf.resize(Sfx._at(1.2))
			for k in 3:
				_bubble(buf, Sfx._at(0.09 * float(k)), [430.0, 640.0, 960.0][k], 0.5)
			Sfx._knock(buf, Sfx._at(0.2), 740.0, 0.5, 4.5, 0.62, 6)
			Sfx._knock(buf, Sfx._at(0.21), 1490.0, 0.25, 6.0, 0.55, 5)
		"rem_him":
			# someone is there who was not: a breath drawn through water, behind you
			buf.resize(Sfx._at(1.8))
			_wash(buf, 0, 1.1, 0.7, 240.0, 1300.0, 0.88, true)
			_fall(buf, Sfx._at(0.9), 0.8, 0.5, 88.0, 40.0)
			for k in 7:
				_bubble(buf, Sfx._at(0.3 + 0.12 * float(k) + 0.05 * randf()), randf_range(180.0, 420.0), 0.2)
	return Sfx._level(Sfx._soft(buf), float(CUES[key][0]))

# A loop: the last `over` seconds laid under the first, so it joins itself.
static func _ring(buf: PackedFloat32Array, over: float, key: String) -> AudioStreamWAV:
	var fade := Sfx._at(over)
	var m := buf.size() - fade
	for i in fade:
		var u := float(i) / float(fade)
		buf[i] = buf[i] * sqrt(u) + buf[m + i] * sqrt(1.0 - u)
	buf.resize(m)
	var s := Sfx._level(Sfx._soft(buf), float(CUES[key][0]))
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = m - 1
	return s

# Noise through a band sliding from `f0` to `f1`; `tight` how narrow. It rises
# and dies over `dur` (`swell`: most of the way in), or holds, heaving a little.
static func _wash(buf: PackedFloat32Array, start: int, dur: float, amp: float, f0: float, f1: float, tight := 0.5, swell := false) -> void:
	var n := Sfx._at(dur)
	var tmp := PackedFloat32Array()
	tmp.resize(n)
	var y1 := 0.0
	var y2 := 0.0
	var r := lerpf(0.9, 0.995, tight)
	var ph := randf() * TAU
	var peak := 0.0001
	for i in n:
		var u := float(i) / float(n)
		var t := float(i) / Sfx.RATE
		var f := f0 * pow(f1 / f0, u) if swell or dur < 2.0 else lerpf(f0, f1, 0.5 + 0.5 * sin(t * 1.7 + ph) * sin(t * 0.63 + ph * 2.0))
		var w := TAU * f / Sfx.RATE
		var y := randf_range(-1.0, 1.0) * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		var env := 0.75 + 0.25 * sin(t * 2.3 + ph)
		if swell:
			env = pow(u, 1.6) * (1.0 - smoothstep(0.82, 1.0, u)) * 1.4
		elif dur < 2.0:
			env = minf(t / 0.01, 1.0) * exp(-3.4 * u)
		tmp[i] = y * env
		peak = maxf(peak, absf(tmp[i]))
	Sfx._add_scaled(buf, start, tmp, amp / peak)

# A bubble: a ring that climbs as it goes, as they do coming up.
static func _bubble(buf: PackedFloat32Array, start: int, f: float, amp: float) -> void:
	var dur := clampf(26.0 / f, 0.02, 0.14)
	var n := Sfx._at(dur)
	var ph := 0.0
	for i in n:
		if start + i >= buf.size():
			return
		var u := float(i) / float(n)
		ph += TAU * f * (1.0 + 0.9 * u * u) / Sfx.RATE
		buf[start + i] += sin(ph) * amp * minf(u * 12.0, 1.0) * exp(-4.5 * u)

# Water thrown and coming down: a burst that breaks up into drops.
static func _splash(buf: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var n := Sfx._at(dur)
	var lp := 0.0
	var lp2 := 0.0
	var grain := 1.0
	var next := 0
	for i in n:
		if start + i >= buf.size():
			return
		var u := float(i) / float(n)
		if i >= next:
			grain = pow(randf(), 1.0 + 3.0 * u)
			next = i + int(Sfx.RATE * randf_range(0.001, 0.004 + 0.012 * u))
		var x := randf_range(-1.0, 1.0)
		lp += lerpf(0.55, 0.22, u) * (x - lp)
		lp2 += 0.05 * (x - lp2)
		buf[start + i] += (lp - lp2) * amp * lerpf(1.0, grain, minf(u * 3.0, 1.0)) * exp(-3.6 * u)

# An edge going through a man: the parting of it, quick and bright, then wet.
static func _slice(buf: PackedFloat32Array, start: int, amp: float) -> void:
	_wash(buf, start, 0.09, 0.7 * amp, 6800.0, 1900.0, 0.35)
	Sfx._slide(buf, start, 0.07, 0.4 * amp, 4200.0)
	var lp := 0.0
	for i in Sfx._at(0.26):
		var t := float(i) / Sfx.RATE
		lp += 0.07 * (randf_range(-1.0, 1.0) - lp)
		if start + i < buf.size():
			buf[start + i] += lp * 2.6 * amp * minf(t / 0.012, 1.0) * exp(-t * 15.0)

# Something huge going down (or up): a low body sliding between two pitches.
static func _fall(buf: PackedFloat32Array, start: int, dur: float, amp: float, f0: float, f1: float) -> void:
	var n := Sfx._at(dur)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		if start + i >= buf.size():
			return
		var u := float(i) / float(n)
		lp += 0.02 * (randf_range(-1.0, 1.0) - lp)
		ph += TAU * f0 * pow(f1 / f0, u) * (1.0 + lp * 0.6) / Sfx.RATE
		buf[start + i] += (sin(ph) + 0.35 * sin(ph * 2.01) + lp * 2.0) * amp * minf(u * 24.0, 1.0) * exp(-2.4 * u) * (1.0 - smoothstep(0.85, 1.0, u))
