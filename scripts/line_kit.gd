extends RefCounted
# The three line infantry kits. All dimensions are in the builder's rest
# space. Details are batched and skinned with the garment they belong to.

# Hold the rear of the handguard with the wrist trailing the fingers.
# The arm solver can then reach the same grip at low port and on aim.
const SUPPORT := [Vector3(0.0, 0.058, -0.535), Vector3(-0.35, 0.23, -0.91), Vector3(-0.55, -0.83, 0.0)]

# A pressed or sewn face with cut corners and a rolled lip. Its back sits
# against a garment, so only the lip and face need triangles.
static func _panel(b, mat: String, at: Vector3, size: Vector2, out: Vector3,
		w: Dictionary, depth := 0.004, cut := 0.25, up := Vector3.UP) -> void:
	var right := up.cross(out).normalized()
	var top := out.cross(right)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var c := minf(size.x, size.y) * cut
	var inset := minf(0.005, minf(depth * 0.52, c * 0.6))
	for layer in 2:
		var x := size.x * 0.5 - inset * layer
		var y := size.y * 0.5 - inset * layer
		var k := c - inset * 0.55 * layer
		for a: Vector2 in [Vector2(k - x, y), Vector2(x - k, y), Vector2(x, y - k), Vector2(x, k - y),
				Vector2(x - k, -y), Vector2(k - x, -y), Vector2(-x, k - y), Vector2(-x, y - k)]:
			var shift := right * a.x + top * a.y
			v.append(at + shift + out * (depth * layer))
			# Unfold the fabric around the lip, especially on deep pouch sides.
			var fold := a.normalized() * (depth - inset) if layer == 0 else Vector2.ZERO
			uv.append(a + fold + Vector2(at.x + at.z, at.y))
			var edge := right * a.x / (x * x) + top * a.y / (y * y)
			normals.append((out + edge.normalized() * (1.7 if layer == 0 else 0.12)).normalized())
	for i in 8:
		var j := (i + 1) % 8
		indices.append_array([i, j, i + 8, j, j + 8, i + 8])
		if i > 0 and i < 7:
			indices.append_array([8, i + 8, i + 9])
	b._emit(mat, b.frame, v, normals, uv, indices, w)

static func _keeper(b, at: Vector3, out: Vector3, w: Dictionary, width := 0.036) -> void:
	_panel(b, "helm", at, Vector2(width + 0.014, 0.044), out, w, 0.008)
	_panel(b, "rubber", at + out * 0.008, Vector2(width + 0.004, 0.033), out, w, 0.002)
	_panel(b, "web", at + out * 0.010, Vector2(width, 0.021), out, w, 0.003, 0.1)

static func carrier(b, kit: int) -> void:
	var C := {b.CHEST: 1.0}
	var mid := {b.SPINE: 0.4, b.CHEST: 0.6}
	var P := {b.PELVIS: 1.0}
	var front := Vector3.FORWARD
	b.body(b.CHEST)
	# Cloth plate bag with cut-away shoulder corners. Two rows of broad
	# woven loops pull down at the bar tacks, with a narrow seam below.
	_panel(b, "gear", Vector3(0, 1.331, -0.112), Vector2(0.299, 0.274), front, C, 0.057, 0.174)
	_panel(b, "cover", Vector3(0, 1.325, -0.169), Vector2(0.274, 0.22), front, C, 0.006, 0.175)
	for y: float in [1.276, 1.325]:
		for i in 6:
			var x := (i - 2.5) * 0.045
			b._binding("web", [Vector3(x - 0.0225, y, -0.174), Vector3(x - 0.014, y, -0.181),
				Vector3(x + 0.015, y, -0.181), Vector3(x + 0.0225, y, -0.174)], 0.026, front, C, 0.0025)
	b._binding("strap", [Vector3(-0.142, 1.237, -0.16), Vector3(-0.115, 1.237, -0.177),
		Vector3(0.115, 1.237, -0.177), Vector3(0.142, 1.237, -0.16)], 0.008, front, C)
	# The ember patch stays clear of the shoulder hardware.
	_panel(b, "web", Vector3(0, 1.408, -0.175), Vector2(0.163, 0.081), front, C, 0.006)
	_panel(b, "strap", Vector3(0, 1.408, -0.181), Vector2(0.145, 0.068), front, C, 0.004)
	b._line_mark(Vector3(0, 1.408, -0.186), Vector3.RIGHT, front, C)
	for s: float in [-1, 1]:
		var sx := 0.116 * s
		var side := Vector3.RIGHT * s
		# Route the shoulder yoke all the way onto the bag.
		b.strap("web", [Vector3(sx, 1.372, 0.164), Vector3(sx, 1.477, 0.121),
			Vector3(sx, 1.502, 0), Vector3(sx, 1.49, -0.113),
			Vector3(sx, 1.447, -0.166), Vector3(sx, 1.402, -0.169),
			Vector3(sx, 1.351, -0.174)], 0.027, 0.008, Vector3.BACK, C)
		_keeper(b, Vector3(sx, 1.365, -0.187 if kit == 2 else -0.18), front, C, 0.04)
		# Narrow the wrap at the waist and blend with the same bones
		# as the carrier. Each band returns behind the back plate.
		for j in 3:
			var y := 1.116 + j * 0.071
			var width := 0.188 + j * 0.011
			var weights: Dictionary = [{b.SPINE: 1.0}, {b.SPINE: 0.68, b.CHEST: 0.32}, mid][j]
			b._binding("web", [Vector3(s * 0.109, y, -0.145), Vector3(s * (width - 0.031), y, -0.128 - j * 0.006),
				Vector3(s * width, y, -0.085), Vector3(s * width, y, 0.058),
				Vector3(s * (width - 0.032), y, 0.108), Vector3(s * 0.107, y, 0.127)], 0.028, side, weights, 0.004)
		# Webbing through the belt loops and snap fasteners on the rear pouches.
		_panel(b, "web", Vector3(s * 0.085, 0.976, -0.11), Vector2(0.028, 0.064), Vector3(s * 0.31, 0, -1).normalized(), P, 0.009)
		var back := Vector3(s * 0.5, 0, 0.866)
		_panel(b, "strap", Vector3(s * 0.111, 0.962, 0.143), Vector2(0.03, 0.045), back, P, 0.005)
		_panel(b, "metal", Vector3(s * 0.111, 0.952, 0.143) + back * 0.006, Vector2.ONE * 0.012, back, P, 0.003, 0.34)
		_panel(b, "web", Vector3(s * 0.248, 1.264, 0.02), Vector2(0.068, 0.048), side, C, 0.009)
		_panel(b, "strap", Vector3(s * 0.249, 1.231, 0.02), Vector2(0.026, 0.052), side, C, 0.011)
	# A sleeve behind the spare magazines bridges the curved left side.
	b.rbox("gear", Vector3(0.067, 0.106, 0.088), Vector3(-0.19, 1.207, -0.078), Vector3.ZERO, 4.0, C, false, 6, 4)
	# Three independent flaps with folded corners and pull loops.
	for x: float in [-0.088, 0.0, 0.088]:
		_panel(b, "cover", Vector3(x, 1.177, -0.18), Vector2(0.078, 0.076), front, mid, 0.008, 0.18)
		_panel(b, "strap", Vector3(x, 1.148, -0.189), Vector2(0.026, 0.062), front, mid, 0.004)
		b._binding("web", [Vector3(x, 1.16, -0.192), Vector3(x, 1.135, -0.20),
			Vector3(x, 1.114, -0.198), Vector3(x, 1.119, -0.188)], 0.016, front, mid)
		b.cyl("metal", 0.006, 0.006, 0.004, Vector3(x, 1.164, -0.194), Vector3(90, 0, 0), mid, 8)
	# The handset clips onto the left strap, with a lead to the radio.
	var z := -0.193 if kit == 2 else -0.175
	_panel(b, "rubber", Vector3(-0.119, 1.421, z), Vector2(0.057, 0.071), front, C, 0.021)
	for i in 4:
		_panel(b, "helm", Vector3(-0.119, 1.414 + i * 0.008, z - 0.021), Vector2(0.038, 0.004), front, C, 0.003)
	b._binding("rubber", [Vector3(-0.134, 1.449, z - 0.01), Vector3(-0.148, 1.474, z),
		Vector3(-0.164, 1.476, -0.141), Vector3(-0.18, 1.443, -0.101),
		Vector3(-0.2, 1.364, -0.058), Vector3(-0.22, 1.307, 0.016)], 0.008, front, C, 0.004)
	_panel(b, "strap", Vector3(0.001, 0.975, -0.127), Vector2(0.039, 0.024), front, P, 0.003)

static func pack(b, kit: int) -> void:
	var C := {b.CHEST: 1.0}
	b.body(b.CHEST)
	if kit == 1:
		# The pry bar is trapped in two folded loops on the water carrier.
		for s: float in [-1, 1]:
			var c := Vector3(-s * 0.064, 1.29 + s * 0.082, 0.229)
			var across := Vector3(0.79, 0.61, 0)
			b._binding("web", [c - across * 0.034 - Vector3.BACK * 0.02, c - across * 0.017 + Vector3.BACK * 0.022,
				c + across * 0.017 + Vector3.BACK * 0.022, c + across * 0.034 - Vector3.BACK * 0.02], 0.037, Vector3.BACK, C, 0.004)
		b.cyl("strap", 0.016, 0.016, 0.106, Vector3(0.145, 1.104, 0.236), Vector3(0, 0, 38), C, 8)
		_panel(b, "helm", Vector3(0.024, 1.405, 0.214), Vector2(0.061, 0.036), Vector3.BACK, C, 0.008)
		return
	var large := kit == 2
	var width := 0.19 if large else 0.155
	var z := 0.285 if large else 0.205
	var back := 0.389 if large else 0.252
	var base := 1.135 if large else 1.145
	var top := 1.54 if large else 1.417
	for s: float in [-1, 1]:
		var side := Vector3.RIGHT * s
		var lip := Vector3(s * (width + (0.032 if large else 0.022)), 1.30, z)
		_panel(b, "cover", lip, Vector2(0.113 if large else 0.074, 0.068), side, C, 0.009, 0.18)
		_keeper(b, lip - Vector3.UP * 0.046, side, C, 0.023)
		# Take each lid strap round the base of the bag. A cross strap
		# draws the loose canvas in, below the outer pocket.
		var x := s * 0.079
		b._binding("strap", [Vector3(x, base + 0.075, back), Vector3(x, base, back - 0.003),
			Vector3(x, base - 0.029, back - 0.021), Vector3(x, base - 0.034, back - 0.061)], 0.026, Vector3.BACK, C)
		b._binding("web", [Vector3(s * (width - 0.002), base + 0.019, z), Vector3(s * (width - 0.012), base + 0.019, back - 0.005),
			Vector3(s * (width - 0.04), base + 0.019, back), Vector3(0, base + 0.019, back)], 0.023, side, C, 0.003)
		b._binding("web", [Vector3(x, top - 0.07, back), Vector3(x, top - 0.012, back + 0.019),
			Vector3(x, top + 0.024, back + 0.015), Vector3(x, top + 0.041, z)], 0.031, Vector3.BACK, C, 0.004)
		# Keep the rolled groundsheet secured to the lid.
		var roll := Vector3(s * (0.13 if large else 0.09), 1.63 if large else 1.47, 0.30 if large else 0.205)
		var r := 0.062 if large else 0.052
		_keeper(b, roll + Vector3(0, -0.009, r), Vector3.BACK, C, 0.017)
	if large:
		# Sleeve and retaining straps on the shovel, including the welt
		# along the blade. Both attachment points are on the pack frame.
		for y in [1.18, 1.31]:
			b._binding("strap", [Vector3(0.194, y, 0.282), Vector3(0.237, y, 0.297),
				Vector3(0.251, y, 0.332), Vector3(0.225, y, 0.362), Vector3(0.178, y, 0.338)], 0.032, Vector3.RIGHT, C, 0.003)
		_panel(b, "cover", Vector3(0.241, 1.484, 0.34), Vector2(0.125, 0.132), Vector3.RIGHT, C, 0.008)
		_panel(b, "strap", Vector3(0.249, 1.456, 0.336), Vector2(0.126, 0.024), Vector3.RIGHT, C, 0.006)
		_keeper(b, Vector3(0.254, 1.456, 0.336), Vector3.RIGHT, C, 0.022)
	b.body(b.PELVIS)
	var P := {b.PELVIS: 1.0}
	b.band("strap", Vector3(0.19, 0.947, 0.03), Vector3.UP, Vector2(0.047, 0.047), 0.021, Vector3.FORWARD, P)
	_panel(b, "cover", Vector3(0.232, 0.96, 0.03), Vector2(0.047, 0.075), Vector3.RIGHT, P, 0.007)
	_panel(b, "metal", Vector3(0.239, 0.939, 0.03), Vector2.ONE * 0.014, Vector3.RIGHT, P, 0.003, 0.34)
	b.body(b.CHEST)

static func limbs(b, kit: int) -> void:
	for s: float in [-1, 1]:
		var side := Vector3.RIGHT * s
		var arm: int = b.UARM_R if s > 0 else b.UARM_L
		var fore: int = b.FARM_R if s > 0 else b.FARM_L
		var thigh: int = b.THIGH_R if s > 0 else b.THIGH_L
		var shin: int = b.SHIN_R if s > 0 else b.SHIN_L
		var foot: int = b.FOOT_R if s > 0 else b.FOOT_L
		var U := {arm: 1.0}
		var F := {fore: 1.0}
		b.body(arm)
		# Bound edge and studs on the outside of the shoulder cup.
		b._binding("helm", [Vector3(s * 0.21, 1.45, -0.077), Vector3(s * 0.254, 1.444, -0.064),
			Vector3(s * 0.279, 1.442, -0.025), Vector3(s * 0.279, 1.442, 0.025),
			Vector3(s * 0.254, 1.444, 0.064), Vector3(s * 0.21, 1.45, 0.077)], 0.012, side, U, 0.0035)
		for z: float in [-0.05, 0.05]:
			b.cyl("metal", 0.0055, 0.0055, 0.015, Vector3(s * 0.261, 1.444, z), Vector3(0, 0, 90), U, 8)
		var x := (0.292 if kit == 1 else 0.266) * s
		var y := 1.363 if kit == 1 else 1.341
		_panel(b, "web", Vector3(x, y, 0), Vector2(0.077, 0.081), side, U, 0.0025, 0.16)
		b.body(fore)
		# A small elbow cup with a bound cloth backing, straps and cuff.
		var elbow := {arm: 0.49, fore: 0.51}
		_panel(b, "gear", Vector3(s * 0.195, 1.156, 0.056), Vector2(0.101, 0.107), Vector3.BACK, elbow, 0.017, 0.31)
		_panel(b, "helm", Vector3(s * 0.195, 1.156, 0.073), Vector2(0.072, 0.083), Vector3.BACK, elbow, 0.012, 0.34)
		b.band("web", Vector3(s * 0.195, 1.093, 0.01), Vector3.UP, Vector2(0.055, 0.055), 0.021, Vector3.FORWARD, F)
		_keeper(b, Vector3(s * 0.249, 0.978, 0), side, F, 0.027)
		b.body(thigh)
		var T := {thigh: 1.0}
		var tx := s * 0.095
		b._binding("web", [Vector3(tx * 1.51, 0.964, -0.073), Vector3(tx * 1.66, 0.886, -0.081),
			Vector3(tx * 1.7, 0.778, -0.084), Vector3(tx * 1.64, 0.698, -0.067),
			Vector3(tx * 1.53, 0.582, -0.065)], 0.012, Vector3(s, 0, -1), T)
		_keeper(b, Vector3(s * 0.214, 0.735, 0.017), side, T, 0.024)
		b.body(shin)
		var S := {shin: 1.0}
		for y0: float in [0.466, 0.565]:
			var k: Dictionary = S if y0 < 0.5 else {thigh: 0.8, shin: 0.2}
			b._binding("web", [Vector3(tx + s * 0.047, y0, -0.077), Vector3(tx + s * 0.067, y0, -0.049),
				Vector3(tx + s * 0.075, y0, -0.027), Vector3(tx + s * 0.074, y0, 0.008)], 0.025, side, k, 0.006)
			b.rbox("helm", Vector3(0.017, 0.03, 0.018), Vector3(tx + s * 0.071, y0, -0.035), Vector3(0, s * 21, 0), 4.0, k, false, 6, 4)
		# The bloused cloth ends above the padded boot collar.
		b.tube("glove", [Vector3(tx, 0.219, 0.006), Vector3(tx, 0.236, 0.006), Vector3(tx, 0.244, 0.006)],
			[Vector2(0.073, 0.078), Vector2(0.075, 0.08), Vector2(0.062, 0.068)], Vector3.FORWARD,
			[{shin: 0.8, foot: 0.2}, {shin: 0.9, foot: 0.1}, S], 2.4, false, false, 12, 1)
		b.body(foot)
		var B := {foot: 1.0}
		b._binding("strap", [Vector3(tx, 0.042, 0.08), Vector3(tx, 0.092, 0.079),
			Vector3(tx, 0.156, 0.073), Vector3(tx, 0.216, 0.084)], 0.022, Vector3.BACK, {foot: 0.53, shin: 0.47}, 0.004)
		b._binding("glove", [Vector3(tx - 0.061, 0.051, -0.129), Vector3(tx - 0.057, 0.081, -0.121),
			Vector3(tx - 0.04, 0.098, -0.122), Vector3(tx, 0.104, -0.12), Vector3(tx + 0.04, 0.098, -0.122),
			Vector3(tx + 0.057, 0.081, -0.121), Vector3(tx + 0.061, 0.051, -0.129)], 0.008, Vector3.FORWARD, B)
	b.body(b.CHEST)

# Four articulated profiles curl round the same grip axis the arm solver
# targets. The support palm wraps a thicker handguard than the pistol grip.
static func fingers(b, s: float, x: float, h: Dictionary) -> void:
	var wide := s < 0.0
	var bar := Vector3(x + s * b.BAR.x, 0.905 + b.BAR.y, 0)
	var radius := 0.035 if wide else 0.028
	for i in 4:
		var z := (i - 1.5) * 0.021
		var sz := 0.009 if i == 3 else 0.0105
		var start := Vector3(x + s * 0.013, 0.837, z)
		var knuckle := bar + Vector3(s * 0.037, -0.006, z)
		var middle := bar + Vector3(s * 0.016, -radius, z)
		var bend := bar + Vector3(-s * 0.015, -radius, z)
		var tip := bar + Vector3(-s * (radius - 0.002), -0.003 - i * 0.003, z)
		b.tube("glove", [start, knuckle, middle, bend, tip],
			[Vector2(0.012, sz), Vector2(0.014, sz), Vector2(0.011, sz), Vector2(0.011, sz), Vector2(0.009, sz * 0.88)],
			Vector3.BACK, [h, h, h, h, h], 2.5, false, true, 7, 1)
		_panel(b, "gear", knuckle + Vector3(s * 0.01, 0.01, 0), Vector2(0.017, 0.027), Vector3.RIGHT * s, h, 0.006)
		b._binding("strap", [Vector3(x + s * 0.023, 0.864, z), Vector3(x + s * 0.027, 0.845, z),
			Vector3(x + s * 0.024, 0.829, z)], 0.004, Vector3.RIGHT * s, h, 0.0015)

# Keep the stamped ribs on the magazine bone as it leaves the well.
static func carbine(b) -> void:
	b.on(b.MAG)
	var M := {b.MAG: 1.0}
	for s: float in [-1, 1]:
		var x := s * 0.015
		for dz: float in [-0.014, 0, 0.014]:
			b._binding("helm", [Vector3(x, -0.034, dz), Vector3(x, -0.087, dz - 0.009),
				Vector3(x, -0.155, dz - 0.031)], 0.005, Vector3.RIGHT * s, M, 0.0016)
	b.on(b.GUN)
	var G := {b.GUN: 1.0}
	# The two sling swivels, optic collar, guard ferrule and receiver pins.
	for at: Vector3 in [Vector3(0.022, 0, -0.061), Vector3(0.026, 0.034, -0.7)]:
		b.cyl("metal", 0.011, 0.011, 0.012, at, Vector3(0, 0, 90), G, 8)
	b.band("helm", Vector3(0, 0.134, -0.356), Vector3.FORWARD, Vector2.ONE * 0.023, 0.014, Vector3.UP, G)
	b.band("metal", Vector3(0, 0.058, -0.754), Vector3.FORWARD, Vector2(0.027, 0.03), 0.009, Vector3.UP, G, 4.0)
	for s: float in [-1, 1]:
		var side := Vector3.RIGHT * s
		_panel(b, "rubber", Vector3(s * 0.021, 0.015, -0.411), Vector2(0.058, 0.031), side, G, 0.002)
		_panel(b, "metal", Vector3(s * 0.023, 0.017, -0.399), Vector2(0.019, 0.01), side, G, 0.002)
		_panel(b, "metal", Vector3(s * 0.021, 0.019, -0.293), Vector2.ONE * 0.009, side, G, 0.003, 0.32)

# A folded gaiter. Tuck the first row into the face, draw the cloth up
# toward the ears, then gather it under the chin and into the collar.
static func wrap(b) -> void:
	const SIDES := 24
	# Height at the lip, half width, depth, forward offset and rise, in mm.
	const CUT := [[1635, 72, 81, 23, 15], [1638, 79, 90, 22, 16],
		[1634, 81, 91, 23, 16], [1628, 81, 91, 24, 15],
		[1624, 79, 88, 25, 15], [1612, 80, 89, 30, 16],
		[1605, 78, 87, 29, 15], [1602, 76, 84, 29, 14],
		[1593, 74, 85, 34, 12], [1579, 67, 83, 31, 7],
		[1564, 62, 76, 25, 6], [1553, 61, 68, 12, 1]]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for row: Array in CUT:
		for j in SIDES + 1:
			var a := TAU * j / SIDES - PI
			var side := sin(a)
			var y: float = row[0] + row[4] * (1.0 - maxf(cos(a), 0.0)) + side * 3.0 * sin(row[0] * 0.08)
			v.append(Vector3(-side * row[1], y, -cos(a) * row[2] - row[3]) * 0.001)
			uv.append(Vector2(a * 0.084, y * 0.001))
	b._closed_rows("strap", v, uv, SIDES)

static func face(b, look: Dictionary) -> void:
	b.body(b.HEAD)
	var H := {b.HEAD: 1.0}
	var masked: bool = look.get("masked", false)
	for s: float in [-1, 1]:
		# Lower lid, cheek plane and the fold under the brow.
		b._binding("skin", [Vector3(s * 0.015, 1.681, -0.099), Vector3(s * 0.026, 1.678, -0.099),
			Vector3(s * 0.041, 1.679, -0.093), Vector3(s * 0.054, 1.687, -0.083)], 0.004, Vector3.FORWARD, H, 0.002)
		b._binding("skin", [Vector3(s * 0.012, 1.695, -0.102), Vector3(s * 0.026, 1.698, -0.101),
			Vector3(s * 0.041, 1.699, -0.096), Vector3(s * 0.055, 1.696, -0.082)], 0.005, Vector3.FORWARD, H)
		if masked:
			# The rubber face seal and adjustable tabs behind the filters.
			b._binding("strap", [Vector3(0, 1.668, -0.13), Vector3(0.024 * s, 1.66, -0.121),
				Vector3(0.044 * s, 1.642, -0.112), Vector3(0.056 * s, 1.623, -0.102),
				Vector3(0.049 * s, 1.596, -0.089), Vector3(0.023 * s, 1.576, -0.105)], 0.009, Vector3(s, 0, -1), H, 0.004)
			var out := Vector3(s, 0, -0.54).normalized()
			var clip := Vector3(s * 0.072, 1.653, -0.062)
			_panel(b, "helm", clip, Vector2(0.025, 0.024), out, H, 0.004)
			_panel(b, "web", clip + out * 0.004, Vector2(0.016, 0.009), out, H, 0.003)
			# Pressed steel guard ribs over the dark filter intakes.
			var basis := Basis.from_euler(Vector3(78, -s * 34, 0) * PI / 180.0)
			var filter := Vector3(s * 0.056, 1.611, -0.119) - basis.y * 0.028
			for i in range(-2, 3):
				var lift := i * 0.006
				var end := sqrt(0.016 * 0.016 - lift * lift)
				var mid := filter + basis.z * lift
				b._binding("helm", [mid - basis.x * end, mid - basis.y * 0.002, mid + basis.x * end], 0.0028, -basis.y, H, 0.0016)
	if masked:
		_panel(b, "helm", Vector3(0, 1.618, -0.143), Vector2(0.044, 0.046), Vector3.FORWARD, H, 0.004, 0.34)
		_panel(b, "dark", Vector3(0, 1.618, -0.147), Vector2(0.038, 0.041), Vector3.FORWARD, H, 0.001, 0.32)
	if look.get("headgear", 0) == 2:
		if look.get("cap", 0) == 0:
			for s: float in [-1, 1]:
				b._binding("cover", [Vector3(s * 0.053, 1.747, -0.088), Vector3(s * 0.052, 1.785, -0.077),
					Vector3(s * 0.032, 1.816, -0.048), Vector3(0, 1.829, 0)], 0.004, Vector3.FORWARD, H)
		return
	for s: float in [-1, 1]:
		# Cloth retainers wrap over the helmet band. The goggle webbing
		# runs from the frame back to the temple fastener.
		var side := Vector3.RIGHT * s
		var radial := Vector3(s * 0.68, 0, -0.73)
		var c := Vector3(s * 0.074, 1.755, -0.098)
		if look.get("goggles", false):
			b._binding("strap", [Vector3(s * 0.083, 1.78, -0.11), Vector3(s * 0.099, 1.773, -0.076),
				Vector3(s * 0.112, 1.762, -0.048), Vector3(s * 0.113, 1.752, -0.029)], 0.025, side, H, 0.004)
			_panel(b, "helm", Vector3(s * 0.097, 1.773, -0.087), Vector2(0.018, 0.031), radial, H)
		else:
			_panel(b, "cover", c, Vector2(0.019, 0.034), radial, H, 0.005, 0.11)
		b._binding("web", [Vector3(s * 0.093, 1.767, 0.052), Vector3(s * 0.106, 1.749, 0.05),
			Vector3(s * 0.105, 1.731, 0.054), Vector3(s * 0.102, 1.717, 0.057)], 0.016, side, H, 0.003)
		_panel(b, "metal", Vector3(s * 0.077, 1.622, -0.048), Vector2(0.015, 0.016), side, H, 0.003)
		if look.get("ears", false):
			_panel(b, "gear", Vector3(s * 0.124, 1.669, 0), Vector2(0.035, 0.044), side, H, 0.005, 0.35)
			b.cyl("metal", 0.007, 0.007, 0.008, Vector3(s * 0.13, 1.67, -0.009), Vector3(0, 0, 90), H, 8)
	if look.get("ears", false):
		var end := Vector3(-0.052, 1.641, -0.141 if masked else -0.109)
		b._binding("rubber", [Vector3(-0.127, 1.667, -0.011), Vector3(-0.116, 1.653, -0.052),
			Vector3(-0.09, 1.646, -0.094), end], 0.005, Vector3.FORWARD, H, 0.0026)
		b.rbox("rubber", Vector3(0.031, 0.014, 0.016), end, Vector3(0, -23, 0), 2.6, H)

# Bake broad contact shading once into each cached piece. A wet hem,
# shadow under the yoke and soot round the eye sockets stay on the cloth
# and skin as the soldier moves, including in rooms without direct light.
const TINTED := ["cloth", "gear", "web", "cover", "helm", "strap", "glove", "skin", "lens"]

static func shade(piece: Dictionary) -> void:
	for mat in TINTED:
		if not piece.has(mat):
			continue
		var surface: Array = piece[mat]
		var v: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
		var colors := PackedColorArray()
		colors.resize(v.size())
		for i in v.size():
			var p := v[i]
			var y := p.y
			var x := absf(p.x)
			var c := Color.WHITE
			var light := 0.89 + 0.11 * n[i].y
			if mat == "skin":
				var eye := Vector2((x - 0.034) / 0.036, (y - 1.688) / 0.023).length()
				var front := smoothstep(0.035, 0.078, -p.z)
				var sockets := (1.0 - smoothstep(0.32, 1.2, eye)) * front
				var jaw := (1.0 - smoothstep(1.606, 1.642, y)) * front
				var cheek := (1.0 - smoothstep(0.0, 0.025, absf(y - 1.657))) * front
				var lip := (1.0 - smoothstep(0.003, 0.009, absf(y - 1.618))) * (1.0 - smoothstep(0.012, 0.025, x)) * front
				c = c.lerp(Color(0.68, 0.73, 0.78), jaw)
				c = c.lerp(Color(1.0, 0.76, 0.66), cheek)
				c = c.lerp(Color(0.8, 0.57, 0.51), lip)
				c = c.lerp(Color(0.35, 0.33, 0.34), sockets)
				light *= 0.55 + 0.45 * smoothstep(1.548, 1.605, y)
				light *= 1.0 - 0.44 * smoothstep(1.676, 1.718, y)
			elif mat == "lens":
				c = Color(0.34, 0.45, 0.51).lerp(Color.WHITE, smoothstep(1.762, 1.79, y))
			elif y < 0.95:
				var stain := 1.0 - smoothstep(0.14, 0.43, y + 0.034 * sin(p.x * 83.0 + p.z * 35.0))
				c = c.lerp(Color(0.74, 0.65, 0.55), stain)
				if mat == "cloth":
					light *= 1.0 - 0.32 * smoothstep(0.77, 0.95, y)
					light *= 0.69 + 0.31 * smoothstep(0.0, 0.052, x)
					light *= 0.72 + 0.28 * smoothstep(0.045, 0.112, absf(y - 0.518))
			elif mat == "gear" or mat == "cloth":
				var pocket := (1.0 - smoothstep(0.09, 0.159, absf(y - 1.216)))
				var side := smoothstep(0.126, 0.19, x) * (1.0 - smoothstep(0.205, 0.242, x))
				light *= 1.0 - 0.35 * side * pocket
				light *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 0.06, absf(y - 1.06)))
				if y > 1.5:
					light *= 0.78 + 0.22 * smoothstep(1.555, 1.793, y)
			colors[i] = Color(c.r * light, c.g * light, c.b * light, 1.0)
		surface[Mesh.ARRAY_COLOR] = colors
