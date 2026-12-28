extends RefCounted
# Specialist uniforms, armour, headgear and weapon fittings for Soldier.
# Sentries, Drowned and Infested share extra layers on the same skeleton.
const Line = preload("res://scripts/line_kit.gd")
const Form = preload("res://scripts/brute_kit.gd")
const F := Vector3.FORWARD
const END := Vector3(90, 0, 0)
const SIDE := Vector3(0, 0, 90)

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
	if kind == "brute":
		return # Brute kit has its own fitted plates and hardware.
	if elite:
		_iron(b)
		return
	var C := {b.CHEST: 1.0}
	for s: float in [-1.0, 1.0]:
		var arm: int = b.UARM_R if s > 0 else b.UARM_L
		var U := {arm: 1.0}
		b.body(arm)
		if kind != "runner":
			b.rbox("web", Vector3(0.038, 0.112, 0.093), Vector3(s * 0.253, 1.34, 0), Vector3(0, 0, -s * 4), 3.4, U)
			b.rbox("strap", Vector3(0.04, 0.029, 0.098), Vector3(s * 0.256, 1.383, 0), Vector3.ZERO, 4.0, U)
			if s < 0 and kind not in ["signalman", "warden"]:
				Line.stamp(b, Vector3(-0.275, 1.337, 0), Vector3.LEFT, 0.046, U, "tape")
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
	_guards(b, "gear", false)
	for s: float in [-1.0, 1.0]:
		b.rbox("helm", Vector3(0.108, 0.18, 0.028), Vector3(s * 0.069, 1.296, 0.257), Vector3(4, 0, 0), 3.0, C)
		for j in 4:
			b.rbox("strap", Vector3(0.081, 0.013, 0.017), Vector3(s * 0.069, 1.24 + j * 0.033, 0.268 + j * 0.002), Vector3(12, 0, 0), 4.0, C)
		b.rbox("tape", Vector3(0.103, 0.024, 0.012), Vector3(s * 0.07, 1.409, 0.255), Vector3(0, 0, -s * 14), 4.0, C)

static func _radio(b, C: Dictionary) -> void:
	# Folded stand collar, map case and paired spare battery cells.
	Form._shell(b, "cloth", [[1560, 77, 82, 0, -26], [1556, 89, 91, 0, -24], [1514, 109, 99, 1, -25],
		[1491, 118, 106, 1, -29]], C)
	for s: float in [-1, 1]:
		b._binding("web", [Vector3(s * 0.128, 1.41, -0.166), Vector3(s * 0.119, 1.435, -0.185),
			Vector3(s * 0.088, 1.466, -0.161), Vector3(s * 0.056, 1.502, -0.099)], 0.03, F, C, 0.006)
		var pt := Vector3(s * 0.165, 1.163, -0.122)
		b.rbox("web", Vector3(0.077, 0.161, 0.086), pt, Vector3(0, -s * 29, 0), 3.2, C)
		b.rbox("cover", Vector3(0.081, 0.064, 0.094), pt + Vector3.UP * 0.055, Vector3(0, -s * 29, 0), 3.5, C)
		Line._keeper(b, pt + Vector3(s * 0.022, 0, -0.04), Vector3(s * 0.5, 0, -0.866), C)
	var pouch := Vector3(0.069, 1.343, -0.177)
	Line._panel(b, "web", pouch, Vector2(0.122, 0.122), F, C, 0.016)
	Line._panel(b, "cover", pouch + Vector3(0, 0.03, -0.017), Vector2(0.114, 0.048), F, C, 0.006)
	Line._keeper(b, pouch + F * 0.023, F, C, 0.025)
	# Push-to-talk box and its cable under the epaulette.
	var at := Vector3(-0.081, 1.361, -0.19)
	Line._panel(b, "rubber", at, Vector2(0.063, 0.087), F, C, 0.018)
	Line._panel(b, "helm", at + F * 0.019, Vector2(0.052, 0.071), F, C, 0.006)
	for i in 4:
		Line._panel(b, "dark", at + Vector3(0, 0.019 - 0.01 * i, -0.026), Vector2(0.038, 0.005), F, C, 0.002)
	b._binding("rubber", [at + Vector3(0, 0.039, -0.011), Vector3(-0.094, 1.459, -0.166),
		Vector3(-0.114, 1.513, -0.075), Vector3(-0.145, 1.52, 0.079), Vector3(-0.125, 1.499, 0.245)], 0.012, Vector3.RIGHT, C, 0.006)
	for s: float in [-1, 1]:
		var pt := Vector3(s * 0.142, 1.277, 0.405)
		Line._panel(b, "gun", pt, Vector2(0.042, 0.219), Vector3.BACK, C, 0.014)
		for j in 2:
			b.cyl("metal", 0.012, 0.012, 0.009, pt + Vector3(0, 0.077 - j * 0.154, 0.016), END, C, 8)
	b.cyl("gun", 0.049, 0.049, 0.019, Vector3(0.009, 1.104, 0.389), END, C, 18)
	for i in 6:
		b.rbox("metal", Vector3(0.066, 0.004, 0.007), Vector3(0.009, 1.074 + 0.012 * i, 0.401), Vector3.ZERO, 4.2, C, false, 8, 4)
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
	# Folded bib and stitched edges. The lower skirt follows the thighs.
	Form._press(b, "apron", 0, [[1434, 92, -196, 9], [1406, 128, -219, 16], [1329, 137, -239, 21],
		[1262, 130, -243, 18], [1249, 119, -223, 11]], C)
	for s: float in [-1, 1]:
		b._binding("strap", [Vector3(s * 0.112, 1.42, -0.206), Vector3(s * 0.049, 1.407, -0.216),
			Vector3(0, 1.402, -0.224)], 0.009, F, C, 0.003)
		b._binding("strap", [Vector3(s * 0.167, 0.95, -0.195), Vector3(s * 0.17, 0.87, -0.197),
			Vector3(s * 0.176, 0.766, -0.2)], 0.009, F, P, 0.004)
	for i in 2:
		b._binding("strap", [Vector3(-0.19, 1.222 - 0.052 * i, 0.352), Vector3(-0.115, 1.222 - 0.052 * i, 0.378),
			Vector3(0.11, 1.222 - 0.052 * i, 0.378), Vector3(0.19, 1.222 - 0.052 * i, 0.352)], 0.025, Vector3.BACK, C, 0.006)
	# Leather suspension tabs and a tool roll at the waist.
	for s: float in [-1, 1]:
		var at := Vector3(0.116 * s, 1.375, -0.225)
		Line._panel(b, "strap", at, Vector2(0.026, 0.116), F, C, 0.005)
		Line._panel(b, "metal", at + F * 0.005, Vector2(0.039, 0.027), F, C, 0.005)
		Form._stud(b, Vector3(s * 0.103, 0.918, -0.219), P)
		b._binding("strap", [Vector3(s * 0.16, 1.174, -0.22), Vector3(s * 0.152, 1.059, -0.218),
			Vector3(s * 0.13, 1.027, -0.201)], 0.023, F, {b.SPINE: 0.6, b.PELVIS: 0.4}, 0.006)
	for i in 5:
		var at := Vector3(-0.068 + i * 0.034, 1.104, -0.229)
		var w := {b.SPINE: 0.66, b.PELVIS: 0.34}
		b.cyl("gun", 0.013, 0.013, 0.089, at, Vector3.ZERO, w, 12)
		b.cyl("metal", 0.013, 0.014, 0.017, at + Vector3.UP * 0.041, Vector3.ZERO, w, 12)
		b.cyl("apron", 0.016, 0.016, 0.047, at, Vector3.ZERO, w, 12)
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

# The first rank, riot troops and SubOperatives all carry rigid armour,
# with different cuts. The top of the cap stays near the collar while
# the lower guard travels with the arm.
static func _guards(b, mat: String, elite: bool, suit := false) -> void:
	var c := {b.CHEST: 1.0}
	var trim := "gun" if suit else "strap"
	Form._shell(b, trim, [[1572, 81, 90, 1, -13], [1568, 98, 99, 1, -17], [1544, 110, 111, 1, -18],
		[1513, 122, 130, 1, -27]], c)
	for s: float in [-1, 1]:
		var ua: int = b.UARM_R if s > 0 else b.UARM_L
		var th: int = b.THIGH_R if s > 0 else b.THIGH_L
		var upper := {ua: 1.0}
		var fore := {ua + 1: 1.0}
		var thigh := {th: 1.0}
		var shin := {th + 1: 1.0}
		var cap := {ua: 0.64, b.CHEST: 0.36}
		var x := s * 0.195
		b.body(ua)
		Form._shell(b, trim, [[1476, 70, 81, 0, 2, 209], [1421, 97, 113, 0, 4, 216],
			[1397, 96, 110, 1, 6, 217], [1395, 76, 95, 1, 6, 216]], cap, s)
		Form._shell(b, mat, [[1538, 1, 1, 0, 0, 190], [1534, 48, 54, 0, 0, 191],
			[1517, 74, 87, 0, 3, 199], [1491, 91, 106, 0, 6, 209], [1464, 96, 114, 0, 7, 216],
			[1417, 99, 117, 0, 10, 217], [1409, 96, 114, 0, 10, 217], [1407, 90, 101, 0, 9, 216]], cap, s)
		Form._shell(b, mat, [[1428, 75, 82, 0, 3, 203], [1381, 89, 99, 4, 5, 207],
			[1352, 84, 92, 4, 4, 206], [1348, 73, 83, 4, 5, 205]], upper, s)
		if elite:
			Form._shell(b, "mark", [[1435, 100, 117, 0, 9, 217], [1423, 100, 118, 0, 10, 217]], cap, s)
		elif suit:
			b.band("tape", Vector3(x, 1.31, 0.004), Vector3.UP, Vector2(0.068, 0.067), 0.012, F, upper)
		for side: float in [-1, 1]:
			var at := Vector3(s * 0.254, 1.434, side * 0.11)
			b.cyl("rubber", 0.019, 0.019, 0.012, at, END, cap, 12)
			b.cyl("metal", 0.01, 0.01, 0.015, at, END, cap, 8)
		if not suit:
			b.band("web", Vector3(x, 1.30, 0.005), Vector3.UP, Vector2(0.071, 0.073), 0.062, F, upper)
			var at := Vector3(s * 0.265, 1.3, 0.003)
			Line._panel(b, "strap", at, Vector2(0.074, 0.056), Vector3.RIGHT * s, upper, 0.006)
			if elite and s < 0:
				Line.stamp(b, at + Vector3.LEFT * 0.007, Vector3.LEFT, 0.043, upper, "tape")
		b.rbox(mat, Vector3(0.104, 0.108, 0.071), Vector3(x, 1.164, 0.057), Vector3.ZERO, 2.55, {ua: 0.48, ua + 1: 0.52})
		b.body(ua + 1)
		for y: float in [1.007, 1.108]:
			b.band(trim, Vector3(x, y, 0.008), Vector3.UP, Vector2(0.057, 0.055), 0.023, F, fore)
		Form._press(b, mat, x, [[1133, 32, -47, 12], [1102, 56, -63, 31], [1020, 51, -61, 26], [984, 37, -56, 17], [979, 27, -45, 12]], fore)
		for i in 3:
			var y := 1.032 + 0.025 * i
			b._binding(trim, [Vector3(x - 0.041, y, -0.045), Vector3(x, y - 0.009, -0.063), Vector3(x + 0.041, y, -0.045)], 0.009, F, fore, 0.004)
		x = s * 0.095
		b.body(th)
		if elite or suit:
			Form._press(b, mat, x, [[924, 49, -111, 16], [890, 79, -133, 36], [803, 74, -126, 34],
				[699, 65, -116, 28], [657, 43, -107, 14], [655, 35, -96, 12]], thigh)
			Form._press(b, trim, x, [[883, 54, -123, 21], [869, 61, -137, 25], [843, 60, -136, 24], [836, 55, -123, 17]], thigh)
			Form._stud(b, Vector3(x + s * 0.044, 0.782, -0.114), thigh, 0.006)
		b.body(th + 1)
		for h: float in [0.299, 0.406]:
			b.band(trim, Vector3(x, h, 0.01), Vector3.UP, Vector2(0.072, 0.081), 0.026, F, shin)
			Line._panel(b, "metal", Vector3(x + s * 0.07, h, 0), Vector2(0.032, 0.024), Vector3.RIGHT * s, shin)
		Form._press(b, mat, x, [[468, 41, -88, 21], [421, 66, -103, 46], [325, 65, -101, 43],
			[257, 52, -98, 32], [239, 36, -87, 21], [236, 32, -72, 16]], shin)
		Form._press(b, mat, x, [[571, 35, -97, 9], [542, 58, -119, 29], [494, 58, -116, 32],
			[469, 42, -112, 21], [459, 31, -97, 11]], shin)
		b._binding(trim, [Vector3(x, 0.428, -0.102), Vector3(x, 0.335, -0.102), Vector3(x, 0.262, -0.097)], 0.018, F, shin, 0.005)
	b.body(b.CHEST)
	Form._shell(b, trim, [[1544, 88, 95, 6, -26], [1533, 109, 107, 6, -27], [1496, 145, 123, 3, -25],
		[1467, 163, 132, 1, -23]], c)
	Form._shell(b, mat, [[1535, 111, 110, 4, -36], [1531, 122, 117, 4, -37], [1492, 146, 139, 2, -32],
		[1484, 140, 135, 3, -31]], c)

static func _iron(b) -> void:
	_guards(b, "armour", true)
	var c := {b.CHEST: 1.0}
	Form._press(b, "gun", 0, [[1472, 98, -143, 13], [1428, 148, -187, 23], [1370, 163, -198, 26],
		[1244, 152, -198, 29], [1205, 103, -184, 14]], c)
	Form._press(b, "armour", 0, [[1468, 84, -154, 13], [1438, 117, -191, 18], [1381, 149, -205, 24],
		[1257, 139, -204, 22], [1217, 97, -195, 14], [1212, 85, -176, 12]], c)
	for s: float in [-1, 1]:
		b._binding("web", [Vector3(s * 0.143, 1.363, -0.182), Vector3(s * 0.145, 1.429, -0.159),
			Vector3(s * 0.132, 1.485, -0.104), Vector3(s * 0.125, 1.508, 0.023),
			Vector3(s * 0.12, 1.441, 0.158), Vector3(s * 0.107, 1.4, 0.256), Vector3(s * 0.107, 1.159, 0.267),
			Vector3(s * 0.101, 1.088, 0.103)], 0.039, F, c, 0.006)
		Form._stud(b, Vector3(s * 0.12, 1.317, -0.189), c)
		for i in 2:
			var y := 1.355 - i * 0.052
			b._binding("mark", [Vector3(0, y, -0.209), Vector3(s * 0.056, y + 0.029, -0.205),
				Vector3(s * 0.106, y + 0.055, -0.192)], 0.021, F, c, 0.002)
			b.rbox("mark", Vector3(0.082, 0.016, 0.008), Vector3(s * 0.037, 1.362 - 0.04 * i, 0.26), Vector3(3, 0, s * 28), 4.0, c)
	for i in 3:
		var y := 1031 + 55 * i
		var z := -156 - 15 * i
		Form._press(b, "armour", 0, [[y + 57, 112, z + 2, 20], [y + 43, 151, z - 7, 45],
			[y, 146, z - 10, 44], [y - 7, 119, z, 30]], {b.SPINE: 0.7, b.CHEST: 0.3} if i == 2 else {b.SPINE: 1.0})

static func _envoy(b) -> void:
	_guards(b, "plate", false, true)
	var C := {b.CHEST: 1.0}
	# Slim articulated cuirass and diagonal fasteners. Keep the face of
	# the plate clear and the unbroken visor the brightest detail.
	Form._press(b, "gun", 0, [[1474, 87, -134, 12], [1420, 151, -167, 30],
		[1314, 165, -179, 43], [1215, 114, -163, 25], [1180, 78, -150, 12]], C)
	Form._press(b, "plate", 0, [[1467, 77, -142, 13], [1422, 131, -172, 25],
		[1334, 139, -187, 31], [1239, 109, -175, 23], [1204, 62, -161, 9]], C)
	for i in 3:
		var y := 1004 + 54 * i
		Form._press(b, "plate", 0, [[y + 64, 119, -137 - i * 5, 29], [y + 39, 136, -147 - i * 5, 35],
			[y, 112, -143 - i * 5, 28], [y - 4, 91, -128 - i * 5, 14]], {b.SPINE: 1.0})
	for i in 7:
		var w := C if i > 3 else {b.SPINE: 1.0}
		b.rbox("gun", Vector3(0.071, 0.06, 0.05), Vector3(0, 1.081 + i * 0.056, 0.121 + 0.022 * sin(i * 0.48)), Vector3(-12, 0, 0), 3.0, w)
		b.rbox("metal", Vector3(0.039, 0.01, 0.019), Vector3(0, 1.081 + i * 0.056, 0.145 + 0.022 * sin(i * 0.48)), Vector3.ZERO, 3.0, w)
	for s: float in [-1.0, 1.0]:
		b._binding("gun", [Vector3(s * 0.051, 1.193, -0.141), Vector3(s * 0.152, 1.334, -0.151),
			Vector3(s * 0.143, 1.462, -0.131), Vector3(s * 0.122, 1.505, 0), Vector3(s * 0.148, 1.425, 0.123),
			Vector3(s * 0.142, 1.297, 0.141), Vector3(s * 0.047, 1.183, 0.143)], 0.044, Vector3.FORWARD, C, 0.012)
		b._binding("gun", [Vector3(0.133 * s, 1.401, -0.153), Vector3(0.089 * s, 1.316, -0.173),
			Vector3(0.038 * s, 1.223, -0.173)], 0.013, F, C, 0.004)
		Form._stud(b, Vector3(0.091 * s, 1.317, -0.176), C, 0.006)
		var ft: int = b.FOOT_R if s > 0 else b.FOOT_L
		var foot := {ft: 1.0}
		b.body(ft)
		Line.boot(b, s * 0.095, ft)
		Form._press(b, "plate", s * 0.095, [[101, 40, -145, 10], [92, 56, -181, 27],
			[68, 63, -204, 32], [45, 62, -204, 35], [41, 54, -198, 29]], foot)
		for i in 5:
			b.rbox("rubber", Vector3(0.112, 0.016, 0.034), Vector3(s * 0.095, 0.009, 0.057 - i * 0.058), Vector3.ZERO, 4.5, foot, false, 8, 4)
	b.body(b.CHEST)

# Visors wrap from one temple to the other. The Warden's laminated glass
# has an exposed rubber seal. The elite has a narrow V above a jaw guard.
static func closed_helmet(b, elite: bool) -> void:
	var h := {b.HEAD: 1.0}
	var plate := "armour" if elite else "helm"
	b.body(b.HEAD)
	Form._shell(b, "rubber", [[1784, 51, 65, 4, 0], [1731, 112, 123, 5, 0], [1674, 119, 125, 6, 0],
		[1610, 108, 118, 8, 0], [1575, 81, 93, 5, 0], [1524, 83, 86, 4, 0]], h)
	Form._shell(b, plate, [[1830, 1, 1, 6, 0], [1826, 39, 48, 6, 1], [1808, 78, 85, 6, 2], [1780, 106, 118, 6, 3],
		[1749, 119, 139, 5, 7], [1722, 125, 145, 5, 12], [1714, 127, 149, 4, 12], [1710, 114, 126, 5, 12]], h, 0, 32)
	Form._shell(b, "strap", [[1761, 116, 135, 5, 6], [1755, 121, 140, 5, 6], [1736, 125, 146, 5, 8],
		[1734, 120, 137, 5, 8]], h)
	for s: float in [-1, 1]:
		b.rbox("rubber", Vector3(0.037, 0.121, 0.099), Vector3(s * 0.109, 1.665, 0.003), Vector3(-9, 0, 0), 2.7, h)
		for pair in [[plate, 0.041, 0.127], ["gun", 0.03, 0.134], ["metal", 0.013, 0.142]]:
			b.cyl(pair[0], pair[1], pair[1], 0.014, Vector3(s * pair[2], 1.696, -0.022), SIDE, h, 14)
		b._binding(plate, [Vector3(s * 0.134, 1.695, -0.026), Vector3(s * 0.126, 1.71, -0.079),
			Vector3(s * 0.092, 1.72, -0.126), Vector3(s * 0.062, 1.72, -0.148)], 0.022, Vector3(s, 0, -0.6), h, 0.007)
		b._binding("strap", [Vector3(s * 0.125, 1.66, 0.022), Vector3(s * 0.089, 1.639, 0.099),
			Vector3(s * 0.045, 1.626, 0.127), Vector3(0, 1.626, 0.134)], 0.021, Vector3.BACK, h, 0.005)
	if elite:
		b._binding("mark", [Vector3(0, 1.747, -0.142), Vector3(0, 1.788, -0.115), Vector3(0, 1.814, -0.08),
			Vector3(0, 1.829, -0.041), Vector3(0, 1.833, 0.006), Vector3(0, 1.829, 0.054),
			Vector3(0, 1.81, 0.092), Vector3(0, 1.781, 0.127), Vector3(0, 1.742, 0.151)], 0.021, F, h, 0.002)
		Form._press(b, plate, 0, [[1726, 69, -146, 18], [1714, 111, -162, 72],
			[1661, 115, -156, 73], [1606, 84, -155, 47], [1581, 49, -139, 24], [1579, 39, -116, 14]], h)
		Form._press(b, "gun", 0, [[1727, 76, -157, 20], [1717, 98, -175, 48], [1709, 95, -174, 44], [1703, 53, -165, 15]], h)
		for strip in [["lens", 0.03, 0.164], ["ember", 0.011, 0.168]]:
			var z: float = -strip[2]
			b._binding(strip[0], [Vector3(-0.079, 1.704, z + 0.028), Vector3(-0.041, 1.686, z + 0.007),
				Vector3(0, 1.665, z), Vector3(0.041, 1.686, z + 0.007), Vector3(0.079, 1.704, z + 0.028)], strip[1], F, h, 0.003)
		for s: float in [-1, 1]:
			b._binding("gun", [Vector3(s * 0.119, 1.673, -0.052), Vector3(s * 0.109, 1.646, -0.097),
				Vector3(s * 0.067, 1.608, -0.135), Vector3(s * 0.032, 1.589, -0.149)], 0.024, Vector3(s, 0, -1), h, 0.005)
			for i in 3:
				var dx := 0.017 + i * 0.014
				b.rbox("dark", Vector3(0.007, 0.042 - i * 0.007, 0.007), Vector3(dx * s, 1.626, -0.159 + i * 0.004),
					Vector3(0, 0, -s * 16), 3.0, h, false, 8, 4)
	else:
		Form._press(b, "rubber", 0, [[1735, 85, -146, 33], [1721, 123, -166, 82],
			[1620, 114, -172, 83], [1579, 88, -165, 57], [1571, 69, -149, 32]], h)
		Form._press(b, "lens", 0, [[1724, 92, -166, 41], [1713, 118, -172, 76], [1672, 117, -177, 78],
			[1618, 107, -180, 74], [1591, 86, -173, 57], [1588, 72, -167, 42]], h)
		for s: float in [-1, 1]:
			b._binding("ember", [Vector3(0.031 * s, 1.687, -0.174), Vector3(0.049 * s, 1.687, -0.166),
				Vector3(0.064 * s, 1.687, -0.156)], 0.005, F, h, 0.0015)
			b._binding("helm", [Vector3(s * 0.122, 1.674, -0.079), Vector3(s * 0.117, 1.61, -0.103),
				Vector3(s * 0.081, 1.582, -0.131), Vector3(s * 0.05, 1.575, -0.158)], 0.017, Vector3(s, 0, -1), h, 0.004)
			Form._stud(b, Vector3(s * 0.095, 1.705, -0.126), h, 0.005)
	b.body(b.HEAD)

static func gunner_helmet(b, h: Dictionary) -> void:
	# Draw the bowl out into a rolled brim. The swept underside clears
	# the ear defenders and the top of the respirator.
	Form._shell(b, "helm", [[1821, 2, 2, 3, 0], [1816, 58, 63, 4, 0], [1797, 92, 105, 5, 1],
		[1772, 113, 128, 6, 3], [1744, 125, 142, 5, 6], [1736, 136, 151, 3, 7], [1726, 176, 194, 2, 9],
		[1721, 181, 201, 2, 10], [1717, 177, 196, 2, 10], [1728, 121, 141, 2, 7]], h, 0, 32)
	Form._shell(b, "strap", [[1768, 116, 132, 5, 3], [1763, 121, 136, 5, 4], [1741, 129, 147, 5, 6]], h)
	Form._shell(b, "mark", [[1759, 123, 139, 5, 4], [1752, 126, 143, 5, 5]], h)
	for s: float in [-1, 1]:
		b.cyl("rubber", 0.035, 0.037, 0.022, Vector3(s * 0.036, 1.689, -0.097), END, h, 18)
		b.cyl("helm", 0.032, 0.032, 0.025, Vector3(s * 0.119, 1.676, 0.005), SIDE, h, 14)
		b._binding("strap", [Vector3(s * 0.06, 1.682, -0.105), Vector3(s * 0.086, 1.674, -0.06),
			Vector3(s * 0.098, 1.654, -0.029)], 0.017, Vector3(s, 0, -0.6), h, 0.004)
		for i in 3:
			b.cyl("strap", 0.024, 0.024, 0.004, Vector3(s * (0.052 + i * 0.003), 1.613, -0.107 - i * 0.006),
				Vector3(90, -s * 28, 0), h, 14)

static func hood(b, h: Dictionary) -> void:
	Form._shell(b, "ghillie", [[1821, 5, 4, 17, 0], [1814, 59, 68, 21, 4], [1787, 106, 125, 14, 6],
		[1745, 125, 148, 11, 12], [1697, 123, 136, 16, 4], [1618, 111, 129, 19, -8], [1550, 131, 137, 12, -23]], h)
	Form._press(b, "cover", 0, [[1776, 56, -123, 22], [1747, 97, -157, 65], [1674, 91, -149, 63],
		[1594, 74, -136, 41], [1580, 61, -119, 26]], h)
	Form._press(b, "dark", 0, [[1753, 55, -146, 21], [1734, 84, -155, 47], [1662, 79, -151, 43],
		[1619, 61, -142, 26], [1610, 42, -127, 19]], h)
	b._binding("strap", [Vector3(-0.093, 1.705, -0.103), Vector3(-0.045, 1.699, -0.144),
		Vector3(0, 1.694, -0.155), Vector3(0.055, 1.691, -0.136), Vector3(0.092, 1.69, -0.082)], 0.021, F, h, 0.004)
	for ring in [["rubber", 0.036, 0.148, 0.044], ["metal", 0.032, 0.167, 0.013],
				["gun", 0.028, 0.177, 0.017], ["lens", 0.024, 0.184, 0.007], ["ember", 0.016, 0.188, 0.003]]:
		b.cyl(ring[0], ring[1], ring[1], ring[3], Vector3(0.034, 1.69, -ring[2]), END, h, 18)
	Form._press(b, "ghillie", 0, [[1662, 29, -146, 8], [1641, 54, -156, 23], [1604, 84, -147, 43],
		[1563, 102, -144, 49], [1528, 117, -147, 46]], h)
	for i in 3:
		var y := 1.573 + 0.022 * i
		b._binding("cover", [Vector3(-0.083, y + 0.007, -0.113), Vector3(0, y, -0.151),
			Vector3(0.078, y + 0.032, -0.115)], 0.013, F, h, 0.004)

static func head(b, hg: int) -> void:
	if hg < 3 or hg == 11:
		return
	b.body(b.HEAD)
	var H := {b.HEAD: 1.0}
	if hg == 9:
		_scrim(b, H, true)
		return
	if hg in [3, 4, 7, 8, 12, 13]:
		return
	elif hg == 5:
		b.band("tape", Vector3(0, 1.765, 0.004), Vector3(0, 1, 0.12), Vector2(0.098, 0.114), 0.009, Vector3.FORWARD, H, 2.4)
		Line._panel(b, "strap", Vector3(0, 1.754, -0.116), Vector2(0.042, 0.04), Vector3.FORWARD, H, 0.004, 0.18)
		Line.stamp(b, Vector3(0, 1.754, -0.121), Vector3.FORWARD, 0.032, H, "tape")
		for s: float in [-1.0, 1.0]:
			b.cyl("rubber", 0.039, 0.042, 0.029, Vector3(s * 0.089, 1.666, 0.01), Vector3(0, 0, 90), H)
			b.cyl("helm", 0.026, 0.029, 0.019, Vector3(s * 0.106, 1.666, 0.01), Vector3(0, 0, 90), H)
	else:
		for s: float in [-1.0, 1.0]:
			b.rbox("sash", Vector3(0.014, 0.024, 0.077), Vector3(s * 0.113, 1.74, 0.025), Vector3(2, 0, 0), 4.0, H)
			b._binding("strap", [Vector3(s * 0.093, 1.672, 0.015), Vector3(s * 0.073, 1.605, -0.039),
				Vector3(s * 0.028, 1.581, -0.086)], 0.018, Vector3.RIGHT, H, 0.006)

# Both long gun pivots remain in weapon space, including during reloads.
static func precision_rifle(b, g: Dictionary) -> void:
	b.rbox("gun", Vector3(0.061, 0.027, 0.072), Vector3(0, -0.002, -0.794), Vector3.ZERO, 4.0, g)
	for s: float in [-1, 1]:
		b.cyl("metal", 0.014, 0.014, 0.012, Vector3(s * 0.031, -0.008, -0.795), SIDE, g, 10)
		b._binding("gun", [Vector3(s * 0.028, -0.01, -0.795), Vector3(s * 0.031, -0.016, -0.84),
			Vector3(s * 0.032, -0.008, -0.976)], 0.015, Vector3.UP, g, 0.007)
		b.cyl("rubber", 0.012, 0.013, 0.038, Vector3(s * 0.032, -0.008, -0.969), END, g, 10)
		for j in 4:
			Line._panel(b, "dark", Vector3(s * 0.024, 0.032, -0.625 - 0.026 * j), Vector2(0.015, 0.018), Vector3.RIGHT * s, g, 0.002)
		for z: float in [-0.32, -0.477]:
			b.cyl("metal", 0.006, 0.006, 0.009, Vector3(s * 0.025, 0.017, z), SIDE, g, 8)
	for z: float in [-0.3, -0.48, -0.59, -0.205]:
		var radius := 0.027 if z > -0.5 and z < -0.23 else 0.034
		b.cyl("gun", radius, radius, 0.017, Vector3(0, 0.122, z), END, g, 20)
	b.cyl("gun", 0.017, 0.017, 0.028, Vector3(0.028, 0.122, -0.39), SIDE, g, 14)
	b.cyl("metal", 0.015, 0.015, 0.008, Vector3(0, 0.164, -0.39), Vector3.ZERO, g, 14)
	b.cyl("lens", 0.03, 0.03, 0.012, Vector3(0, 0.122, -0.604), END, g, 18)
	b.cyl("ember", 0.012, 0.012, 0.002, Vector3(-0.006, 0.126, -0.611), END, g, 14)
	b.cyl("dark", 0.013, 0.013, 0.004, Vector3(0, 0.058, -1.345), END, g, 14)
	b._binding("metal", [Vector3(0.018, 0.04, -0.331), Vector3(0.04, 0.039, -0.332),
		Vector3(0.057, 0.013, -0.325)], 0.012, Vector3.UP, g, 0.006)
	b.ball("gun", 0.013, Vector3(0.058, 0.012, -0.325), g)

static func mortar(b, g: Dictionary) -> void:
	var frame: Transform3D = b.frame
	# Turn the lip back down into the bore. The spindle ends at the
	# existing muzzle marker, with both hand grips still in gun space.
	b.frame=frame * Transform3D(Basis(Vector3.RIGHT, -PI * 0.25), Vector3(0.16, 0.1, -0.4))
	Form._shell(b, "gun", [[109, 69, 69, 0, 0], [346, 69, 69, 0, 0], [360, 74, 74, 0, 0], [362, 92, 92, 0, 0],
		[354, 102, 102, 0, 0], [308, 102, 102, 0, 0], [291, 91, 91, 0, 0], [210, 91, 91, 0, 0],
		[-79, 98, 98, 0, 0], [-156, 108, 108, 0, 0], [-258, 108, 108, 0, 0], [-308, 76, 76, 0, 0], [-334, 31, 31, 0, 0]], g)
	b.cyl("dark", 0.074, 0.074, 0.01, Vector3(0, 0.125, 0), Vector3.ZERO, g, 24)
	for y: float in [0.319, 0.237, 0.123, -0.115, -0.191, -0.244]:
		var r := 0.105 if y > 0 else 0.114
		var slot := "gear" if y < 0.3 else "metal"
		Form._shell(b, slot, [[1000 * y + 11, 88, 88, 0, 0], [1000 * y + 9, 1000 * r, 1000 * r, 0, 0],
			[1000 * y - 9, 1000 * r, 1000 * r, 0, 0], [1000 * y - 11, 88, 88, 0, 0]], g)
	for s: float in [-1, 1]:
		for j in 3:
			b.rbox("gear", Vector3(0.019, 0.243, 0.025), Vector3(0.082 * s, -0.003, 0.051 * (j - 1)), Vector3.ZERO, 4.0, g)
		b.cyl("metal", 0.032, 0.032, 0.035, Vector3(0.11 * s, -0.088, 0), SIDE, g, 14)
		b.cyl("gun", 0.017, 0.017, 0.043, Vector3(0.113 * s, -0.088, 0), SIDE, g, 8)
	b.frame=frame
	b.rbox("gear", Vector3(0.254, 0.032, 0.227), Vector3(0.16, -0.153, -0.14), Vector3.ZERO, 3.4, g)
	for x: float in [0.04, 0.28]:
		b._binding("gun", [Vector3(x, -0.165, -0.14), Vector3(x, -0.093, -0.204), Vector3(x, 0.033, -0.339)],
			0.038, Vector3.RIGHT, g, 0.019)
		b.cyl("metal", 0.026, 0.026, 0.047, Vector3(x, -0.154, -0.148), SIDE, g, 14)
	for j in 4:
		b.cyl("rubber", 0.023, 0.023, 0.012, Vector3(0.05, 0.08, -0.39) + Vector3(0, 0.643, -0.766) * (j - 1.5) * 0.025, Vector3(-50, 0, 0), g, 12)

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
		Form._shell(b, "layer", [[1589, 78, 78, 5, -20], [1582, 103, 98, 5, -23], [1564, 114, 114, 5, -19],
			[1557, 118, 108, 5, -24], [1537, 133, 125, 2, -18], [1527, 154, 131, 4, -21], [1493, 189, 155, 0, -25],
			[1476, 194, 151, 0, -23], [1474, 178, 141, 0, -23]], C)
		Form._shell(b, "piping", [[1543, 133, 125, 2, -18], [1537, 137, 128, 2, -18]], C)
		for s: float in [-1.0, 1.0]:
			var u: int = b.UARM_R if s > 0 else b.UARM_L
			var U := {u: 1.0}
			var arm := Vector3(s * (0.25 if heavy else 0.198), 1.34, 0)
			if duty:
				# A short watch cape with a folded hem over the outside of the sleeve.
				var joint := {b.CHEST: 0.36, u: 0.64}
				Form._shell(b, "layer", [[1547, 1, 1, 0, 0, 184], [1538, 54, 64, 0, 0, 190], [1521, 79, 94, 0, 2, 202],
					[1497, 98, 114, 0, 2, 209], [1462, 104, 121, 0, 5, 214], [1443, 103, 121, 0, 7, 216],
					[1439, 99, 114, 0, 6, 216]], joint, s)
				Form._shell(b, "piping", [[1458, 104, 122, 0, 5, 215], [1448, 105, 123, 0, 6, 216]], joint, s)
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
	var pieces: Dictionary = b.finish()
	for slot in ["layer", "piping"]:
		if pieces.has(slot):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pieces[slot])
	_layers[key] = mesh
	return mesh
