extends RefCounted
# Heavy assault kit. All dimensions on the cross sections are millimetres
# on the unscaled rig. Each piece stays on its original wear and damage layer.
const Line = preload("res://scripts/line_kit.gd")
const FRONT := Vector3.FORWARD
const END := Vector3(90, 0, 0)
const SIDE := Vector3(0, 0, 90)

# Bake wear once per cached mesh, before LOD generation. Reuse the infantry
# cloth shading. On metal, use the bend across each edge to distinguish an
# exposed rolled lip from a recessed seam. Sample in rest space so the
# finish stays fixed as the shoulders, knees and weapon move.
static func shade(piece: Dictionary) -> void:
	Line.shade(piece)
	for slot in ["helm", "gear", "gun", "metal", "mark", "armour", "plate"]:
		if not piece.has(slot):
			continue
		var surface: Array = piece[slot]
		var v: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		var bend := PackedFloat32Array()
		bend.resize(v.size())
		for i in idx.size():
			var a := idx[i]
			var b := idx[i - 2 if i % 3 == 2 else i + 1]
			var d := v[b] - v[a]
			var turn := (n[b] - n[a]).dot(d.normalized()) * (1.0 - smoothstep(0.012, 0.064, d.length()))
			if absf(turn) > absf(bend[a]):
				bend[a] = turn
			if absf(turn) > absf(bend[b]):
				bend[b] = turn
		var colors := PackedColorArray()
		colors.resize(v.size())
		for i in v.size():
			var p := v[i]
			var streak := sin(p.dot(Vector3(53, 19, 28))) * cos(p.dot(Vector3(31, 91, 21)))
			var dirt := sin(p.dot(Vector3(9, 43, 18))) * cos(p.dot(Vector3(24, 21, 53)))
			var light := 0.8 + n[i].y * 0.085 + 0.051 * dirt + 0.036 * streak
			var worn := smoothstep(0.22, 0.98, bend[i]) * (0.68 + 0.32 * streak)
			light += 0.27 * worn - 0.21 * smoothstep(0.1, 0.7, -bend[i])
			var dust := 1.0 - smoothstep(0.15, 0.51, p.y + 0.03 * streak)
			var tint := Color.WHITE.lerp(Color(0.91, 0.82, 0.72), dust)
			colors[i] = Color(tint.r * light, tint.g * light, tint.b * light)
		surface[Mesh.ARRAY_COLOR] = colors

# Press a curved plate over the padding, top to bottom. Each section sets
# height, half span, face depth and how far the sides turn back.
static func _press(b, mat: String, x: float, rows: Array, w: Dictionary, lip := 0.005) -> void:
	const CUT := [1.0, 0.967, 0.86, 0.64, 0.32, 0.0, -0.32, -0.64, -0.86, -0.967, -1.0]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var per := []
	var weight: Array = b._bw(w)
	for r: Array in rows:
		for t: float in CUT:
			var dx: float = 0.001 * r[1] * t
			var z: float = 0.001 * (r[2] + r[3] * t * t) + lip * smoothstep(0.96, 1.0, absf(t))
			v.append(Vector3(x + dx, r[0] * 0.001, z))
			uv.append(Vector2(x + dx + 0.017 * t, r[0] * 0.001 + 0.15 * z))
			per.append(weight)
	b._closed_rows(mat, v, uv, CUT.size() - 1, per, false)

# Deep-drawn shells. Roll the last ring under to meet the liner. Shoulder
# sections drop away from the neck, keeping clearance for head turns.
# Rows give height, X and Z radii, Z offset, rise at the front, then
# distance from the midline for a left or right shoulder piece.
static func _shell(b, mat: String, rows: Array, w: Dictionary, side := 0.0, sides := 24) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var per := []
	var weight: Array = b._bw(w)
	var arc := 0.0
	var last := Vector2(rows[0][0], rows[0][1])
	for r: Array in rows:
		var now := Vector2(r[0], r[1])
		arc += last.distance_to(now) * 0.001
		last = now
		for j in sides + 1:
			var a := TAU * j / sides - PI
			var u: float = -b._spow(sin(a), 0.83)
			var f: float = b._spow(cos(a), 0.86)
			var dx: float = u * r[1]
			var y: float = r[0] - side * dx * 0.29 + r[4] * f
			v.append(Vector3(side * (r[5] if side != 0 else 0) + dx, y, r[3] - f * r[2]) * 0.001)
			uv.append(Vector2(a * 0.129, arc))
			per.append(weight)
	b._closed_rows(mat, v, uv, sides, per)

static func _stud(b, at: Vector3, w: Dictionary, radius := 0.008) -> void:
	b.cyl("rubber", radius * 1.32, radius * 1.32, 0.004, at, END, w, 10)
	b.cyl("metal", radius, radius, 0.006, at + FRONT * 0.002, END, w, 6)

static func helmet(b, elite: bool, gas: bool) -> void:
	var h := {b.HEAD: 1.0}
	# The visor and its hardware share the pitch of the entire helmet.
	_shell(b, "helm", [[135, 1, 1, 2, 0], [134, 34, 40, 2, 0], [126, 68, 77, 1, 0], [108, 100, 109, 2, 0],
		[79, 122, 133, 4, 2], [49, 132, 148, 4, 4], [26, 138, 155, 4, 7], [15, 142, 161, 3, 10],
		[9, 142, 161, 3, 10], [8, 132, 143, 4, 10]], h, 0.0, 32)
	_shell(b, "rubber", [[13, 141, 159, 3, 10], [8, 144, 163, 3, 10], [2, 144, 163, 3, 10],
		[0, 136, 148, 4, 10]], h)
	_shell(b, "strap", [[55, 131, 147, 4, 2], [51, 135, 151, 4, 3], [29, 141, 158, 4, 6], [26, 137, 154, 4, 6]], h)
	if elite:
		# Paint follows the crown all the way round to the nape.
		b._binding("mark", [Vector3(0, 0.036, -0.155), Vector3(0, 0.058, -0.147), Vector3(0, 0.083, -0.131),
			Vector3(0, 0.111, -0.108), Vector3(0, 0.129, -0.077), Vector3(0, 0.137, -0.04), Vector3(0, 0.138, 0),
			Vector3(0, 0.136, 0.042), Vector3(0, 0.128, 0.08), Vector3(0, 0.109, 0.113),
			Vector3(0, 0.079, 0.14), Vector3(0, 0.047, 0.157)], 0.028, FRONT, h, 0.002)
	else:
		Line._panel(b, "gun", Vector3(0, 0.063, -0.142), Vector2(0.055, 0.038), Vector3(0, 0.45, -1).normalized(), h, 0.007)
		for s: float in [-1, 1]:
			_stud(b, Vector3(s * 0.017, 0.062, -0.151), h, 0.0045)
	for s: float in [-1, 1]:
		# Forked visor hinge, retaining bolt and padded ear seal.
		b.rbox("rubber", Vector3(0.047, 0.117, 0.102), Vector3(s * 0.128, -0.036, 0), Vector3(-10, 0, 0), 2.9, h)
		for r in [["helm", 0.046, 0.15], ["gun", 0.033, 0.157], ["metal", 0.016, 0.164], ["rubber", 0.008, 0.169]]:
			b.cyl(r[0], r[1], r[1], 0.012, Vector3(s * r[2], -0.019, -0.008), SIDE, h, 12)
		b._binding("gun", [Vector3(s * 0.152, -0.02, -0.021), Vector3(s * 0.145, 0.006, -0.064),
			Vector3(s * 0.12, 0.014, -0.111), Vector3(s * 0.082, 0.012, -0.144)], 0.026, Vector3(s, 0, -0.4), h, 0.006)
		b._binding("strap", [Vector3(s * 0.145, -0.043, 0.02), Vector3(s * 0.115, -0.057, 0.092),
			Vector3(s * 0.063, -0.064, 0.146), Vector3(0, -0.064, 0.153)], 0.02, Vector3.BACK, h, 0.004)
	if gas:
		return
	_shell(b, "rubber", [[7, 131, 147, 6, 0], [-57, 132, 143, 8, 0], [-102, 113, 125, 14, -9], [-112, 94, 110, 10, -9]], h)
	_press(b, "helm", 0, [[12, 102, -162, 48], [2, 128, -168, 84], [-42, 124, -166, 81],
		[-78, 110, -172, 76], [-118, 75, -158, 35], [-127, 54, -135, 24]], h)
	# Sloped bridge over a deeply set strip of amber glass.
	_press(b, "gear", 0, [[26, 81, -156, 19], [18, 107, -177, 47], [7, 124, -189, 75],
		[-4, 120, -190, 72], [-9, 110, -170, 59]], h)
	# Join the two halves across the bridge. A continuous slit on the
	# standard mask, angled glass under the first rank's brow.
	var inner := -0.041 if elite else -0.025
	var outer := -0.012 if elite else -0.025
	var mid := (inner + outer) * 0.5
	for strip in [["dark", 0.033, -0.172], ["lens", 0.023, -0.176], ["ember", 0.012, -0.179]]:
		var z: float = strip[2]
		b._binding(strip[0], [Vector3(-0.085, outer, z + 0.025), Vector3(-0.044, mid, z + 0.005),
			Vector3(0, inner, z), Vector3(0.044, mid, z + 0.005), Vector3(0.085, outer, z + 0.025)], strip[1], FRONT, h, 0.0025)
	for s: float in [-1, 1]:
		_stud(b, Vector3(s * 0.094, -0.024, -0.129), h, 0.0055)
		b._binding("gun", [Vector3(s * 0.135, -0.037, -0.047), Vector3(s * 0.12, -0.065, -0.106),
			Vector3(s * 0.083, -0.087, -0.146), Vector3(s * 0.055, -0.118, -0.151)], 0.031, Vector3(s, 0, -1), h, 0.007)
		_stud(b, Vector3(s * 0.082, -0.087, -0.148), h, 0.007)
	_press(b, "gun", 0, [[-45, 15, -168, 3], [-58, 50, -181, 13], [-96, 56, -183, 17],
		[-119, 37, -167, 8], [-123, 28, -153, 7]], h)
	for j in 4:
		b.rbox("dark", Vector3(0.071 - 0.006 * j, 0.006, 0.011), Vector3(0, -0.067 - j * 0.011, -0.18), Vector3.ZERO, 5.0, h, false, 8, 4)
	b.body(b.HEAD)

static func respirator(b, h: Dictionary) -> void:
	helmet(b, false, true)
	for s: float in [-1, 1]:
		var axis := Vector3(s * 0.24, 0, -0.97)
		var at := Vector3(s * 0.05, 0, -0.148)
		b.cyl("rubber", 0.043, 0.045, 0.027, at - axis * 0.007, Vector3(90, -s * 14, 0), h, 18)
		b._binding("strap", [Vector3(s * 0.038, -0.072, -0.136), Vector3(s * 0.087, -0.053, -0.112),
			Vector3(s * 0.123, -0.025, -0.065)], 0.022, Vector3(s, 0, -0.6), h, 0.005)
	var dir := Vector3(0, -0.469, -0.883)
	for j in 3:
		b.cyl("rubber", 0.053, 0.053, 0.006, Vector3(0, -0.1, -0.17) + dir * (0.013 * j), Vector3(62, 0, 0), h, 20)
	for j in 5:
		b.rbox("gun", Vector3(0.063 - absf(j - 2) * 0.009, 0.004, 0.006), Vector3(0, -0.13, -0.226) + Vector3(0, 0.0088, -0.0047) * (j - 2), Vector3(-28, 0, 0), 4.0, h, false, 8, 4)
	b.body(b.HEAD)

static func carrier(b, elite: bool, drum: bool) -> void:
	var c := {b.CHEST: 1.0}
	var p := {b.PELVIS: 1.0}
	var sp := {b.SPINE: 1.0}
	# An aramid cover under the shaped breastplate, cut away at the arms.
	_press(b, "web", 0, [[1494, 118, -148, 28], [1445, 192, -191, 43], [1398, 210, -205, 51],
		[1260, 205, -203, 56], [1184, 171, -192, 43], [1160, 132, -156, 24]], c)
	_press(b, "gear", 0, [[1466, 108, -184, 22], [1448, 126, -206, 24], [1398, 176, -217, 30],
		[1270, 174, -216, 28], [1205, 135, -204, 23], [1197, 124, -187, 18]], c)
	_press(b, "helm", 0, [[1453, 99, -198, 15], [1434, 115, -215, 21], [1396, 149, -221, 24],
		[1273, 148, -220, 23], [1219, 114, -211, 18], [1213, 105, -198, 17]], c)
	b.rbox("gear", Vector3(0.405, 0.324, 0.063), Vector3(0, 1.316, 0.16), Vector3(3, 0, 0), 3.6, c)
	_shell(b, "web", [[1543, 116, 103, 12, -35], [1532, 136, 123, 12, -36], [1494, 183, 155, 10, -32],
		[1462, 202, 160, 7, -25], [1455, 181, 132, 6, -24]], c)
	_shell(b, "helm", [[1552, 133, 117, 12, -47], [1547, 146, 128, 13, -47], [1504, 169, 151, 8, -38],
		[1497, 167, 153, 8, -38], [1491, 147, 134, 8, -37]], c)
	# Padded standing collar fills the gap under the mask.
	_shell(b, "strap", [[1545, 103, 108, -2, -17], [1544, 124, 122, -1, -17],
		[1533, 133, 133, 0, -17], [1514, 139, 143, 0, -21], [1492, 153, 153, 0, -23]], c)
	_shell(b, "gear", [[1533, 129, 131, 0, -17], [1528, 135, 139, 0, -17],
		[1516, 140, 146, 0, -20], [1514, 132, 140, 0, -20]], c)
	for s: float in [-1, 1]:
		b._binding("strap", [Vector3(s * 0.173, 1.241, -0.191), Vector3(s * 0.189, 1.379, -0.174),
			Vector3(s * 0.167, 1.45, -0.151), Vector3(s * 0.148, 1.509, -0.098), Vector3(s * 0.153, 1.526, 0.011),
			Vector3(s * 0.156, 1.482, 0.131), Vector3(s * 0.141, 1.394, 0.175)], 0.049, FRONT, c, 0.009)
		b.rbox("rubber", Vector3(0.054, 0.062, 0.033), Vector3(s * 0.18, 1.405, -0.178), Vector3(-13, -s * 22, s * 10), 4.2, c)
		b.rbox("metal", Vector3(0.05, 0.012, 0.015), Vector3(s * 0.18, 1.409, -0.193), Vector3(-13, -s * 22, s * 10), 4.2, c)
		for y in [1.297, 1.391]:
			_stud(b, Vector3(s * 0.131, y, -0.204), c)
		# Stitched belt pouches, flap and pull tab, clear of the breech.
		var out := Vector3(s * 0.94, 0, 0.342)
		var at := Vector3(s * 0.213, 0.99, 0.049)
		b.rbox("web", Vector3(0.066, 0.134, 0.115), at, Vector3(0, -s * 20, 0), 3.8, p)
		b.rbox("cover", Vector3(0.073, 0.057, 0.124), at + Vector3.UP * 0.045, Vector3(0, -s * 20, 0), 4.0, p)
		Line._panel(b, "strap", at + out * 0.036, Vector2(0.03, 0.084), out, p, 0.005)
		Line._panel(b, "metal", at + out * 0.041, Vector2(0.024, 0.022), out, p, 0.004)
	for i in 3:
		var h := 1026 + 55 * i
		var z := -172 - 10 * i
		var waist := sp if i < 2 else {b.CHEST: 0.35, b.SPINE: 0.65}
		_press(b, "gear", 0, [[h + 44, 139, z + 15, 38], [h + 34, 179, z, 54], [h - 10, 165, z - 7, 48],
			[h - 16, 144, z - 6, 40], [h - 21, 131, z + 6, 32]], waist)
	if elite:
		for row in 2:
			for s: float in [-1, 1]:
				# Painted onto the curve, clear at a distance.
				var y := 1.349 - 0.053 * row
				b._binding("mark", [Vector3(s * 0.004, y, -0.224), Vector3(s * 0.061, y + 0.03, -0.22),
					Vector3(s * 0.115, y + 0.059, -0.209)], 0.025, FRONT, c, 0.003)
	else:
		var path := [Vector3(-0.152, 1.506, -0.093), Vector3(-0.157, 1.463, -0.174), Vector3(-0.111, 1.418, -0.228),
			Vector3(0.054, 1.235, -0.23), Vector3(0.126, 1.158, -0.196), Vector3(0.173, 1.104, -0.126)]
		b._binding("web", path, 0.068, FRONT, c, 0.007)
		for i in 4:
			var at := Vector3(-0.103, 1.41, -0.244).lerp(Vector3(0.056, 1.232, -0.244), i / 3.0)
			var axis := Vector3(0.75, 0.66, 0)
			var rot := Vector3(0, 0, -49)
			b.cyl("metal", 0.019, 0.019, 0.089, at, rot, c, 14)
			b.cyl("gun", 0.011, 0.018, 0.022, at + axis * 0.055, rot, c, 12)
			b.cyl("ember", 0.013, 0.014, 0.005, at + axis * 0.056, rot, c, 12)
			b.cyl("metal", 0.021, 0.021, 0.006, at - axis * 0.045, rot, c, 12)
			b.cyl("strap", 0.021, 0.021, 0.034, at - axis * 0.007, rot, c, 12)
	if drum:
		# Clamp the rear drum to the shelf on two webbing slings. Recess
		# the amber inspection window into the curved casing.
		b.cyl("gear", 0.2, 0.2, 0.34, Vector3(0, 1.3, 0.39), SIDE, c, 28)
		b.rbox("gun", Vector3(0.3, 0.05, 0.2), Vector3(0, 1.085, 0.296), Vector3.ZERO, 4.0, c)
		var normal := Vector3(0, 0.7071, 0.7071)
		var window := Vector3(0, 1.3, 0.39) + normal * 0.197
		Line._panel(b, "gun", window, Vector2(0.124, 0.048), normal, c, 0.009)
		Line._panel(b, "ember", window + normal * 0.0095, Vector2(0.087, 0.02), normal, c, 0.002)
		for i in 3:
			Line._panel(b, "gun", window + normal * 0.011 + Vector3.RIGHT * 0.023 * (i - 1), Vector2(0.005, 0.03), normal, c, 0.002)
		for s: float in [-1, 1]:
			b.cyl("metal", 0.204, 0.204, 0.021, Vector3(s * 0.152, 1.3, 0.39), SIDE, c, 28)
			b.rbox("gun", Vector3(0.04, 0.373, 0.047), Vector3(s * 0.127, 1.287, 0.193), Vector3.ZERO, 4.0, c)
			var strap := [Vector3(s * 0.127, 1.442, 0.174), Vector3(s * 0.109, 1.48, 0.256)]
			for j in 17:
				var angle := -0.39 + j * 0.217
				strap.append(Vector3(s * 0.101, 1.3 + cos(angle) * 0.205, 0.39 + sin(angle) * 0.205))
			# Width along the axle, depth along the curve.
			b._binding("web", strap, 0.012, Vector3.RIGHT, c, 0.018)
			var lock := Vector3(s * 0.101, 1.307, 0.596)
			Line._panel(b, "gun", lock, Vector2(0.051, 0.082), Vector3.BACK, c, 0.009)
			Line._panel(b, "metal", lock + Vector3.BACK * 0.009, Vector2(0.041, 0.028), Vector3.BACK, c, 0.006)
			var at := Vector3(s * 0.172, 1.30, 0.39)
			for r in [[0.17, 0.006], [0.15, 0.011], [0.081, 0.019]]:
				b.cyl("helm" if r[0] != 0.15 else "gear", r[0], r[0], 0.012, at + Vector3.RIGHT * s * r[1], SIDE, c, 22)
			for i in 6:
				var a := Vector2.from_angle(i * TAU / 6.0)
				b.cyl("metal", 0.009, 0.009, 0.012, at + Vector3(0.02 * s, 0.126 * a.x, 0.126 * a.y), SIDE, c, 6)
		return
	b.rbox("gun", Vector3(0.355, 0.324, 0.166), Vector3(0, 1.28, 0.236), Vector3.ZERO, 4.7, c)
	Line._panel(b, "helm", Vector3(0, 1.28, 0.316), Vector2(0.31, 0.272), Vector3.BACK, c, 0.012)
	for s: float in [-1, 1]:
		b._binding("web", [Vector3(s * 0.14, 1.48, 0.127), Vector3(s * 0.122, 1.423, 0.32),
			Vector3(s * 0.122, 1.155, 0.334), Vector3(s * 0.096, 1.09, 0.115)], 0.032, Vector3.BACK, c, 0.008)
		b.rbox("metal", Vector3(0.045, 0.032, 0.018), Vector3(s * 0.122, 1.355, 0.338), Vector3.ZERO, 4.0, c)
		if elite:
			for i in 2:
				b.rbox("mark", Vector3(0.096, 0.021, 0.007), Vector3(s * 0.045, 1.319 - 0.049 * i, 0.331), Vector3(0, 0, s * 28), 5.0, c)
	for i in 4:
		var x := (i - 1.5) * 0.072
		b.cyl("rubber", 0.033, 0.033, 0.048, Vector3(x, 1.431, 0.247), Vector3.ZERO, c, 12)
		b.cyl("metal", 0.023, 0.026, 0.064, Vector3(x, 1.473, 0.247), Vector3.ZERO, c, 16)
		b.cyl("gun", 0.015, 0.024, 0.023, Vector3(x, 1.516, 0.247), Vector3.ZERO, c, 14)
		b.cyl("ember", 0.015, 0.016, 0.006, Vector3(x, 1.524, 0.247), Vector3.ZERO, c, 12)

static func arm(b, s: float, ua: int, x: float, elite: bool) -> void:
	var u := {ua: 1.0}
	var f := {ua + 1: 1.0}
	var pad := {ua: 0.58, b.CHEST: 0.42}
	# A floating cap above the sleeve. Keep the lower skirt riding on the
	# humerus so that it can slide under the cap as he lifts the Maul.
	_shell(b, "rubber", [[1480, 100, 112, 2, 0, 255], [1449, 129, 143, 1, 0, 256],
		[1396, 127, 141, 3, 4, 256], [1392, 117, 129, 3, 4, 256]], pad, s)
	_shell(b, "gear", [[1443, 109, 117, 0, 0, 249], [1414, 122, 131, 0, 4, 249],
		[1359, 118, 124, 4, 5, 249], [1349, 113, 119, 4, 5, 249], [1347, 98, 106, 3, 4, 249]], u, s)
	_shell(b, "helm", [[1558, 8, 11, 0, 0, 238], [1555, 55, 64, 0, 0, 242], [1541, 92, 104, 0, 2, 247],
		[1513, 118, 133, 0, 6, 252], [1480, 133, 148, 0, 8, 255], [1415, 136, 149, 1, 12, 256],
		[1408, 133, 146, 1, 12, 256], [1405, 124, 137, 1, 12, 256]], pad, s)
	if elite:
		_shell(b, "gear", [[1586, 27, 27, 2, 0, 225], [1578, 82, 94, 1, 0, 244], [1558, 108, 122, 1, 0, 256],
			[1523, 132, 149, 1, 4, 264], [1477, 147, 161, 1, 7, 267], [1473, 122, 134, 1, 7, 267]], pad, s)
		_shell(b, "mark", [[1502, 141, 157, 1, 6, 266], [1481, 147, 162, 1, 7, 267]], pad, s)
	# Rolled rim, recessed shoulder channel and rear retaining strap.
	_shell(b, "gun", [[1429, 135, 148, 1, 11, 256], [1425, 137, 151, 1, 12, 256],
		[1416, 137, 151, 1, 12, 256], [1414, 132, 147, 1, 12, 256]], pad, s)
	if not elite:
		b._binding("gear", [Vector3(s * 0.329, 1.434, -0.129), Vector3(s * 0.342, 1.477, -0.108),
			Vector3(s * 0.333, 1.502, -0.081), Vector3(s * 0.316, 1.518, -0.038), Vector3(s * 0.313, 1.52, 0.005),
			Vector3(s * 0.323, 1.508, 0.06), Vector3(s * 0.335, 1.467, 0.108), Vector3(s * 0.321, 1.412, 0.133)],
			0.022, Vector3(s, 0.52, 0), pad, 0.005)
	for i in 3:
		var y := 1.405 + 0.019 * i
		Line._panel(b, "gun", Vector3(0.39 * s, y, 0), Vector2(0.079 - i * 0.009, 0.009),
			Vector3(s, 0.05, 0).normalized(), pad, 0.004)
	for face: float in [-1, 1]:
		b.cyl("rubber", 0.027, 0.027, 0.014, Vector3(s * 0.301, 1.422, face * 0.142), Vector3(90, -s * face * 16, 0), pad, 14)
		b.cyl("metal", 0.018, 0.018, 0.019, Vector3(s * 0.303, 1.422, face * 0.145), Vector3(90, -s * face * 16, 0), pad, 8)
	b.band("web", Vector3(x, 1.266, 0.009), Vector3.UP, Vector2(0.088, 0.089), 0.075, FRONT, u, 2.4)
	var out := Vector3.RIGHT * s
	var patch := Vector3(x + s * 0.085, 1.263, 0.008)
	Line._panel(b, "strap", patch, Vector2(0.104, 0.078), out, u, 0.008)
	if s < 0:
		Line.stamp(b, patch + out * 0.009, out, 0.057, u, "tape")
	else:
		Line._panel(b, "gun", patch + out * 0.009, Vector2(0.044, 0.056), out, u, 0.007)
		Line._panel(b, "web", patch + out * 0.015, Vector2(0.061, 0.034), out, u, 0.004)
	var elbow := {ua: 0.48, ua + 1: 0.52}
	b.rbox("web", Vector3(0.166, 0.164, 0.103), Vector3(x, 1.15, 0.054), Vector3.ZERO, 2.5, elbow)
	b.rbox("helm", Vector3(0.144, 0.141, 0.077), Vector3(x, 1.147, 0.079), Vector3.ZERO, 2.8, elbow)
	b.cyl("gear", 0.042, 0.041, 0.021, Vector3(x + s * 0.077, 1.148, 0.04), SIDE, elbow, 12)
	b.cyl("metal", 0.017, 0.017, 0.023, Vector3(x + s * 0.079, 1.148, 0.04), SIDE, elbow, 8)
	b.body(ua + 1)
	b.tube("gear", [Vector3(x, 1.108, 0.01), Vector3(x, 1.088, 0.009), Vector3(x, 1.035, 0.006),
		Vector3(x, 0.939, 0.002), Vector3(x, 0.916, 0), Vector3(x, 0.909, 0)],
		[Vector2(0.077, 0.072), Vector2(0.088, 0.084), Vector2(0.086, 0.081),
		Vector2(0.071, 0.067), Vector2(0.066, 0.063), Vector2(0.058, 0.057)], FRONT,
		[f, f, f, f, f, f], 2.55, true, true, 16, 1)
	for i in 2:
		var r := 0.075 + i * 0.016
		b.band("strap", Vector3(x, 0.941 + i * 0.131, 0.003 + i * 0.006), Vector3.UP, Vector2(r, r - 0.004), 0.032, FRONT, f, 2.6)
		Line._panel(b, "metal", Vector3(x + s * r, 0.941 + i * 0.131, 0.02), Vector2(0.045, 0.028), out, f, 0.005)
	b.rbox("helm", Vector3(0.032, 0.14, 0.106), Vector3(x + s * 0.079, 1.017, 0.007), Vector3(1, 0, -s * 7), 3.2, f)
	for z: float in [-0.025, 0.009, 0.043]:
		b._binding("gear", [Vector3(x + s * 0.089, 0.964, z), Vector3(x + s * 0.097, 1.009, z - 0.009),
			Vector3(x + s * 0.101, 1.062, z)], 0.012, out, f, 0.005)
	_press(b, "helm", x, [[1096, 44, -68, 10], [1071, 63, -88, 18], [973, 54, -81, 18], [936, 45, -72, 15], [929, 32, -58, 10]], f)

static func leg(b, s: float, th: int, x: float) -> void:
	var t := {th: 1.0}
	var shin := {th + 1: 1.0}
	var foot := {th + 2: 1.0}
	var out := Vector3.RIGHT * s
	b.band("web", Vector3(x, 0.722, 0), Vector3.UP, Vector2(0.123, 0.132), 0.058, FRONT, t)
	_press(b, "web", x, [[921, 74, -128, 18], [874, 103, -151, 44], [693, 91, -145, 43],
		[627, 68, -126, 25], [616, 46, -109, 21]], t)
	_press(b, "gear", x, [[907, 72, -145, 24], [864, 96, -165, 41], [713, 86, -156, 38],
		[651, 62, -139, 22], [643, 48, -128, 20]], t)
	for j in 2:
		var y := 0.699 + j * 0.052
		b._binding("helm", [Vector3(x - 0.068, y + 0.021, -0.131), Vector3(x - 0.041, y, -0.149),
			Vector3(x, y - 0.011, -0.157), Vector3(x + 0.041, y, -0.149),
			Vector3(x + 0.068, y + 0.021, -0.131)], 0.012, FRONT, t, 0.005)
	_press(b, "helm", x, [[964, 49, -147, 13], [937, 89, -169, 30], [875, 95, -174, 38],
		[820, 87, -171, 30], [805, 72, -159, 28]], t)
	for side: float in [-1, 1]:
		_stud(b, Vector3(x + side * 0.06, 0.907, -0.155), t)
	# The suspension web ties the hip plate to the belt.
	b._binding("strap", [Vector3(x * 0.82, 0.99, -0.145), Vector3(x, 0.95, -0.18), Vector3(x, 0.856, -0.176)], 0.039, FRONT, t, 0.005)
	b.rbox("metal", Vector3(0.05, 0.025, 0.014), Vector3(x, 0.903, -0.18), Vector3.ZERO, 4.0, t)
	var pouch := Vector3(x + s * 0.116, 0.775, 0.012)
	b.rbox("web", Vector3(0.065, 0.182, 0.139), pouch, Vector3(-6, 0, -s * 5), 3.5, t)
	b.rbox("cover", Vector3(0.073, 0.079, 0.145), pouch + Vector3(s * 0.006, 0.055, 0), Vector3(-6, 0, -s * 5), 3.3, t)
	Line._panel(b, "strap", pouch + out * 0.042, Vector2(0.03, 0.098), out, t, 0.006)
	b.body(th + 1)
	for h: float in [0.316, 0.441, 0.56]:
		b.band("strap", Vector3(x, h, 0.014 if h < 0.4 else 0), Vector3.UP, Vector2(0.094, 0.101), 0.039, FRONT, shin)
		Line._panel(b, "metal", Vector3(x + s * 0.09, h, -0.018), Vector2(0.04, 0.031), out, shin, 0.006)
	_press(b, "gear", x, [[460, 54, -110, 30], [422, 81, -121, 61], [332, 78, -109, 59],
		[258, 65, -114, 41], [243, 49, -111, 24], [241, 38, -95, 18]], shin)
	_press(b, "helm", x, [[435, 30, -115, 4], [409, 48, -126, 15], [332, 45, -115, 15],
		[272, 36, -118, 12], [260, 27, -115, 8]], shin)
	b.rbox("web", Vector3(0.181, 0.185, 0.101), Vector3(x, 0.514, -0.082), Vector3(-7, 0, 0), 2.7, shin)
	_press(b, "helm", x, [[599, 41, -110, 11], [581, 68, -139, 31], [538, 83, -154, 45],
		[485, 78, -152, 44], [441, 56, -137, 32], [433, 33, -116, 15]], shin)
	for y: float in [0.496, 0.537]:
		b._binding("gear", [Vector3(x - 0.065, y + 0.011, -0.126), Vector3(x - 0.04, y, -0.144), Vector3(x, y - 0.003, -0.154),
			Vector3(x + 0.04, y, -0.144), Vector3(x + 0.065, y + 0.011, -0.126)], 0.014, FRONT, shin, 0.004)
	var ankle := {th + 1: 0.48, th + 2: 0.52}
	b.tube("glove", [Vector3(x, 0.269, 0.002), Vector3(x, 0.216, 0.004), Vector3(x, 0.168, 0.005),
		Vector3(x, 0.108, 0.005), Vector3(x, 0.071, 0.009)],
		[Vector2(0.085, 0.092), Vector2(0.086, 0.093), Vector2(0.076, 0.085), Vector2(0.076, 0.089),
		Vector2(0.071, 0.086)], FRONT, [shin, shin, ankle, foot, foot], 2.5, false, true)
	b.band("web", Vector3(x, 0.237, 0), Vector3.UP, Vector2(0.092, 0.098), 0.041, FRONT, shin, 2.5)
	for i in 4:
		var y := 0.121 + 0.022 * i
		for k: float in [-1, 1]:
			b._binding("strap", [Vector3(x - 0.041 * k, y, -0.079), Vector3(x, y + 0.011, -0.094),
				Vector3(x + 0.041 * k, y + 0.022, -0.079)], 0.009, FRONT, ankle, 0.004)
	b.body(th + 2)
	b.frame = Transform3D(Basis.IDENTITY.scaled(Vector3(1.23, 1.12, 1.19)), Vector3(-0.23 * x, 0, 0))
	Line.boot(b, x, th + 2)
	for i in 6:
		b.rbox("rubber", Vector3(0.122, 0.018, 0.034), Vector3(x, 0.01, 0.065 - i * 0.048), Vector3.ZERO, 5.0, foot, false, 8, 4)
	_press(b, "gear", x, [[97, 45, -142, 7], [88, 58, -182, 23], [73, 63, -201, 32], [48, 64, -204, 38], [44, 57, -193, 28]], foot)
	b.body(th + 2)

# Turn the muzzle rim back down inside the bore. At close range there is
# real depth between the crown and the dark throat of each barrel.
static func _brake(b, g: Dictionary, x: float, radius: float) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var per := []
	var weight: Array = b._bw(g)
	const STEPS := 24
	for ring in [[1.026, 0.63], [1.048, 0.97], [1.058, 1.0], [1.068, 1.0], [1.072, 0.94],
			[1.158, 0.94], [1.165, 1.0], [1.187, 1.0], [1.195, 0.92], [1.195, 0.66],
			[1.188, 0.58], [1.18, 0.56], [1.086, 0.56]]:
		for i in STEPS + 1:
			var a := TAU * i / STEPS
			var r: float = ring[1] * radius
			v.append(Vector3(x + r * cos(a), r * sin(a), -ring[0]))
			uv.append(Vector2(a * radius, ring[0] + 0.29 * r))
			per.append(weight)
	b._closed_rows("gun", v, uv, STEPS, per)
	b.cyl("dark", radius * 0.58, radius * 0.58, 0.005, Vector3(x, 0, -1.094), END, g, 18)
	for z: float in [-1.092, -1.133]:
		for side: float in [-1, 1]:
			Line._panel(b, "dark", Vector3(x + side * radius * 0.89, 0, z), Vector2(0.024, 0.57 * radius), Vector3.RIGHT * side, g, 0.005)

static func maul(b, g: Dictionary, elite: bool) -> void:
	# Side plates, charging slide, pins and an overmoulded lifting handle.
	for s: float in [-1, 1]:
		var out := Vector3.RIGHT * s
		Line._panel(b, "gear", Vector3(s * 0.072, -0.028, -0.208), Vector2(0.373, 0.101), out, g, 0.009)
		Line._panel(b, "gun", Vector3(s * 0.081, -0.031, -0.205), Vector2(0.289, 0.057), out, g, 0.006)
		Line._panel(b, "dark", Vector3(s * 0.087, -0.029, -0.219), Vector2(0.19, 0.019), out, g, 0.002)
		for z: float in [-0.051, -0.355, -0.427]:
			b.cyl("metal", 0.011, 0.011, 0.016, Vector3(s * 0.078, -0.048, z), SIDE, g, 8)
		for i in 4:
			b.rbox("gun", Vector3(0.021, 0.042, 0.015), Vector3(0.073 * s, 0.043, -0.051 - 0.025 * i), Vector3(-23, 0, 0), 4.0, g, false, 8, 4)
	for z: float in [-0.132, -0.407]:
		b.cyl("gun", 0.029, 0.029, 0.028, Vector3(0, 0.2, z), END, g, 12)
		b.cyl("metal", 0.01, 0.01, 0.035, Vector3(0, 0.141, z), SIDE, g, 8)
	for i in 10:
		b.cyl("rubber", 0.023, 0.023, 0.014, Vector3(0, 0.2, -0.159 - 0.024 * i), END, g, 10)
	# The twin feed sits either side of the centreline on the elite.
	var width := 0.218 if elite else 0.12
	b.cyl("gear", 0.12, 0.12, width, Vector3(0, -0.2, -0.33), SIDE, g, 20)
	if elite:
		b.cyl("gun", 0.126, 0.126, 0.024, Vector3(0, -0.2, -0.33), SIDE, g, 20)
	for s: float in [-1, 1]:
		var at := Vector3(s * width * 0.5, -0.2, -0.33)
		b.cyl("gun", 0.116, 0.116, 0.012, at, SIDE, g, 20)
		b.cyl("gear", 0.095, 0.095, 0.018, at, SIDE, g, 20)
		b.cyl("gun", 0.05, 0.05, 0.027, at, SIDE, g, 16)
		b.cyl("metal", 0.022, 0.022, 0.033, at, SIDE, g, 8)
		for i in 6:
			var a := TAU * i / 6.0
			b.cyl("gun", 0.009, 0.009, 0.024, at + Vector3(0, 0.078 * cos(a), 0.078 * sin(a)), SIDE, g, 8)
	# The cooling ribs stand proud of the barrel. Leave the gaps open.
	b.cyl("gun", 0.084, 0.091, 0.066, Vector3(0, 0, -0.47), END, g, 20)
	b.cyl("metal", 0.087, 0.084, 0.016, Vector3(0, 0, -0.505), END, g, 20)
	b.cyl("dark", 0.052, 0.052, 0.462, Vector3(0, 0, -0.727), END, g, 20)
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		b.rbox("gun", Vector3(0.029, 0.018, 0.394), Vector3(0.062 * sin(a), 0.062 * cos(a), -0.718),
			Vector3(0, 0, rad_to_deg(-a)), 5.5, g, false, 8, 4)
	for z: float in [-0.523, -0.715, -0.911]:
		b.cyl("gun", 0.077, 0.077, 0.036, Vector3(0, 0, z), END, g, 20)
	b.cyl("metal", 0.046, 0.046, 0.12, Vector3(0, 0, -0.992), END, g, 20)
	b.cyl("gun", 0.063, 0.069, 0.02, Vector3(0, 0, -0.949), END, g, 18)
	_brake(b, g, 0, 0.069 if elite else 0.084)
	if elite:
		for s: float in [-1, 1]:
			var x := s * 0.13
			b.cyl("gun", 0.045, 0.054, 0.57, Vector3(x, 0, -0.767), END, g, 16)
			b.cyl("metal", 0.05, 0.05, 0.044, Vector3(x, 0, -0.741), END, g, 16)
			for z: float in [-0.553, -0.916]:
				b.cyl("gear", 0.061, 0.061, 0.056, Vector3(x, 0, z), END, g, 16)
				b.rbox("gear", Vector3(0.086, 0.082, 0.053), Vector3(s * 0.076, 0, z), Vector3.ZERO, 5.0, g)
				b.cyl("metal", 0.013, 0.013, 0.089, Vector3(0.077 * s, 0, z), Vector3.ZERO, g, 8)
			_brake(b, g, x, 0.059)
