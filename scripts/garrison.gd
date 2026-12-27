extends RefCounted
# Dress the specialist bodies in the builder's rest space. Each piece goes into
# the same skinned surfaces and generated LODs as the underlying coat or plate.
# The body and head caches have different keys. Keep head details by number.
static func dress(b, look: Dictionary) -> void:
	var kind: String = look.get("kind", "")
	var elite: bool = look.get("elite", false)
	if kind == "rifle" and not elite:
		return
	if kind == "daybreak":
		if look.get("subop", false):
			_envoy(b)
		return
	if kind == "brute" or elite:
		_iron(b, kind == "brute", elite, look.get("kit", 0) == 2)
		return
	var C := {b.CHEST: 1.0}
	for s: float in [-1.0, 1.0]:
		var arm: int = b.UARM_R if s > 0 else b.UARM_L
		var U := {arm: 1.0}
		b.body(arm)
		if kind != "runner":
			b.rbox("web", Vector3(0.038, 0.112, 0.093), Vector3(s * 0.253, 1.34, 0), Vector3(0, 0, -s * 4), 3.4, U)
			b.rbox("strap", Vector3(0.04, 0.029, 0.098), Vector3(s * 0.256, 1.383, 0), Vector3.ZERO, 4.0, U)
			b._line_mark(Vector3(s * 0.274, 1.337, 0), Vector3.BACK, Vector3.RIGHT * s, U)
		var th: int = b.THIGH_R if s > 0 else b.THIGH_L
		b.body(th)
		b._binding("web", [Vector3(s * 0.154, 0.894, -0.075), Vector3(s * 0.152, 0.81, -0.085),
			Vector3(s * 0.144, 0.695, -0.084), Vector3(s * 0.133, 0.576, -0.075)], 0.009, Vector3.FORWARD, {th: 1.0})
		b.body(b.CHEST)
		b._binding("web", [Vector3(s * 0.134, 1.27, -0.169), Vector3(s * 0.128, 1.43, -0.17),
			Vector3(s * 0.121, 1.492, -0.108), Vector3(s * 0.115, 1.505, 0.031), Vector3(s * 0.12, 1.454, 0.155)], 0.043, Vector3.FORWARD, C, 0.008)
		b.rbox("metal", Vector3(0.047, 0.045, 0.014), Vector3(s * 0.128, 1.39, -0.181), Vector3.ZERO, 4.0, C)
		b.rbox("strap", Vector3(0.032, 0.029, 0.011), Vector3(s * 0.128, 1.39, -0.189), Vector3.ZERO, 4.0, C)
	match kind:
		"runner": _courier(b, C)
		"sniper": _scrim(b, C, false)
		"artillery": _apron(b, C)
		"signalman": _radio(b, C)
		"warden": _watch(b, C)

static func _courier(b, C: Dictionary) -> void:
	# Each row bleeds a little more weight from neck to vest, letting the
	# cloth twist when the head turns without opening a gap at the collar.
	const SIDES := 28
	const CUT := [[1577, 65, 70], [1580, 88, 89], [1571, 98, 97], [1556, 100, 99],
		[1552, 94, 93], [1548, 106, 106], [1535, 115, 111], [1524, 111, 108],
		[1518, 126, 116], [1502, 137, 122], [1484, 140, 126], [1472, 126, 110]]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var per := []
	for row: Array in CUT:
		var neck := smoothstep(1490.0, 1580.0, row[0]) * 0.84
		var bw: Array = b._bw({b.NECK: neck, b.CHEST: 1.0 - neck})
		for j in SIDES + 1:
			var a := TAU * j / SIDES - PI
			var bias := 8.0 * sin(a * 2 + 0.03 * row[0]) + 6.0 * sin(a)
			var fold := 3.5 * sin(5.0 * a + row[0] * 0.065)
			var p := Vector3(-sin(a) * (row[1] + fold), row[0] + bias, -cos(a) * (row[2] + fold)) * 0.001
			v.append(p)
			uv.append(Vector2(a * 0.107, p.y))
			per.append(bw)
	b._closed_rows("sash", v, uv, SIDES, per)
	# The short tails fan over the back of the vest as he runs.
	for s: float in [-1.0, 1.0]:
		var end := Vector3(0.067 + s * 0.071, 1.06 + 0.06 * s, 0.212)
		var tail: int = b.flex_start("sash")
		b.tube("sash", [Vector3(0, 1.522, 0.075), Vector3(0.025 + s * 0.036, 1.422, 0.18),
			Vector3(0.052 + s * 0.053, 1.25, 0.216), end, end + Vector3(0.03, -0.049, 0.013)],
			[Vector2(0.036, 0.01), Vector2(0.033, 0.008), Vector2(0.026, 0.006), Vector2(0.025, 0.005), Vector2(0.003, 0.003)],
			Vector3.BACK, [C, C, {b.CHEST: 0.75, b.SPINE: 0.25}, {b.SPINE: 1.0}, {b.SPINE: 0.45, b.PELVIS: 0.55}], 3.0, true, true, 6)
		b.flex_end("sash", tail, 2, 1.44, end.y - 1.49)
		var f: int = b.FARM_R if s > 0 else b.FARM_L
		for i in 3:
			b.band("sash" if i == 1 else "web", Vector3(s * 0.195, 1.021 + i * 0.031, 0.004),
				Vector3(s * (i - 1) * 0.23, 1, 0), Vector2(0.055 + 0.002 * i, 0.053 + 0.002 * i), 0.026, Vector3.FORWARD, {f: 1.0})
		var sh: int = b.SHIN_R if s > 0 else b.SHIN_L
		b.band("sash", Vector3(s * 0.095, 0.283, 0.008), Vector3(s * 0.17, 1, 0), Vector2(0.065, 0.073), 0.025, Vector3.FORWARD, {sh: 1.0})
		b.rbox("sash", Vector3(0.026, 0.115, 0.009), Vector3(s * 0.107, 1.314, -0.17), Vector3(0, 0, -s * 8), 4.0, C)


static func _watch(b, C: Dictionary) -> void:
	for s: float in [-1.0, 1.0]:
		b.rbox("helm", Vector3(0.108, 0.18, 0.028), Vector3(s * 0.069, 1.296, 0.257), Vector3(4, 0, 0), 3.0, C)
		for j in 4:
			b.rbox("strap", Vector3(0.081, 0.013, 0.017), Vector3(s * 0.069, 1.24 + j * 0.033, 0.268 + j * 0.002), Vector3(12, 0, 0), 4.0, C)
		b.rbox("tape", Vector3(0.103, 0.024, 0.012), Vector3(s * 0.07, 1.409, 0.255), Vector3(0, 0, -s * 14), 4.0, C)
		var sh: int = b.SHIN_R if s > 0 else b.SHIN_L
		b.rbox("helm", Vector3(0.127, 0.221, 0.051), Vector3(s * 0.095, 0.352, -0.064), Vector3(-4, 0, 0), 3.1, {sh: 1.0})
		b.rbox("tape", Vector3(0.107, 0.017, 0.011), Vector3(s * 0.095, 0.4, -0.092), Vector3(-4, 0, 0), 5.0, {sh: 1.0})
	b.band("helm", Vector3(0, 1.511, 0), Vector3(0, 1, -0.13), Vector2(0.161, 0.147), 0.089, Vector3.FORWARD, C, 2.8)

static func _radio(b, C: Dictionary) -> void:
	# Woven cross belt, signal tabs, a panel of louvres and a loop of flex.
	b._binding("web", [Vector3(-0.136, 1.479, -0.14), Vector3(-0.092, 1.384, -0.197), Vector3(0.08, 1.19, -0.197),
		Vector3(0.179, 1.105, -0.102)], 0.043, Vector3.FORWARD, C, 0.009)
	b.rbox("helm", Vector3(0.107, 0.115, 0.031), Vector3(-0.048, 1.302, 0.41), Vector3(4, 0, 0), 4.0, C)
	for i in 6:
		b.rbox("rubber", Vector3(0.088, 0.008, 0.014), Vector3(-0.048, 1.261 + i * 0.016, 0.422 + i * 0.001), Vector3(16, 0, 0), 5.0, C)
	for s: float in [-1.0, 1.0]:
		b._binding("rubber", [Vector3(s * 0.114, 1.504, 0.356), Vector3(s * 0.181, 1.541, 0.263),
			Vector3(s * 0.215, 1.396, 0.195), Vector3(s * 0.214, 1.137, 0.224), Vector3(s * 0.134, 1.103, 0.294)], 0.017, Vector3.RIGHT, C, 0.008)
		for i in 2:
			var u: int = b.UARM_R if s > 0 else b.UARM_L
			b.band("tape", Vector3(s * 0.195, 1.286 + i * 0.029, 0.004), Vector3.UP, Vector2(0.068, 0.067), 0.018, Vector3.FORWARD, {u: 1.0})
		b.rbox("tape", Vector3(0.061, 0.012, 0.01), Vector3(s * 0.067, 1.421, -0.181), Vector3(0, 0, s * 22), 5.0, C)
	for i in 3:
		b.rbox("metal", Vector3(0.047, 0.021, 0.012), Vector3(0.091, 1.241 + i * 0.061, 0.415 + i * 0.004), Vector3(4, 0, 0), 4.0, C)

static func _apron(b, C: Dictionary) -> void:
	var P := {b.PELVIS: 1.0}
	var edge := {b.PELVIS: 0.5, b.THIGH_R: 0.25, b.THIGH_L: 0.25}
	for s: float in [-1.0, 1.0]:
		b.tube("strap", [Vector3(s * 0.142, 1.43, -0.198), Vector3(s * 0.18, 1.302, -0.222),
			Vector3(s * 0.191, 1.119, -0.217), Vector3(s * 0.204, 0.969, -0.188), Vector3(s * 0.219, 0.753, -0.191)],
			[Vector2(0.011, 0.007), Vector2(0.012, 0.008), Vector2(0.012, 0.008), Vector2(0.012, 0.008), Vector2(0.012, 0.008)],
			Vector3.FORWARD, [C, {b.CHEST: 0.6, b.SPINE: 0.4}, {b.SPINE: 0.5, b.PELVIS: 0.5}, P, edge], 3.0, true, true, 6)
		b.rbox("apron", Vector3(0.174, 0.121, 0.029), Vector3(s * 0.096, 0.911, -0.201), Vector3(3, 0, 0), 5.0, P)
		b.rbox("strap", Vector3(0.174, 0.031, 0.01), Vector3(s * 0.096, 0.956, -0.216), Vector3(3, 0, 0), 5.0, P)
		for x in [0.03, 0.16]:
			b.ball("metal", 0.009, Vector3(s * x, 0.956, -0.221), P)
		var f: int = b.FARM_R if s > 0 else b.FARM_L
		b.tube("apron", [Vector3(s * 0.195, 0.98, 0.003), Vector3(s * 0.195, 1.04, 0.006), Vector3(s * 0.195, 1.105, 0.01)],
			[Vector2(0.061, 0.059), Vector2(0.07, 0.069), Vector2(0.075, 0.074)], Vector3.FORWARD,
			[{f: 1.0}, {f: 1.0}, {f: 0.9, f - 1: 0.1}], 2.3, true, true)
		b.band("strap", Vector3(s * 0.195, 1.094, 0.01), Vector3.UP, Vector2(0.075, 0.074), 0.023, Vector3.FORWARD, {f: 0.9, f - 1: 0.1})
	for i in 7:
		b.rbox("mark", Vector3(0.029, 0.051, 0.008), Vector3((i - 3) * 0.056, 0.794, -0.201), Vector3(0, 0, -33), 5.0, edge)
	b.rbox("strap", Vector3(0.431, 0.018, 0.016), Vector3(0, 0.756, -0.198), Vector3.ZERO, 5.0, edge)

# Leaf-shaped folded strips over the existing long cape. A repeatable mix of
# warp, shadow and bleached jute breaks up its edge without alpha cards.
static func _scrim(b, w: Dictionary, hood: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 398 if hood else 142
	for i in (36 if hood else 96):
		var a := rng.randf_range(-2.39, 2.39) if hood else rng.randf_range(-PI, PI)
		var d := Vector3(sin(a), 0, cos(a))
		var row := 0 if hood else i%3
		var y := (1.785 if hood else 1.529 - row * 0.051) + rng.randf_range(-0.028, 0.018)
		var root := Vector3(d.x * (0.096 if hood else 0.176 + row * 0.053), y, 0.021 + d.z * (0.111 if hood else 0.127 + row * 0.047))
		var lean := d * rng.randf_range(0.034, 0.073) + Vector3(d.z, 0, -d.x) * rng.randf_range(-0.045, 0.045)
		var drop := Vector3.DOWN * rng.randf_range(0.067, 0.132) * (1.0 if hood else 1.57)
		var width := rng.randf_range(0.012, 0.026)
		b.tube(["cover", "ghillie", "cloth", "web"][rng.randi_range(0, 3)], [root, root + lean * 0.77 + drop * 0.15, root + lean + drop * 0.64, root + lean * 1.12 + drop],
			[Vector2(width * 0.5, 0.004), Vector2(width, 0.005), Vector2(width * 0.69, 0.003), Vector2(0.001, 0.001)], d, [w, w, w, w], 2.3, true, true, 5, 1)

static func _iron(b, brute: bool, elite: bool, drum: bool) -> void:
	var C := {b.CHEST: 1.0}
	var shell := "gear" if brute else "armour"
	var edge := "metal" if elite else "tape"
	var z := -0.215 if brute else -0.198
	var x := 0.161 if brute else 0.134
	b.body(b.CHEST)
	for s: float in [-1.0, 1.0]:
		# Rolled edges, inset fasteners and a separate overlapping skirt.
		b._binding(edge, [Vector3(s * 0.048, 1.482, z + 0.022), Vector3(s * x, 1.439, z),
			Vector3(s * (x + 0.009), 1.275, z + 0.005), Vector3(s * 0.083, 1.214, z + 0.009)], 0.012, Vector3.FORWARD, C, 0.005)
		for h: float in [1.425, 1.298]:
			b.cyl("metal", 0.012, 0.009, 0.014, Vector3(s * (x - 0.024), h, z), Vector3(90, 0, 0), C, 8)
		for i in 3:
			var low := {b.SPINE: 1.0} if i < 2 else {b.SPINE: 0.6, b.CHEST: 0.4}
			b.rbox(shell, Vector3(x + 0.013, 0.057, 0.043), Vector3(s * x * 0.5, 1.043 + i * 0.06, z + 0.052 - i * 0.013), Vector3(-13, -9 * s, 6 * s), 3.3, low)
		if not drum:
			var back := 0.324 if brute else 0.263
			b._binding("web", [Vector3(s * x, 1.475, 0.131), Vector3(s * (x - 0.033), 1.411, back),
				Vector3(s * (x - 0.033), 1.147, back - 0.008), Vector3(s * 0.093, 1.077, 0.132)], 0.034, Vector3.BACK, C, 0.01)
			b.rbox(edge, Vector3(0.046, 0.032, 0.019), Vector3(s * (x - 0.033), 1.35, back + 0.009), Vector3.ZERO, 4.0, C)
		var a: int = b.UARM_R if s > 0 else b.UARM_L
		var U := {a: 0.85, b.CHEST: 0.15} if brute else {a: 1.0}
		var ax := s * (0.263 if brute else 0.226)
		b.rbox(shell, Vector3(0.188, 0.178, 0.247) if brute else Vector3(0.15, 0.118, 0.2),
			Vector3(ax + s * 0.019, 1.392, 0), Vector3(0, 0, -s * 17), 3.1, U, false, 12, 6)
		for i in 2:
			b.rbox(edge, Vector3(0.161 if brute else 0.149, 0.012, 0.016),
				Vector3(ax, 1.436 + i * 0.037, -0.129 if brute else -0.112), Vector3(0, 0, -s * 15), 5.0, U)
		var shin: int = b.SHIN_R if s > 0 else b.SHIN_L
		var S := {shin: 1.0}
		var lx := s * (0.12 if brute else 0.095)
		for i in 3:
			b.rbox(shell, Vector3(0.124 if brute else 0.101, 0.07, 0.022),
				Vector3(lx, 0.29 + 0.061 * i, (-0.11 if brute else -0.085) - i * 0.004), Vector3(-13, 0, 0), 3.0, S)
		b.rbox(edge, Vector3(0.015, 0.191, 0.013), Vector3(lx, 0.354, -0.126 if brute else -0.101), Vector3(-4, 0, 0), 3.0, S)
		var th := {shin - 1: 1.0}
		for i in 2:
			b.band("strap", Vector3(lx, 0.652 + i * 0.146, 0), Vector3(s * 0.08, 1, 0),
				Vector2(0.12, 0.128) if brute else Vector2(0.092, 0.098), 0.027, Vector3.FORWARD, th)
			b.rbox(edge, Vector3(0.062, 0.012, 0.013), Vector3(lx + s * 0.016, 0.713 + i * 0.034, -0.148 if brute else -0.107), Vector3(0, -s * 12, s * 17), 4.0, th)
		if brute:
			b.band("web", Vector3(lx, 0.172, 0.006), Vector3.UP, Vector2(0.091, 0.098), 0.06, Vector3.FORWARD, {shin: 0.46, shin + 1: 0.54})
			b.rbox("metal", Vector3(0.132, 0.021, 0.021), Vector3(lx, 0.072, -0.24), Vector3.ZERO, 4.0, {shin + 1: 1.0})
			for i in 3:
				b.rbox("strap", Vector3(0.113, 0.026, 0.02), Vector3(lx, 0.125 + i * 0.032, -0.101 + i * 0.005), Vector3(8, 0, s * 9), 4.0, {shin: 0.4, shin + 1: 0.6})
	if brute and not elite:
		for i in 4:
			b.rbox("rubber", Vector3(0.123, 0.014, 0.018), Vector3(0, 1.286 + i * 0.03, -0.214), Vector3(-13, 0, 0), 4.0, C)

# SubOperatives keep the unbroken white/blue visor. The articulated gorget,
# harness and spine only belong to their body key, never to the player's.
static func _envoy(b) -> void:
	b.body(b.CHEST)
	var C := {b.CHEST: 1.0}
	for i in 3:
		b.band("plate" if i != 1 else "gun", Vector3(0, 1.482 + i * 0.034, 0.009), Vector3(0, 1, -0.19),
			Vector2(0.159 - i * 0.013, 0.146 - i * 0.012), 0.046, Vector3.FORWARD, C, 2.6)
	for i in 7:
		var w := C if i > 3 else {b.SPINE: 1.0}
		b.rbox("gun", Vector3(0.071, 0.06, 0.05), Vector3(0, 1.081 + i * 0.056, 0.121 + 0.022 * sin(i * 0.48)), Vector3(-12, 0, 0), 3.0, w)
		b.rbox("metal", Vector3(0.039, 0.01, 0.019), Vector3(0, 1.081 + i * 0.056, 0.145 + 0.022 * sin(i * 0.48)), Vector3.ZERO, 3.0, w)
	for s: float in [-1.0, 1.0]:
		b._binding("gun", [Vector3(s * 0.051, 1.193, -0.141), Vector3(s * 0.152, 1.334, -0.151),
			Vector3(s * 0.143, 1.462, -0.131), Vector3(s * 0.122, 1.505, 0), Vector3(s * 0.148, 1.425, 0.123),
			Vector3(s * 0.142, 1.297, 0.141), Vector3(s * 0.047, 1.183, 0.143)], 0.044, Vector3.FORWARD, C, 0.012)
		for i in 3:
			b.rbox("plate", Vector3(0.124, 0.068, 0.044), Vector3(s * 0.069, 1.294 + i * 0.055, -0.159), Vector3(-8, -9 * s, 21 * s), 3.3, C)
		b.rbox("tape", Vector3(0.092, 0.011, 0.012), Vector3(s * 0.074, 1.413, -0.18), Vector3(0, -9 * s, 21 * s), 3.0, C)
		var a: int = b.UARM_R if s > 0 else b.UARM_L
		for i in 2:
			b.rbox("plate", Vector3(0.124, 0.07, 0.181), Vector3(s * (0.226 + i * 0.018), 1.449 - i * 0.043, 0),
				Vector3(0, 0, -s * (22 + 10 * i)), 3.2, {a: 1.0})
		b.band("tape", Vector3(s * 0.195, 1.315, 0), Vector3(s * 0.17, 1, 0), Vector2(0.071, 0.068), 0.013, Vector3.FORWARD, {a: 1.0})
		var sh: int = b.SHIN_R if s > 0 else b.SHIN_L
		for i in 3:
			b.rbox("gun", Vector3(0.094, 0.031, 0.017), Vector3(s * 0.095, 0.32 + i * 0.038, -0.08), Vector3(-7, 0, 14 * s), 4.0, {sh: 1.0})
		b._binding("metal", [Vector3(s * 0.12, 0.861, -0.098), Vector3(s * 0.136, 0.762, -0.102), Vector3(s * 0.105, 0.665, -0.093)], 0.009, Vector3.FORWARD, {sh - 1: 1.0})

static func head(b, hg: int) -> void:
	if hg < 3 or hg == 11:
		return
	b.body(b.HEAD)
	var H := {b.HEAD: 1.0}
	if hg == 9:
		_scrim(b, H, true)
		return
	if hg in [3, 4, 7, 12, 13]:
		var brute := hg in [4, 12, 13]
		var x := 0.135 if brute else 0.131
		for s: float in [-1.0, 1.0]:
			for j in 2:
				var radius := 0.053 if j == 0 else 0.031
				b.cyl("rubber" if j == 0 else "metal", radius, radius * 0.92, 0.018, Vector3(s * (x + j * 0.014), 1.668, 0.005), Vector3(0, 0, 90), H)
			b._binding("metal", [Vector3(s * x, 1.665, 0.019), Vector3(s * 0.102, 1.638, 0.096),
				Vector3(0, 1.625, 0.137 if not brute else 0.127)], 0.012, Vector3.BACK, H, 0.005)
		if hg in [4, 12, 7]:
			var zy := -0.201 if brute else -0.174
			for i in 5:
				b.rbox("rubber", Vector3(0.009, 0.051 - absf(i - 2) * 0.008, 0.018),
					Vector3((i - 2) * 0.022, 1.584 if brute else 1.612, zy), Vector3(-5, 0, (2 - i) * 6), 3.0, H)
	elif hg == 8:
		b.band("mark", Vector3(0, 1.768, 0), Vector3(0, 1, 0.06), Vector2(0.118, 0.131), 0.012, Vector3.FORWARD, H, 2.3)

	elif hg == 5:
		b.band("tape", Vector3(0, 1.765, 0.004), Vector3(0, 1, 0.12), Vector2(0.098, 0.114), 0.009, Vector3.FORWARD, H, 2.4)
		b.rbox("tape", Vector3(0.024, 0.024, 0.009), Vector3(0, 1.753, -0.12), Vector3(0, 0, 45), 4.0, H)
		for s: float in [-1.0, 1.0]:
			b.cyl("rubber", 0.039, 0.042, 0.029, Vector3(s * 0.089, 1.666, 0.01), Vector3(0, 0, 90), H)
			b.cyl("helm", 0.026, 0.029, 0.019, Vector3(s * 0.106, 1.666, 0.01), Vector3(0, 0, 90), H)
	else:
		for s: float in [-1.0, 1.0]:
			b.rbox("sash", Vector3(0.014, 0.024, 0.077), Vector3(s * 0.113, 1.74, 0.025), Vector3(2, 0, 0), 4.0, H)
			b._binding("strap", [Vector3(s * 0.093, 1.672, 0.015), Vector3(s * 0.073, 1.605, -0.039),
				Vector3(s * 0.028, 1.581, -0.086)], 0.018, Vector3.RIGHT, H, 0.006)

# One shared, skinned overlay per frame size and condition. Sentries keep
# their random line kits. The dead keep their original heads and hit tints.
static var _layers := {}

static func layer(b, state: String, heavy: bool) -> ArrayMesh:
	var key := state + ("_heavy" if heavy else "")
	if _layers.has(key):
		return _layers[key]
	var C := {b.CHEST: 1.0}
	b.body(b.CHEST)
	if state == "infested":
		# Black, like the uniform beneath. Only the eyes should give off light.
		for i in 9:
			var s := 1.0 if i % 3 == 0 else -1.0
			var x := (0.19 if heavy else 0.147) * s
			var z := 0.167 - 0.031 * i
			var root := Vector3(x, 1.42, z)
			var end := root + Vector3(s * (0.15 + 0.035 * sin(i * 1.3)), 0.244 + 0.087 * cos(i * 2.0), 0.107)
			b.tube("layer", [root, root + Vector3(s * 0.06, 0.123, 0.02), end, end + Vector3(-s * 0.017, 0.06, 0.055)],
				[Vector2(0.043, 0.03), Vector2(0.036, 0.025), Vector2(0.015, 0.009), Vector2(0.002, 0.002)],
				Vector3.BACK, [C, C, C, C], 2.1, true, true, 6)
	else:
		var duty := state == "sentry"
		var width := 0.29 if heavy else 0.238
		var depth := 0.2 if heavy else 0.166
		b.tube("layer", [Vector3(0, 1.476, 0.007), Vector3(0, 1.53, 0.004), Vector3(0, 1.592, 0.015)],
			[Vector2(width, depth), Vector2(width * 0.76, depth * 0.93), Vector2(0.131, 0.119)],
			Vector3.FORWARD, [C, C, {b.CHEST: 0.73, b.NECK: 0.27}], 2.4, true, false, 16)
		for s: float in [-1.0, 1.0]:
			var u: int = b.UARM_R if s > 0 else b.UARM_L
			var U := {u: 1.0}
			var arm := Vector3(s * (0.25 if heavy else 0.198), 1.34, 0)
			if duty:
				var joint := {b.CHEST: 0.37, u: 0.63}
				b.tube("layer", [arm + Vector3(-s * 0.036, 0.171, 0), arm + Vector3(s * 0.008, 0.128, 0),
					arm + Vector3(s * 0.021, 0.059, 0)], [Vector2(0.078, 0.082), Vector2(0.094, 0.096), Vector2(0.092, 0.103)],
					Vector3.FORWARD, [C, joint, U], 2.65, true, true, 12)
				for j in 2:
					b.rbox("layer", Vector3(0.087, 0.017, 0.009), Vector3(s * 0.073, 1.45 - 0.029 * j, -0.178), Vector3(0, 0, -s * 14), 4.0, C)
			else:
				# Ragged streamers bend from the mantle onto the upper arms.
				for j in 6:
					var a := j * 0.6
					var root := Vector3(s * (width - 0.053), 1.505, 0.079 * cos(a))
					var hem := arm + Vector3(s * (0.092 * sin(a) + (0.062 if heavy else 0.027)), 0, cos(a) * 0.108)
					b.tube("layer", [root, hem + Vector3(0, 0.134, 0), hem, hem + Vector3(s * 0.011, -0.117 - 0.067 * cos(j * 1.74), 0.045)],
						[Vector2(0.023, 0.018), Vector2(0.029, 0.021), Vector2(0.018, 0.012), Vector2(0.001, 0.001)],
						Vector3(s * sin(a), 0, cos(a)), [C, {b.CHEST: 0.5, u: 0.5}, U, U], 2.2, true, true, 6)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.finish()["layer"])
	_layers[key] = mesh
	return mesh
