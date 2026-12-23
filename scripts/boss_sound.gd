extends RefCounted
# Boss attacks, made once on Sfx's warm thread. Each entry sets the
# duration and the loudest 100 ms in dBFS, before positional attenuation.
# Repeated shots have their own headroom. Don't level a volley like a solo.
const RATE := 32000
const CUES := {
	"bm_fold": [.59, -15], "bm_rake": [.24, -11], "bm_hook": [.25, -11],
	"bm_crush": [.48, -10], "bm_parry": [.52, -12],
	"wyn_draw": [.5, -15], "wyn_edge": [.28, -15], "wyn_cut": [.37, -12], "wyn_floor": [.62, -12],
	"wyn_split": [1.12, -9], "wyn_plunge": [1.3, -9], "wyn_tear": [.32, -19],
	"fortress_guns": [1.38, -10], "fortress_turret": [.31, -14],
	"fortress_incoming": [.67, -17], "fortress_shell": [.86, -13],
	"fortress_rack": [.52, -16], "fortress_missile": [.6, -14],
	"fortress_draw": [1.5, -14], "fortress_ignite": [.71, -11],
	"fortress_beam": [1.72, -17], "fortress_vent": [.76, -15],
	"host_whip": [.44, -13], "host_pounce": [.79, -11], "host_erupt": [1.02, -11],
	"host_spit": [.33, -15], "host_splash": [.48, -15], "host_bite": [.36, -13],
	"queen_tension": [.9, -15], "queen_sweep": [.57, -13],
	"queen_drop": [.32, -16], "queen_slam": [1.08, -10], "queen_pulse": [1.25, -13],
	"rain_slam": [1.36, -9], "rain_lance": [.54, -12], "rain_break": [.59, -12],
	"rain_cast": [.79, -14], "rain_shard": [.38, -19], "rain_bolt": [.17, -17],
	"rain_sheet": [1.92, -11],
	# his TYPHOON stage, and the hospital it is fought with
	"rain_point": [2.9, -8], "rain_lift": [1.15, -14], "rain_hurl": [.68, -12],
	"rain_wreck": [1.6, -9], "rain_flood": [3.9, -11], "rain_draw": [1.0, -15],
	"rain_claw": [1.35, -11], "rain_grab": [.62, -12], "rain_fling": [.85, -11],
	"hos_crack": [1.15, -11], "hos_glass": [1.4, -14], "hos_fall": [3.3, -10], "hos_thud": [1.05, -11],
	# ...and his last: the place put back together and thrown, and the sky
	"hos_rewind": [4.6, -9], "hos_open": [2.4, -14], "hos_wrath": [1.2, -11], "hos_shot": [.55, -12],
	"hos_burst": [.95, -12], "hos_recall": [1.7, -13], "hos_knit": [.5, -15], "hos_topple": [2.1, -10],
	"hos_slam": [2.7, -8], "sky_creak": [1.9, -16], "sky_shut": [2.8, -10], "sky_crack": [1.35, -8],
	"sky_fall": [1.15, -11], "sky_land": [3.1, -8], "air_out": [1.3, -10], "air_in": [7.0, -17],
}
var _rng := RandomNumberGenerator.new()
var _a := PackedFloat32Array()

static func make(key: String) -> AudioStreamWAV:
	var take := new()
	take._rng.seed = key.hash()
	var spec: Array = CUES[key]
	take._a.resize(roundi(float(spec[0]) * RATE))
	take._render(key)
	return take._finish(float(spec[1]), key == "fortress_beam")

# A band of rough air between two filter corners. Attack is measured
# from the start to the crest, decay is the time to fall by 8.7 dB.
func _air(at: float, rise: float, decay: float, low: float, high: float, gain: float) -> void:
	var fast := 1.0 - exp(-TAU * high / RATE)
	var slow := 1.0 - exp(-TAU * low / RATE)
	var f := 0.0
	var s := 0.0
	var env := gain * sqrt(2.0 / fast)
	var fade := exp(-1.0 / (RATE * decay))
	var peak := roundi(rise * RATE)
	var start := roundi(at * RATE)
	var end := mini(_a.size() - start, peak + roundi(5 * RATE * decay))
	for i in end:
		var x := _rng.randf_range(-1.0, 1.0)
		f += fast * (x - f)
		s += slow * (x - s)
		if i < peak:
			_a[start + i] += (f - s) * env * smoothstep(0.0, peak, i)
		else:
			_a[start + i] += (f - s) * env
			env *= fade

# A struck mode with an optional pitch bend as the material relaxes.
func _mode(at: float, hz: float, decay: float, gain: float, bend := 0.0) -> void:
	var step := TAU * hz / RATE
	var pitch := step * bend
	var fall := exp(-1.0 / (RATE * minf(.023, decay * .36)))
	var damp := exp(-1.0 / (RATE * decay))
	var phase := 0.0
	var start := roundi(at * RATE)
	for i in mini(_a.size() - start, roundi(5.0 * RATE * decay)):
		_a[start+i] += sin(phase) * gain
		phase += step + pitch
		pitch *= fall
		gain *= damp

# The first contact, pressure behind it, then the surface giving way.
# The short middle register carries the weight on small speakers.
func _blow(at: float, hz: float, decay: float, gain := 1.0) -> void:
	_air(at, .0006, .008, 440, 6700, .49 * gain)
	_mode(at, hz * 3.32, .023, .41 * gain, 1.38)
	_mode(at + .003, hz, decay, .96 * gain, 1.24)
	_mode(at + .006, hz * 1.93, decay * .51, .39 * gain, .35)
	_air(at + .004, .006, decay * .94, 39, 273, gain * .55)

# Inharmonic clusters, with faster damping in the higher modes.
func _plate(at: float, base: float, decay: float, gain: float) -> void:
	for ratio: float in [1.0, 1.61, 2.78, 4.16, 5.93]:
		_mode(at, base * ratio * _rng.randf_range(.982, 1.018), decay / sqrt(ratio), gain / sqrt(ratio))
	_air(at, .0005, .012, base, base * 6, gain * 1.36)

# Debris falls in short clusters. Mortar crumbles, ice sings briefly,
# liquid beads have an upward pitch bend as bubbles collapse.
func _scatter(at: float, span: float, count: int, gain: float, kind: String) -> void:
	for i in count:
		var u := _rng.randf()
		var t := at + span * u * u
		var v := gain * _rng.randf_range(.4, 1.0) * (1.0 - .72 * u)
		var f := _rng.randf_range(.72, 1.62)
		match kind:
			"ice":
				_plate(t, 1290 * f, .033 * f, v * .54)
				_air(t, .001, .011, 1850, 9700, v)
			"wet":
				_air(t, .002, .013 * f, 550, 4300 * f, v)
				_mode(t, 710 * f * f, .009, v * .78, -.47)
			"stone":
				_air(t, .0007, .016, 211 * f, 3030 * f, v)
				_mode(t, 347 * f, .012, v * .77, .26)

# Several cavities empty in quick succession. Space the last bubbles
# farther apart and move the resonances up as the cavities shrink.
func _rupture(at: float, span: float, gain: float) -> void:
	for i in 14:
		var u := i / 14.0
		var t := at + u * u * span
		var hz := (148 + 580 * u) * _rng.randf_range(.73, 1.29)
		var amp := gain * _rng.randf_range(.53, 1.0) * (1.0 - .58 * u)
		_mode(t, hz, .011, amp, -.6)
		_mode(t, 2.17 * hz, .008, amp * .38, -.63)
		_air(t, .001, .008, 180, hz * 4.0, amp * .65)

func _gust(at: float, peak: float, decay: float, gain := 1.0) -> void:
	_air(at, peak, decay, 65, 670, gain * .73)
	_air(at + peak * .43, peak * .62, decay * .59, 650, 4800, gain * .37)
	_air(at + peak * .78, peak * .28, decay * .46, 2500, 9500, gain * .16)

# What has been laid so far, from its end to its start.
func _backward() -> void:
	_a.reverse()
	var head := roundi(.06 * RATE)
	for i in head:
		_a[i] *= smoothstep(0.0, head, i)

func _render(key: String) -> void:
	match key:
		# The Bad Man. Smoke folds inward. Short alternating slashes
		# leave a gap before his next hit, only the third has a tail.
		"bm_fold":
			_gust(.0, .14, .021)
			_blow(.144, 65, .076, .84)
			_air(.16, .02, .086, 1600, 6200, .12)
		"bm_rake", "bm_hook", "bm_crush":
			var last := key == "bm_crush"
			var back := key == "bm_hook"
			_blow(0, 64 if last else (81 if back else 105), .095 if last else .042, 1.0 if last else .74)
			_gust(0, .012 if back else .023, .028, .68)
			for i in 4:
				var t := .009 + i * (.022 if back else .013)
				_air(t, .001, .009, 1260, 7900, .46)
				_mode(t, 755 + 116 * i, .009, .22, .89)
			_rupture(.018, .113 if back else .082, .34)
			if back:
				_blow(.068, 117, .028, .44)
			if last:
				_blow(.084, 51, .093, .53)
				_air(.065, .026, .087, 340, 1200, .22)
		"bm_parry":
			_blow(0, 88, .064)
			_plate(.009, 342, .042, .38)
			_gust(.016, .058, .062, .46)
			_scatter(.04, .26, 9, .28, "stone")

		# Wynard. Friction at the guard, edge cutting air, then a
		# different response for a hit, a miss, or breaking the floor.
		"wyn_draw":
			# Guard rattles as the blade rises. Leave the
			# last eighth of the tell clear for the edge coming down.
			_plate(0, 322, .05, .31)
			_plate(.046, 625, .041, .18)
			_air(.032, .23, .042, 510, 5240, .19)
			_air(.09, .24, .045, 92, 640, .31)
			for i in 18:
				var u := i / 18.0
				var t := .065 + u * .28 + _rng.randf_range(-.005, .005)
				_mode(t, 494 + u * 32, .037, .072, -.019)
				_mode(t, 1413 + u * 67, .018, .055)
			_plate(.336, 519, .058, .193)
		"wyn_edge":
			_plate(0, 409, .027, .22)
			_gust(0, .066, .036)
			_mode(.041, 207, .036, .28, .77)
		"wyn_cut":
			_blow(0, 90, .063)
			_air(0, .003, .035, 1240, 6200, .47)
			_plate(.009, 713, .052, .19)
			_scatter(.017, .094, 8, .25, "wet")
		"wyn_floor", "wyn_split", "wyn_plunge":
			var small := key == "wyn_floor"
			var leap := key == "wyn_plunge"
			_blow(0, 89 if small else (47 if leap else 56), .079 if small else .154)
			_plate(.002, 392 if small else 272, .115 if small else .17, .32)
			_plate(.021, 793, .08, .14)
			# The spine vibrates longer than the struck edge.
			_mode(.012, 512, .133 if small else .219, .21)
			_mode(.012, 518, .114, .135)
			_mode(.026, 1453, .14, .12)
			_mode(.012, 2501, .081, .091)
			_air(.013, .005, .061, 321, 5120, .44)
			_scatter(.034, .46 if small else .81, 14 if small else 30, .31, "stone")
			if not small:
				_blow(.091 if leap else .054, 47, .14, .69)
				_air(.074, .045, .218, 45, 498, .31)
				_plate(.184, 222, .058, .13)
		"wyn_tear":
			_blow(0, 107, .048)
			_scatter(.0, .21, 8, .4, "stone")

		# Behemoth. One paired salvo with separate breech returns.
		# The passing shells and their impacts each have their own position.
		"fortress_guns":
			for at: float in [0.0, .053]:
				_blow(at, 49, .126)
				_air(at, .001, .059, 83, 5100, .75)
				_air(at + .029, .025, .231, 40, 470, .46)
				_plate(at + .15, 161, .092, .25)
				_plate(at + .24, 237, .054, .18)
			_air(.31, .008, .18, 90, 1150, .25)
		"fortress_turret":
			_blow(0, 101, .049)
			_air(0, .001, .037, 330, 9100, .68)
			_plate(.055, 330, .025, .33)
		"fortress_incoming":
			_gust(0, .55, .028)
			_air(.12, .42, .025, 800, 2400, .55)
			for i in _a.size():
				var t := float(i) / RATE
				var env := smoothstep(.04, .52, t) * (1.0 - smoothstep(.52, .64, t))
				_a[i] += sin(TAU * (1293.0 - 478.0*t) * t) * .14 * env
		"fortress_shell", "fortress_missile":
			var shell := key == "fortress_shell"
			_blow(0, 52 if shell else 69, .11 if shell else .074)
			_air(0, .001, .024, 430, 8700, .76)
			_air(.004, .009, .091, 160, 1820, .59)
			_air(.057, .016, .138, 69, 453, .36)
			if shell:
				_blow(.046, 62, .08, .43)
			else:
				_plate(.012, 490, .058, .23)
			_scatter(.05, .45, 15, .31, "stone")
		"fortress_rack":
			_plate(0, 188, .062, .48)
			_air(.012, .004, .086, 84, 2400, .87)
			_gust(.033, .041, .082)
		"fortress_draw":
			# The paired shutters open, then the draft builds for 1.5 s.
			_air(.0, .001, .054, 131, 4350, .56)
			_plate(0, 154, .052, .18)
			_air(.138, .01, .08, 830, 5600, .29)
			_plate(.17, 202, .046, .16)
			_air(.024, 1.33, .035, 55, 520, .47)
			_air(.44, .91, .03, 530, 2680, .19)
			for i in _a.size():
				var t := float(i) / RATE
				var ph := TAU * t * (45.0 + 24.0 * t)
				var env := smoothstep(.03, 1.32, t) * (1.0 - smoothstep(1.35, 1.47, t))
				_a[i] += (.31 * sin(ph) + .17 * sin(ph*2.03) + .07 * sin(ph*4.94)) * env
		"fortress_ignite":
			_blow(0, 57, .16)
			_air(.001, .004, .093, 200, 5700, .65)
			_plate(.044, 143, .124, .15)
		"fortress_beam":
			# A moving contact roar. Turbulent, with sparse arcs instead
			# of a constant high oscillator under the player's crosshair.
			_air(0, .042, 11, 44, 408, .77)
			_air(0, .023, 9, 430, 3600, .31)
			for i in _a.size():
				var t := float(i) / RATE
				var ph := TAU*76.0*t + .38*sin(TAU*3.5*t)
				_a[i] *= .86 + .12*sin(3.0*ph) + .12*sin(60.0*t) + .14*sin(37.0*t)
				_a[i] += .37*sin(ph) + .15*sin(ph*2.0) + .078*sin(ph*5.0)
			for i in 30:
				_air(_rng.randf_range(.03,1.68), .001, .009, 1500, 6900, _rng.randf_range(.1,.46))
		"fortress_vent":
			_plate(0, 178, .065, .31)
			_air(.009, .015, .118, 980, 7200, .56)
			_air(.02, .01, .166, 101, 755, .58)
			_plate(.26, 218, .043, .25)

		# The Host and Mission share a wet, splintering shell. The tail
		# breaks the air 144 ms into the lash, in step with its hit test.
		"host_whip", "queen_sweep":
			var tip := .144 if key == "host_whip" else .197
			_gust(0, tip * .86, .061)
			_air(tip, .0004, .016, 590, 10500, 1.15)
			_mode(tip, 183, .036, .69, 1.9)
			_scatter(tip, .12, 8, .23, "wet")
		"host_pounce", "host_erupt":
			var rise := key == "host_erupt"
			_blow(0, 55 if rise else 71, .13)
			_air(.019, .022, .13, 118, 1818, .41)
			_blow(.076 if rise else .038, 114, .055, .64)
			_scatter(.02, .58, 23, .32, "stone" if rise else "wet")
			if rise:
				_air(.15, .036, .13, 210, 3840, .24)
				_scatter(.18, .6, 12, .18, "wet")
		"host_spit", "host_splash", "host_bite":
			var spit := key == "host_spit"
			var hit := key == "host_bite"
			_blow(0, 89 if hit else 153, .055, 1.0 if hit else .62)
			_air(.01, .014, .054, 430, 3690, .35)
			_scatter(0, .18 if spit or hit else .33, 18 if spit else 30, .44, "wet")
			_rupture(.008, .126 if spit else .208, .42 if hit else .57)
			if spit:
				_mode(.009, 224, .041, .55, -.71)
			elif hit:
				_plate(.002, 407, .026, .32)
		"queen_tension":
			_air(0, .69, .054, 112, 1290, .4)
			for i in 14:
				var u := float(i) / 14.0
				_plate(.04 + .76 * (2.0*u-u*u), 216 + 149*u, .021, .13 + .13*u)
			_scatter(.22, .55, 14, .19, "wet")
		"queen_drop":
			_gust(0, .293, .011)
			_air(.01, .269, .012, 48, 228, .83)
		"queen_slam":
			_blow(0, 48, .158)
			_plate(.001, 222, .022, .29)
			_rupture(.018, .257, .73)
			_rupture(.164, .28, .36)
			_blow(.041, 81, .091, .69)
			_air(.029, .015, .133, 95, 1270, .39)
			_scatter(.01, .36, 25, .47, "wet")
			_scatter(.061, .7, 19, .26, "stone")
		"queen_pulse":
			_blow(0, 59, .17)
			_air(0, .045, .21, 61, 777, .54)
			_rupture(.061, .36, .44)
			_scatter(.075, .81, 38, .28, "wet")
			_mode(.16, 84, .19, .33, -.44)
			_blow(.286, 48, .16, .63)

		# The Rain. Ice breaks first, then water spreads along the floor.
		"rain_slam", "rain_sheet":
			var sheet := key == "rain_sheet"
			_blow(0, 55, .135)
			_plate(.006, 668, .082, .22)
			_air(.014, .007, .064, 460, 7500, .55)
			_blow(.067, 48, .167, .66)
			_air(.032, .092, .31 if sheet else .21, 132, 1900, .48)
			_air(.079, .118, .34 if sheet else .16, 1290, 8340, .24)
			_scatter(.024, 1.48 if sheet else .76, 47 if sheet else 24, .32, "ice")
			_scatter(.157, .79, 29, .32, "wet")
			if sheet:
				_air(.21, .065, .28, 47, 748, .54)
				_blow(.31, 72, .13, .65)
				_blow(.46, 61, .14, .51)
		"rain_lance":
			_blow(.0, 82, .066)
			_plate(.007, 796, .081, .19)
			_gust(.003, .061, .077)
			_scatter(.023, .37, 11, .2, "ice")
		"rain_bolt":
			_air(0, .0004, .011, 640, 9400, .91)
			_air(.007, .009, .019, 146, 1530, .58)
			_mode(.002, 311, .013, .44, 1.76)
			_scatter(.001, .091, 6, .37, "ice")
		"rain_break", "rain_shard":
			var large := key == "rain_break"
			_blow(0, 79 if large else 115, .07 if large else .032)
			_plate(.003, 802, .048, .24)
			_scatter(.004, .19, 10, .31, "ice")
			if large:
				_air(.017, .033, .116, 559, 6450, .28)
				_scatter(.056, .34, 17, .33, "wet")
		"rain_cast":
			_plate(0, 479, .087, .21)
			_gust(0, .157, .12)
			_scatter(.01, .6, 21, .31, "ice")
		"rain_point":
			# Lightning on top of you: the rip of it, the clap, then the
			# sky rolling away in six or seven great pieces.
			for i in 8:
				_air(i * .016 + _rng.randf_range(0, .007), .0005, .013, 520, 10400, 1.15 - .1 * i)
			_blow(.028, 38, .29)
			_blow(.115, 53, .19, .82)
			_air(.02, .018, .27, 46, 940, .95)
			for i in 7:
				var t := .34 + i * .33 + _rng.randf_range(-.05, .05)
				_air(t, .085, .24, 31, 310, .62 * (1.0 - .11 * i))
				_mode(t + .05, 43 - 1.6 * i, .19, .27 * (1.0 - .1 * i), .2)
		"rain_lift":
			# Stone coming off wet tile, and the water climbing it.
			_scatter(0, .33, 13, .42, "stone")
			_mode(0, 57, .31, .42, -.32)
			_air(0, .48, .1, 128, 1180, .5)
			_air(.1, .56, .08, 880, 5300, .21)
			for i in 17:
				var u := i / 17.0
				_mode(.04 + u * .84, 188 + 430 * u, .021, .13, -.42)
			_scatter(.02, .95, 40, .24, "wet")
		"rain_hurl":
			_gust(0, .115, .092)
			_blow(.046, 69, .071, .52)
			_air(.018, .1, .13, 76, 520, .72)
			_scatter(.02, .42, 22, .3, "wet")
		"rain_wreck":
			# Tonnes of it, all at once: the hit, its bars, the pieces.
			_blow(0, 42, .16)
			_blow(.052, 63, .1, .62)
			_air(0, .0008, .046, 290, 7700, .82)
			_air(.018, .03, .21, 88, 1320, .56)
			_plate(.011, 208, .09, .19)
			_plate(.13, 291, .07, .11)
			_scatter(.018, 1.25, 52, .43, "stone")
			_scatter(.05, .62, 20, .21, "wet")
		"rain_flood":
			# A wall of water let go. It leaves with a blow, then roars
			# the length of the plaza, never twice at the same strength.
			_blow(0, 45, .21, .74)
			_air(0, .27, 1.55, 44, 470, .92)
			_air(.05, .34, 1.35, 390, 3250, .47)
			_air(.1, .42, 1.15, 2300, 9300, .19)
			for i in _a.size():
				var t := float(i) / RATE
				_a[i] *= .8 + .13 * sin(TAU * 5.3 * t + 2.0 * sin(TAU * .7 * t)) + .09 * sin(TAU * 11.9 * t)
			_scatter(0, 3.3, 130, .24, "wet")
		"rain_draw":
			# The water going the wrong way, into his arm.
			_air(0, .83, .03, 250, 2700, .41)
			_air(.1, .76, .028, 1750, 8100, .16)
			for i in 23:
				var u := i / 23.0
				_mode(.03 + .87 * u, 146 + 660 * u * u, .019, .1 + .15 * u, -.36)
			_scatter(0, .9, 26, .19, "wet")
		"rain_claw":
			_blow(0, 57, .115, .84)
			_gust(0, .185, .2)
			_air(.028, .12, .34, 68, 640, .74)
			_rupture(.02, .42, .4)
			_scatter(.02, 1.05, 44, .29, "wet")
		"rain_grab":
			_blow(0, 82, .062)
			_rupture(.004, .2, .62)
			_air(.005, .02, .082, 158, 1950, .52)
			_mode(.02, 65, .12, .52, -.31)
			_scatter(0, .32, 18, .4, "wet")
		"rain_fling":
			_gust(0, .16, .1)
			_air(.155, .0005, .019, 510, 9600, 1.0)
			_blow(.158, 59, .1, .84)
			_air(.1, .1, .21, 58, 620, .62)
			_scatter(.16, .42, 20, .3, "wet")

		# The hospital. A wall splits and its bars let go one by one;
		# storey after storey comes down on the one under it.
		"hos_crack":
			_blow(0, 60, .092, .82)
			_air(0, .0005, .018, 610, 8300, .84)
			for i in 10:
				var t := .045 + .66 * pow(i / 10.0, 1.4)
				_air(t, .0006, .011, 480, 7000, _rng.randf_range(.24, .58))
				_mode(t, 236 * _rng.randf_range(.7, 1.5), .021, .36, .5)
			_plate(.12, 129, .12, .2)
			_plate(.42, 173, .09, .16)
			_air(.09, .39, .19, 37, 270, .55)
			_scatter(.08, .95, 27, .26, "stone")
		"hos_glass":
			_air(0, .001, .031, 1750, 11200, .82)
			_plate(0, 1610, .072, .2)
			for at: float in [.09, .2, .36]:
				_plate(at, _rng.randf_range(1050, 2100), .06, .15)
				_air(at, .0008, .02, 2100, 11000, .4)
			_air(.03, .05, .22, 2600, 10200, .17)
			_scatter(0, 1.25, 66, .38, "ice")
		"hos_fall":
			_air(0, .36, .62, 38, 340, .92)
			_air(.1, .52, .72, 210, 2450, .33)
			for i in 7:
				var t := .24 + .27 * i + _rng.randf_range(-.05, .05)
				_blow(t, 42 + _rng.randf_range(0, 15), .13, .46 + .1 * i)
				_air(t, .001, .03, 250, 4600, .3)
			_plate(.7, 118, .12, .15)
			_plate(1.46, 141, .11, .13)
			_scatter(.16, 2.8, 92, .3, "stone")
			_air(1.7, .2, .55, 84, 930, .42)
		"hos_thud":
			_blow(0, 46, .135)
			_air(0, .001, .038, 236, 4000, .52)
			_air(.018, .05, .16, 58, 720, .42)
			_rupture(.012, .16, .3)
			_scatter(.02, .52, 24, .35, "wet")
			_scatter(.03, .72, 17, .29, "stone")

		# His last stage. The collapse, run backward: rubble quickening
		# toward the crash that made it, and then every wall is there.
		"hos_rewind":
			_render("hos_fall")
			_scatter(.4, 3.4, 90, .24, "stone")
			_scatter(.9, 2.6, 60, .2, "ice")
			_backward()
			_air(0, 3.7, .06, 90, 1500, .42)
			_blow(4.12, 47, .11, .74)
			_plate(4.13, 164, .1, .2)
		"hos_open":
			# Every joint in the place lets go of the next.
			_air(0, .5, .62, 38, 270, .8)
			for i in 15:
				var t := .02 + .05 * i + _rng.randf_range(0, .03)
				_mode(t, 121 * _rng.randf_range(.7, 2.1), .04, .3, .4)
				_air(t, .0006, .012, 420, 5200, .22)
			_plate(.05, 98, .42, .24)
			_plate(.22, 147, .34, .16)
			_scatter(.1, 1.7, 34, .16, "stone")
		"hos_wrath":
			_air(0, .93, .045, 48, 620, .74)
			for i in 30:
				var u := i / 30.0
				var t := .98 * (1.0 - pow(1.0 - u, 1.7))
				_mode(t, _rng.randf_range(78, 190), .022, .2 + .3 * u, .42)
				_air(t, .0006, .012, 360, 5200, .13 + .24 * u)
			_scatter(.1, .85, 30, .28, "stone")
		"hos_shot":
			# A room torn out of a wall, and the air it leaves in.
			_air(0, .0005, .019, 330, 7600, 1.0)
			_blow(.002, 58, .066, .82)
			_plate(.004, 187, .04, .18)
			_gust(.012, .062, .082, .72)
			_scatter(.01, .33, 12, .3, "stone")
		"hos_burst":
			_blow(0, 52, .1)
			_air(0, .0008, .032, 250, 6900, .82)
			_air(.012, .03, .14, 70, 900, .5)
			_scatter(.01, .72, 30, .42, "stone")
			_scatter(.02, .44, 14, .24, "wet")
			_scatter(.02, .5, 9, .2, "ice")
		"hos_recall":
			_scatter(0, 1.35, 66, .42, "stone")
			_scatter(.04, 1.1, 24, .22, "ice")
			_air(0, .001, .42, 120, 2300, .62)
			_air(0, .001, .3, 40, 260, .5)
			_backward()
		"hos_knit":
			_blow(0, 92, .038, .72)
			_air(0, .0004, .008, 760, 8800, .82)
			_plate(.008, 251, .05, .2)
			_scatter(.01, .3, 8, .2, "stone")
		"hos_topple":
			# It leans, and the bars in it go one after another.
			_air(0, 1.55, .2, 34, 250, .95)
			for i in 44:
				var u := i / 44.0
				var t := 1.75 * pow(u, .78)
				_mode(t, _rng.randf_range(54, 96), .055, .24 + .16 * u, .3)
				_air(t, .001, .02, 260, 3100, .12 + .2 * u)
			for at: float in [.18, .52, .8, 1.02]:
				_plate(at, _rng.randf_range(118, 200), .1, .26)
				_air(at, .0005, .014, 500, 8000, .5)
			_gust(1.0, .85, .09, .72)
			_scatter(.3, 1.6, 40, .24, "stone")
		"hos_slam":
			_blow(0, 33, .3, 1.1)
			_blow(.058, 47, .2, .8)
			_air(0, .001, .062, 190, 6700, 1.0)
			_air(.02, .045, .5, 38, 620, .92)
			_scatter(.03, 2.1, 90, .42, "stone")
			_scatter(.05, 1.0, 40, .28, "wet")
			_scatter(.05, 1.3, 34, .22, "ice")

		# The sky, frozen. Ice under strain sings down from high to low,
		# as a lake does, since the high notes run through it faster.
		"sky_creak":
			for i in 5:
				var t := .02 + i * .27 + _rng.randf_range(-.02, .09)
				_mode(t, _rng.randf_range(170, 330), .15, .34 - .04 * i, _rng.randf_range(3.2, 5.4))
				_air(t, .0006, .011, 1600, 9000, .3)
			_air(0, .7, .32, 40, 210, .4)
			_scatter(0, 1.5, 20, .15, "ice")
		"sky_shut":
			_air(0, .0006, .034, 620, 9900, 1.0)
			for i in 6:
				_mode(.01 + i * .055, 420 - 38 * i, .23, .36, 4.6 - .4 * i)
			_blow(.05, 37, .42)
			_air(.04, .05, .62, 36, 330, .8)
			_scatter(.01, 2.0, 64, .3, "ice")
		"sky_crack":
			_air(0, .0004, .02, 900, 11200, 1.1)
			_blow(.01, 50, .13, .92)
			for at: float in [0.0, .11, .33, .5, .63, .72, .79]:
				_mode(at, _rng.randf_range(260, 560), .17, .42, _rng.randf_range(3.0, 4.6))
				_air(at, .0004, .015, 1100, 10500, .72)
			_air(.03, .8, .06, 60, 700, .52)
			_scatter(.02, 1.15, 70, .4, "ice")
		"sky_fall":
			_air(0, 1.03, .02, 42, 760, 1.0)
			_air(.12, .93, .02, 620, 6300, .46)
			_air(.4, .66, .018, 3000, 10500, .16)
		"sky_land":
			_blow(0, 30, .4, 1.15)
			_blow(.05, 41, .28, .9)
			_air(0, .0008, .085, 230, 9700, 1.1)
			_air(.02, .05, .62, 36, 540, 1.0)
			for i in 5:
				_mode(.02 + i * .07, 480 - 50 * i, .2, .22, 3.4)
			_scatter(.01, 2.6, 150, .52, "ice")
			_scatter(0, 1.0, 26, .4, "stone")
		"air_out":
			_air(0, .92, .03, 48, 1200, .95)
			_air(.1, .84, .024, 1000, 9200, .42)
		"air_in":
			_air(0, 4.9, .7, 46, 420, .8)
			_air(1.1, 4.3, .55, 360, 3100, .26)

func _finish(db: float, loop: bool) -> AudioStreamWAV:
	var n := _a.size()
	if loop:
		var overlap := roundi(.16 * RATE)
		n -= overlap
		# Play through the join. Frame zero follows frame n-1 of the
		# same continuous noise, then blends back to the original head.
		for i in overlap:
			var angle := PI * .5 * i / overlap
			_a[i] = _a[n+i]*cos(angle) + _a[i]*sin(angle)
	else:
		var tail := roundi(.017 * RATE)
		for i in tail:
			_a[n-1-i] *= smoothstep(0.0, tail, i)
	var power := 0.0
	var loud := 0.0
	const WINDOW := RATE / 10
	for i in n:
		power += _a[i] * _a[i]
		if i >= WINDOW:
			power -= _a[i-WINDOW] * _a[i-WINDOW]
		loud = maxf(loud, power)
	assert(loud > 0.0)
	var gain := db_to_linear(db) / sqrt(maxf(loud / WINDOW, .000001))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var x := _a[i] * gain
		# Leave the decay and body alone. Round off only the front edge.
		if absf(x) > .62:
			x = signf(x) * (.62 + .27 * tanh((absf(x) - .62) / .27))
		data.encode_s16(i * 2, roundi(x * 32767.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	sound.data = data
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = n
	return sound
