extends RefCounted
# Short, seeded contact sounds. The Sfx warm thread owns synthesis and caching.
# Each step has a heel, a delayed roll onto the toe and a loose surface layer.
const Surfaces = preload("res://scripts/surfaces.gd")
const Build = preload("res://scripts/build.gd")
const RATE := 24000
const BEDS := ["trees", "surf", "vault", "works", "draft", "hollow", "marsh", "slum"]
const RINGS := {
	"stone": [294, 659, 1143, 2354], "wood": [156, 266, 478, 912],
	"steel": [232, 538, 1247, 2491, 4021], "glass": [864, 1490, 2646, 3923, 5417],
}

static func names() -> Array:
	var all := []
	for kind: String in Surfaces.TYPES:
		for i in 4:
			all.append("env_step_%s_%d" % [kind, i])
		all.append("env_land_" + kind)
		for i in 3:
			all.append("env_hit_%s_%d" % [kind, i])
	for bed: String in BEDS:
		all.append("env_loop_" + bed)
	return all

static func make(key: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var parts := key.split("_")
	if parts[1] == "loop":
		return _bed(parts[2], rng)
	var hit := parts[1] == "hit"
	var land := parts[1] == "land"
	var kind := parts[2]
	var a := PackedFloat32Array()
	var long_tail := kind in ["glass", "steel", "water"]
	a.resize(int(RATE * (0.55 if long_tail else (0.38 if land or hit else 0.27))))
	var pitch := rng.randf_range(0.89, 1.12)
	var toe := rng.randf_range(0.048, 0.087)
	var solid := RINGS.has(kind)
	if hit:
		_noise(a, rng, 0.0, 0.010, 1.25, 0.94 if solid else 0.5, 0.13)
		_tone(a, 0.0, 0.024, 225.0 * pitch, 0.44, -0.57)
	else:
		# A short downward pitch sweep under the sole, even on powder.
		var weight := 1.28 if land else 0.72
		var base := (94.0 if land else 120.0) * pitch
		for t: float in [0.0, toe]:
			_tone(a, t, 0.036 if land else 0.023, base, weight, -0.58)
			_noise(a, rng, t, 0.017, weight, 0.58 if solid else 0.22, 0.04)
			weight *= 0.64
			base *= 1.21
		if land:
			_noise(a, rng, 0.023, 0.057, 1.0, 0.26, 0.013)
			_tone(a, 0.016, 0.064, 69.0, 0.56, -0.24)
	if solid:
		var decay := 0.021
		match kind:
			"wood": decay = 0.036
			"steel": decay = 0.108 if hit else 0.076
			"glass": decay = 0.084
		var amp := 0.36 if hit else 0.18
		for hz: int in RINGS[kind]:
			_tone(a, 0.0, decay, hz * pitch, amp)
			if not hit:
				_tone(a, toe, decay * 0.8, hz * pitch * 1.014, amp * 0.43)
			decay *= 0.91
			amp *= 0.79 if not hit else 0.91
		if kind == "wood":
			# A timber flexes after the load. Fractures are much shorter.
			_tone(a, toe * 0.66, 0.023 if hit else 0.048, 398.0 * pitch, 0.13, 0.29)
	match kind:
		"water", "mud":
			var water := kind == "water"
			_noise(a, rng, 0.003, 0.074, 1.1, 0.7 if water else 0.29, 0.15, 0.012)
			for i in (17 if water else 9):
				var delay := rng.randf_range(0.013, 0.24 if water else 0.145)
				var hz := rng.randf_range(550.0, 2350.0) * (1.0 if water else 0.48)
				_tone(a, delay, rng.randf_range(0.004, 0.014), hz, 0.21, 0.65)
				_noise(a, rng, delay, 0.006, 0.32, 0.7, 0.18)
		"glass":
			for i in (13 if hit else 5):
				_tone(a, rng.randf_range(0.014, 0.23), rng.randf_range(0.012, 0.048),
						rng.randf_range(1880, 5560), 0.1 if hit else 0.048)
		_:
			var grain := 0.88
			var count := 10
			match kind:
				"snow":
					count = 55
					_noise(a, rng, 0.012, 0.067, 0.8, 0.77, 0.38, 0.032)
				"sand":
					count = 37
					grain = 0.59
					_noise(a, rng, 0.014, 0.054, 0.92, 0.64, 0.13, 0.026)
				"earth":
					count = 23
					grain = 0.4
					_noise(a, rng, 0.012, 0.044, 0.76, 0.34, 0.06, 0.016)
				"wood": grain = 0.61
				"steel": count = 4
			for i in count:
				var t := rng.randf_range(0.005, 0.17 if hit or land else 0.124)
				var grit := rng.randf_range(0.13, 0.42) * (1.2 if hit else 0.78)
				_noise(a, rng, t, rng.randf_range(0.001, 0.008), grit, grain, 0.16)
				if kind == "snow" or (hit and solid):
					_tone(a, t, 0.004, rng.randf_range(630, 2970), grit * 0.48, -0.28)
	return _encode(a, -14.6 if hit else (-11.0 if land else -16.0), RATE, false)

# Exponentially damped mode with a fast bend and a click-free attack.
static func _tone(a: PackedFloat32Array, offset: float, tau: float, hz: float, level: float, bend := 0.0, rate := RATE) -> void:
	var start := int(offset * rate)
	var phase := 0.0
	var step := TAU * hz / rate
	var length := minf(tau * 6.0, float(a.size() - start) / rate)
	for i in int(length * rate):
		var t := float(i) / rate
		phase += step * (1.0 + bend * (1.0 - exp(-t * 82.0)))
		a[start + i] += sin(phase) * level * minf(1.0, t * 1400.0) * exp(-t / tau)

static func _noise(a: PackedFloat32Array, rng: RandomNumberGenerator, offset: float, tau: float, level: float, high: float, low: float, attack := 0.0006, rate := RATE) -> void:
	var start := int(offset * rate)
	var lp := 0.0
	var base := 0.0
	for i in mini(a.size() - start, int(tau * 6.0 * rate)):
		var t := float(i) / rate
		lp += high * (rng.randf_range(-1.0, 1.0) - lp)
		base += low * (lp - base)
		a[start + i] += (lp - base) * level * minf(1.0, t / attack) * exp(-t / tau)

# Wind pressure, filtered high detail and slow, independent swells. The overlap
# folds the tail into the head so even a low motor hum loops without a click.
static func _bed(kind: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	const HZ := 16000
	var a := PackedFloat32Array()
	var length := int(HZ * rng.randf_range(8.8, 11.7))
	var seam := int(HZ * 0.76)
	a.resize(length + seam)
	var bass := 0.0
	var dc := 0.0
	var air := 0.0
	var high := 0.0
	var swell := 0.0
	var breath := 0.0
	for i in a.size():
		var t := float(i) / HZ
		if i % 400 == 0:
			swell = rng.randf_range(0.0, 1.0)
		breath += 0.00035 * (swell - breath)
		var x := rng.randf_range(-1.0, 1.0)
		bass += 0.039 * (x - bass)
		dc += 0.016 * (bass - dc)
		air += 0.19 * (x - air)
		high += 0.62 * (x - high)
		var gust := 0.57 + 0.23 * sin(1.35 * t) + 0.19 * sin(2.27 * t + 1.0)
		var v := (bass - dc) * (0.66 + 0.42 * gust)
		match kind:
			"trees":
				v += (high - air) * 0.32 * gust * breath + (air - bass) * 0.19 * gust
			"surf":
				var wash := pow(0.5 + 0.5 * sin(1.45 * t + 0.3 * sin(2.5 * t)), 2.0)
				v = v * (0.65 + wash) + (air - bass) * (0.07 + 0.34 * wash) + (high - air) * 0.09 * wash
			"marsh":
				v += (air - bass) * 0.15 * breath + sin(t * TAU * 3410.0) * 0.004 * gust * (1.0 + sin(93.0 * t))
			"works":
				v += 0.038 * sin(TAU * 58.0 * t) + (0.024 + 0.012 * sin(1.6 * t)) * sin(TAU * 116.6 * t)
				v += (air - bass) * (0.13 + 0.045 * sin(18.5 * t)) + 0.012 * sin(231.0 * TAU * t)
			"vault":
				v += (air - bass) * 0.06 + 0.016 * gust * (sin(83.0 * TAU * t) + sin(124.1 * TAU * t))
			"draft":
				v += (air - bass) * 0.23 * gust + 0.012 * gust * sin(253.0 * TAU * t + sin(t * 3.0) * 6.0)
			"slum":
				# somebody's generator two ways off, and the wind getting in under loose iron
				var chug := fposmod(t * 11.6, 1.0)
				v += (air - bass) * (0.14 * gust + 0.09 * exp(-chug * 7.0)) + 0.055 * exp(-chug * 5.0) * sin(TAU * 71.0 * chug / 11.6) + 0.009 * sin(TAU * 99.6 * t)
			"hollow":
				v += (air - bass) * 0.11 + 0.018 * sin(112.0 * TAU * t) * breath
		a[i] = v
	if kind in ["hollow", "marsh"]:
		for i in 6:
			var t := rng.randf_range(0.6, 9.0)
			var hz := rng.randf_range(640.0, 1700.0)
			for tap in 4:
				var gain := 0.33 * pow(0.52, tap)
				_tone(a, t, 0.024, hz, gain, 0.44, HZ)
				_noise(a, rng, t, 0.013, gain, 0.78, 0.28, 0.002, HZ)
				t += 0.074
	if kind in ["works", "vault", "trees"]:
		for i in 5:
			var t := rng.randf_range(0.6, 8.6)
			if kind == "trees":
				_noise(a, rng, t, 0.24, 0.14, 0.85, 0.45, 0.1, HZ)
			else:
				_tone(a, t, 0.21, rng.randf_range(260, 495), 0.036, -0.012, HZ)
				_noise(a, rng, t, 0.11, 0.18, 0.38, 0.12, 0.006, HZ)
	if kind == "slum":
		# a sheet lifting on its nails and coming down
		for i in 5:
			var t := rng.randf_range(0.6, 8.0)
			var hz := rng.randf_range(210.0, 420.0)
			for tap in rng.randi_range(2, 5):
				var gain := rng.randf_range(0.05, 0.11)
				_tone(a, t, 0.05, hz, gain, 0.2, HZ)
				_tone(a, t, 0.03, hz * 2.73, gain * 0.6, 0.1, HZ)
				_noise(a, rng, t, 0.03, gain * 1.6, 0.7, 0.2, 0.003, HZ)
				t += rng.randf_range(0.07, 0.19)
	for i in seam:
		var k := float(i) * PI * 0.5 / seam
		a[i] = a[length + i] * cos(k) + a[i] * sin(k)
	a.resize(length)
	return _encode(a, -21.0, HZ, true)

static func _encode(a: PackedFloat32Array, db: float, rate: int, loop: bool) -> AudioStreamWAV:
	# Measure the loudest 50 ms for contacts, the full bed for ambiences.
	var window := a.size() if loop else int(0.05 * rate)
	var energy := 0.0
	var peak := 0.0
	for i in a.size():
		energy += a[i] * a[i]
		if i >= window:
			energy -= a[i - window] * a[i - window]
		peak = maxf(peak, energy)
	var gain := db_to_linear(db) / sqrt(maxf(peak / window, 0.0000001))
	var bytes := PackedByteArray()
	bytes.resize(a.size() * 2)
	for i in a.size():
		var v := a[i] * gain
		if not loop:
			v *= minf(1.0, float(a.size() - 1 - i) / (rate * 0.012))
		if absf(v) > 0.72:
			v = signf(v) * (0.72 + 0.26 * tanh((absf(v) - 0.72) / 0.26))
		bytes.encode_s16(i * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	Build.props(wav, {format = AudioStreamWAV.FORMAT_16_BITS, mix_rate = rate, data = bytes})
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = a.size()
	return wav
