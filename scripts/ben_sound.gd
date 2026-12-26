extends RefCounted
# BEN's noises (ben.gd SOUNDS: each stands in for one of the Bad Man's, at about
# its length and its loudness, so what warned you still does). All of him is a
# small boy, a great deal of water, and a cartridge that was not dried out
# properly: he laughs backwards, he screams till the machine jams on it, and
# whatever he says he says through a mouthful. All of it is made here; nothing is
# any other game's. Made by sfx.gd like the rest, but only once he is asked for
# (sfx.gd warm_more).

const Sfx = preload("res://scripts/sfx.gd")
const Water = preload("res://scripts/act_two_sound.gd")

# The loudest tenth of a second of each, in dBFS: the Bad Man's own, measured.
const CUES := {
	"ben_giggle": -13.5, "ben_scream": -6.0, "ben_yelp": -9.2, "ben_toll": -6.5, "ben_choke": -9.8, "ben_drain": -7.5,
	"ben_plop": -15.0, "ben_slap": -11.2, "ben_slop": -11.2, "ben_dunk": -10.0, "ben_burst": -11.5, "ben_tag": -15.0,
}
# What lands on you, or goes off at arm's length: played as the bosses' blows are.
const BLOWS := ["ben_plop", "ben_slap", "ben_slop", "ben_dunk", "ben_burst"]

static func make(key: String) -> AudioStreamWAV:
	var b := PackedFloat32Array()
	match key:
		"ben_giggle":
			# hee hee hee, and all of it the wrong way round: each one swells up and is bitten off
			var g := PackedFloat32Array()
			g.resize(Sfx._at(0.77))
			for k in 6:
				var at := 0.03 + 0.142 * float(k) - 0.004 * float(k * k)
				var f := 640.0 * pow(0.945, float(k)) * (1.06 if k % 2 == 1 else 1.0)
				_breath(g, Sfx._at(at - 0.028), 0.04, 0.22, 2400.0)
				_throat(g, Sfx._at(at), 0.1, f * 1.12, f, f * 0.74, 0.95 - 0.09 * float(k), 520.0, 2950.0)
			g.reverse()
			b.resize(Sfx._at(1.0))
			Sfx._add_scaled(b, 0, g, 1.0)
			for k in 6:
				Water._bubble(b, Sfx._at(0.68 + 0.045 * float(k) + randf() * 0.015), 330.0 + 90.0 * float(k % 3) + 40.0 * float(k), 0.42 - 0.04 * float(k))
			_gargle(b, 0.3, 0.0, 1.0)
			_crunch(b, 4, 44.0)
		"ben_scream":
			# a throat full of water, up all at once; then the machine sticks on it, and runs down
			b.resize(Sfx._at(1.4))
			Water._splash(b, 0, 0.3, 0.7)
			_throat(b, 0, 0.78, 480.0, 1240.0, 1040.0, 1.0, 1050.0, 2900.0)
			_throat(b, Sfx._at(0.015), 0.62, 900.0, 1870.0, 1520.0, 0.3, 1400.0, 3400.0)
			_gargle(b, 0.45, 0.05, 0.62)
			Sfx._slap(b, 0, 1.1, 44.0)
			_stick(b, 0.56, 0.047, 0.62, 1.2)
			_throat(b, Sfx._at(1.2), 0.19, 900.0, 520.0, 190.0, 0.7)
			_crunch(b, 3, 28.0)
		"ben_yelp":
			b.resize(Sfx._at(0.66))
			_throat(b, 0, 0.5, 520.0, 930.0, 400.0, 0.9, 760.0, 2600.0)
			_gargle(b, 0.5, 0.0, 0.66)
			for k in 4:
				Water._bubble(b, Sfx._at(0.42 + 0.05 * float(k)), 300.0 + 90.0 * float(k), 0.4)
			_crunch(b, 4, 32.0)
		"ben_toll":
			# a bell on the bottom, heard coming before it is struck
			b.resize(Sfx._at(1.6))
			_bell(b, Sfx._at(0.42), 98.0, 1.0)
			var swell := PackedFloat32Array()
			swell.resize(Sfx._at(0.42))
			_bell(swell, 0, 98.0, 0.75)
			swell.reverse()
			Sfx._add_scaled(b, 0, swell, 1.0)
			Water._fall(b, Sfx._at(0.4), 1.1, 0.5, 64.0, 30.0)
			_gargle(b, 0.25, 0.0, 1.6)
			for k in 6:
				Water._bubble(b, Sfx._at(0.7 + 0.13 * float(k)), randf_range(150.0, 300.0), 0.16)
			_crunch(b, 5, 36.0)
		"ben_choke":
			# everything he swallowed, coming back: one great heave, then coughing the rest up
			b.resize(Sfx._at(3.0))
			_throat(b, 0, 0.42, 240.0, 330.0, 170.0, 0.8, 620.0, 1500.0)
			_glug(b, Sfx._at(0.05), 92.0, 0.9)
			_glug(b, Sfx._at(0.19), 116.0, 0.8)
			_pour(b, Sfx._at(0.1), 1.6, 2.6)
			_pour(b, Sfx._at(1.6), 1.35, 1.7)
			var fit := [[0.62, 1.0], [0.8, 0.8], [1.32, 0.95], [1.5, 0.75], [1.67, 0.6], [2.3, 0.6], [2.47, 0.4]]
			for c: Array in fit:
				_cough(b, Sfx._at(float(c[0]) + randf_range(-0.012, 0.012)), float(c[1]))
			for at: float in [1.05, 1.98]:
				_breath(b, Sfx._at(at), 0.24, 0.3, 1700.0, true)       # (and the air he gets between them)
			for k in 14:
				Water._bubble(b, Sfx._at(0.3 + 0.19 * float(k) + randf() * 0.05), randf_range(240.0, 800.0), 0.26)
			_crunch(b, 3, 48.0)
		"ben_drain":
			# the plug pulled: glug, glug, and the last of it going round
			b.resize(Sfx._at(2.3))
			var at := 0.0
			for k in 8:
				_glug(b, Sfx._at(at), 118.0 + 14.0 * float(k), 1.0 - 0.05 * float(k))
				at += 0.1 + 0.018 * float(k)
			_suck(b, Sfx._at(1.12), 0.95)
			_glug(b, Sfx._at(2.1), 84.0, 1.0)
			Water._bubble(b, Sfx._at(2.16), 420.0, 0.5)
		"ben_plop":
			b.resize(Sfx._at(0.5))
			_static(b, 0, 0.022, 0.5)
			_glug(b, Sfx._at(0.02), 150.0, 1.0)
			Water._bubble(b, Sfx._at(0.1), 240.0, 0.8)
			for k in 5:
				Water._bubble(b, Sfx._at(0.17 + 0.05 * float(k) + randf() * 0.02), randf_range(600.0, 1500.0), 0.26)
			Water._splash(b, Sfx._at(0.06), 0.3, 0.4)
		"ben_slap":
			# a wet sleeve, and the hand in the end of it
			b.resize(Sfx._at(0.26))
			Sfx._slap(b, 0, 1.0, 118.0)
			Water._splash(b, 0, 0.2, 0.85)
			Water._bubble(b, Sfx._at(0.05), 520.0, 0.3)
		"ben_slop":
			b.resize(Sfx._at(0.28))
			Sfx._slap(b, 0, 0.8, 92.0)
			Sfx._slap(b, Sfx._at(0.055), 0.9, 126.0)
			Water._splash(b, Sfx._at(0.01), 0.22, 0.85)
			Water._bubble(b, Sfx._at(0.09), 410.0, 0.3)
		"ben_dunk":
			# both arms, and all the water in him behind them: under you go
			b.resize(Sfx._at(0.6))
			Sfx._slap(b, 0, 1.2, 50.0)
			Sfx._slap(b, Sfx._at(0.03), 0.8, 84.0)
			Water._splash(b, 0, 0.5, 1.0)
			_glug(b, Sfx._at(0.08), 74.0, 0.9)
			for k in 7:
				Water._bubble(b, Sfx._at(0.18 + 0.05 * float(k)), randf_range(300.0, 1100.0), 0.3)
		"ben_burst":
			# your blow landing on him: a full bucket, struck, and what it knocks out of him
			b.resize(Sfx._at(0.55))
			for i in Sfx._at(0.0035):
				b[i] += randf_range(-1.0, 1.0) * 1.5
			Sfx._knock(b, 0, 210.0, 0.9, 40.0, 0.5, 4)
			Sfx._slap(b, 0, 1.0, 76.0)
			Water._splash(b, Sfx._at(0.01), 0.42, 0.8)
			_throat(b, Sfx._at(0.03), 0.2, 560.0, 430.0, 210.0, 0.55, 640.0, 1700.0)
			_gargle(b, 0.3, 0.03, 0.55)
		"ben_tag":
			b.resize(Sfx._at(0.2))
			Sfx._knock(b, 0, 88.0, 0.8, 30.0, 0.2, 3)
			_static(b, 0, 0.07, 0.3)
			Water._bubble(b, Sfx._at(0.02), 300.0, 0.4)
	Sfx._norm(b, 0.1)
	return Sfx._level(Sfx._wav(b), float(CUES[key]))

# A voice, three of it a hair apart: from `f0` up (or down) to `top` in a
# twentieth of a second, and off toward `f1`. `m1` and `m2` are the shape of his
# mouth: wide open, unless it is told otherwise.
static func _throat(b: PackedFloat32Array, start: int, dur: float, f0: float, top: float, f1: float, amp: float, m1 := 900.0, m2 := 2650.0) -> void:
	var n := Sfx._at(dur)
	var ph := PackedFloat32Array([0.0, 0.33, 0.7])
	var at := PackedFloat32Array([1.0, 1.013, 0.985])
	var lo1 := 0.0
	var bd1 := 0.0
	var lo2 := 0.0
	var bd2 := 0.0
	var fa := 2.0 * sin(PI * m1 / Sfx.RATE)
	var fb := 2.0 * sin(PI * m2 / Sfx.RATE)
	var wander := 0.0
	for i in n:
		if start + i >= b.size():
			return
		var t := float(i) / Sfx.RATE
		var u := float(i) / float(n)
		wander += 0.003 * (randf_range(-1.0, 1.0) - wander)
		var f := lerpf(f0, top, smoothstep(0.0, 0.05, t)) if t < 0.05 else lerpf(top, f1, u * u)
		f *= 1.0 + wander * 0.9 + 0.035 * sin(TAU * 7.3 * t)
		var v := 0.0
		for k in 3:
			ph[k] = fposmod(ph[k] + f * at[k] / Sfx.RATE, 1.0)
			v += 2.0 * ph[k] - 1.0
		lo1 += fa * bd1
		bd1 += fa * (v - lo1 - 0.24 * bd1)
		lo2 += fb * bd2
		bd2 += fb * (v - lo2 - 0.2 * bd2)
		var s := (bd1 * 0.85 + bd2 * 0.6 + v * 0.1) * (1.0 - 0.5 * (0.5 + 0.5 * sin(TAU * 74.0 * t)))
		b[start + i] += tanh(s * 0.42) * minf(t / 0.012, 1.0) * minf((dur - t) / 0.03, 1.0) * amp

# Whatever is in `b` between two times said through water: it chokes and
# clears, dull while it is choked.
static func _gargle(b: PackedFloat32Array, deep: float, from: float, to: float) -> void:
	var lp := 0.0
	var gate := 1.0
	var want := 1.0
	var next := 0
	for i in range(Sfx._at(from), mini(Sfx._at(to), b.size())):
		if i >= next:
			next = i + int(Sfx.RATE * randf_range(0.016, 0.05))
			want = randf_range(0.0, 1.0)
		gate += 0.004 * (want - gate)
		lp += lerpf(0.06, 0.7, gate) * (b[i] - lp)
		b[i] = lerpf(b[i], lp * lerpf(0.75, 1.25, gate), deep * 1.6 if deep * 1.6 < 1.0 else 1.0)

# The machine jamming: the `bit` seconds from `at` over and over, till `to`.
static func _stick(b: PackedFloat32Array, at: float, bit: float, from: float, to: float) -> void:
	var a := Sfx._at(at)
	var n := Sfx._at(bit)
	for i in range(Sfx._at(from), mini(Sfx._at(to), b.size())):
		b[i] = b[a + (i - Sfx._at(from)) % n] * 0.9

# As little of it kept as the cartridge had room for: each sample held for
# `hold`, on `steps` levels.
static func _crunch(b: PackedFloat32Array, hold: int, steps: float) -> void:
	Sfx._norm(b, 1.0)
	var held := 0.0
	for i in b.size():
		if i % hold == 0:
			held = roundf(b[i] * steps) / steps
		b[i] = held * 0.8 + b[i] * 0.2

static func _static(b: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var held := 0.0
	for i in Sfx._at(dur):
		if i % 19 == 0:
			held = snappedf(randf_range(-1.0, 1.0), 0.25)
		b[start + i] += held * amp * (1.0 - float(i) / float(Sfx._at(dur)))

# Breath: a hiss with the shape of a mouth on it (`f`), out, or drawn in.
static func _breath(b: PackedFloat32Array, start: int, dur: float, amp: float, f: float, drawn := false) -> void:
	var n := Sfx._at(dur)
	var y1 := 0.0
	var y2 := 0.0
	var w := TAU * f / Sfx.RATE
	var r := 0.9
	for i in n:
		var u := float(i) / float(n)
		var y := randf_range(-1.0, 1.0) * (1.0 - r) * 2.0 + 2.0 * r * cos(w * (lerpf(0.75, 1.3, u) if drawn else 1.0)) * y1 - r * r * y2
		y2 = y1
		y1 = y
		if start + i >= 0 and start + i < b.size():
			b[start + i] += y * amp * (u * u * (1.0 - smoothstep(0.88, 1.0, u)) * 1.6 if drawn else sin(PI * u))

# A cough: shut, burst open, and the rasp of it after, wet.
static func _cough(b: PackedFloat32Array, start: int, amp: float) -> void:
	_breath(b, start, 0.05, amp * 1.5, 1250.0)
	_breath(b, start, 0.13, amp * 0.8, 780.0)
	_throat(b, start + Sfx._at(0.008), 0.13, 460.0, 350.0, 210.0, amp * 0.6, 700.0, 1750.0)
	Sfx._slap(b, start, amp * 0.35, 150.0)
	Water._splash(b, start + Sfx._at(0.03), 0.18, amp * 0.5)

# Water, out of him and onto the floor: it comes in gouts, and thins.
static func _pour(b: PackedFloat32Array, start: int, dur: float, amp: float) -> void:
	var n := Sfx._at(dur)
	var lp := 0.0
	var lo := 0.0
	var gout := 0.6
	var want := 1.0
	var next := 0
	for i in n:
		if start + i >= b.size():
			return
		if i >= next:
			next = i + int(Sfx.RATE * randf_range(0.03, 0.09))
			want = randf_range(0.25, 1.0)
		gout += 0.0012 * (want - gout)
		var u := float(i) / float(n)
		var x := randf_range(-1.0, 1.0)
		lp += lerpf(0.34, 0.2, gout) * (x - lp)
		lo += 0.035 * (lp - lo)
		b[start + i] += (lp - lo) * gout * amp * minf(u * 14.0, 1.0) * pow(1.0 - u, 0.8)
	for k in int(dur * 26.0):
		var u := randf()
		Water._bubble(b, start + int(u * float(n)), randf_range(500.0, 1900.0), 0.2 * amp * (1.0 - u))

# A mouthful of air coming up through a pipe.
static func _glug(b: PackedFloat32Array, start: int, f: float, amp: float) -> void:
	var n := Sfx._at(0.12)
	var ph := 0.0
	for i in n:
		if start + i >= b.size():
			return
		var u := float(i) / float(n)
		ph += TAU * f * (1.0 - 0.3 * sin(minf(u * 2.0, 1.0) * PI) + 1.5 * u * u) / Sfx.RATE
		b[start + i] += tanh(1.6 * (sin(ph) + 0.3 * sin(2.0 * ph))) * sin(minf(u * 5.0, 1.0) * PI * 0.5) * exp(-3.2 * u) * amp

# The last of a bath going round the hole, faster and thinner, and stopping.
static func _suck(b: PackedFloat32Array, start: int, dur: float) -> void:
	var n := Sfx._at(dur)
	var y1 := 0.0
	var y2 := 0.0
	var turn := 0.0
	for i in n:
		if start + i >= b.size():
			return
		var u := float(i) / float(n)
		turn += lerpf(8.0, 27.0, u) / Sfx.RATE
		var w := TAU * lerpf(420.0, 1850.0, u * u) * (1.0 + 0.24 * sin(TAU * turn)) / Sfx.RATE
		var r := 0.982
		var y := randf_range(-1.0, 1.0) * (1.0 - r) * 2.0 * sin(w) + 2.0 * r * cos(w) * y1 - r * r * y2
		y2 = y1
		y1 = y
		b[start + i] += y * 9.0 * (0.55 + 0.45 * sin(TAU * turn)) * minf(u * 6.0, 1.0) * minf((1.0 - u) * 30.0, 1.0)

# Struck, a long way under: it hums on a wrong interval and its top never clears.
static func _bell(b: PackedFloat32Array, start: int, f: float, amp: float) -> void:
	var parts := [[1.0, 0.8, 2.1], [1.425, 0.62, 2.6], [2.03, 0.36, 3.6], [2.79, 0.24, 5.0], [4.3, 0.12, 8.0]]
	for i in b.size() - start:
		var t := float(i) / Sfx.RATE
		var v := 0.0
		for p: Array in parts:
			v += sin(TAU * f * float(p[0]) * t) * float(p[1]) * exp(-t * float(p[2]))
		b[start + i] += v * amp * minf(t / 0.003, 1.0) * (1.0 + 0.2 * sin(TAU * 4.1 * t)) + (randf_range(-1.0, 1.0) * exp(-t * 170.0) * 0.3 * amp)
