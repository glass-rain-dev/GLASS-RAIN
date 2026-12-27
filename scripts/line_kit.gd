extends RefCounted
# The three line infantry kits. All dimensions are in the builder's rest
# space. Details are batched and skinned with the garment they belong to.

# Hold the rear of the handguard with the wrist trailing the fingers.
# The arm solver can then reach the same grip at low port and on aim.
const SUPPORT := [Vector3(0.0, 0.058, -0.535), Vector3(-0.35, 0.23, -0.91), Vector3(-0.55, -0.83, 0.0)]

# A continuous ripstop weave for the carrier and gaiter. The doubled yarn
# catches light on its raised edge while the narrow channel between strands
# collects grime. Use one tile across all the cached uniforms.
static func ripstop() -> Dictionary:
	const SIZE := 256
	var fabric := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var height := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var rough := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4807
	for y in SIZE:
		for x in SIZE:
			var grain := rng.randf_range(-0.045, 0.045)
			var warp := cos(TAU * x / 4.0)
			var weft := cos(TAU * y / 4.0)
			var twill := lerpf(warp, weft, 0.5 + 0.48 * sin(TAU * (x + y) / 16.0))
			var rib := maxi(x % 32, y % 32)
			var thread := 1.0 if rib in [28, 30] else (-0.65 if rib in [27, 29, 31] else 0.0)
			var crease := sin(TAU * (2 * x + y) / SIZE + 1.4 * sin(TAU * y / SIZE))
			var fold := smoothstep(0.55, 1.0, crease) * (0.5 + 0.5 * cos(TAU * x / SIZE))
			var shade := 0.85 + 0.045 * twill + 0.078 * thread + grain - 0.15 * fold
			fabric.set_pixel(x, y, Color(shade, shade, shade - 0.02 * fold))
			var h := 0.54 + 0.028 * twill + 0.052 * thread + grain * 0.6 - 0.17 * fold
			height.set_pixel(x, y, Color(h, h, h))
			rough.set_pixel(x, y, Color(0.90 + 0.06 * twill + grain - thread * 0.10, 0, 0))
	height.bump_map_to_normal_map(1.65)
	for im: Image in [fabric, height, rough]:
		im.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(fabric), "normal": ImageTexture.create_from_image(height),
		"rough": ImageTexture.create_from_image(rough)}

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

# Same cut as extras/redoubt/redoubt-stamp.svg. Split at the centre rib
# so the two pyramid faces are empty and the patch shows through.
static func stamp_geometry(at: Vector3, out: Vector3, height: float) -> Dictionary:
	const HALF := [Vector2(16, 270), Vector2(116, 270), Vector2(294, 108), Vector2(258, 382),
		Vector2(352, 540), Vector2(280, 540), Vector2(344, 622), Vector2(228, 756), Vector2(164, 796),
		Vector2(80, 922), Vector2(16, 922), Vector2(16, 760), Vector2(224, 692), Vector2(16, 336)]
	var right := Vector3.UP.cross(out)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for s: float in [-1, 1, 0]:
		var shape := PackedVector2Array()
		if s == 0:
			shape = PackedVector2Array([Vector2(-16, 270), Vector2(16, 270), Vector2(16, 922), Vector2(-16, 922)])
		else:
			for pt: Vector2 in HALF:
				shape.append(Vector2(s * pt.x, pt.y))
		var start := v.size()
		for pt in shape:
			var xy := Vector2(pt.x, 515.0 - pt.y) * (height / 814.0)
			v.append(at + right * xy.x + Vector3.UP * xy.y)
			uv.append(xy)
			n.append(out)
		for k in Geometry2D.triangulate_polygon(shape):
			idx.append(start + k)
	return {vertices = v, normals = n, uv = uv, indices = idx}

static func stamp(b, at: Vector3, out: Vector3, height: float, w: Dictionary, ink := "rubber") -> void:
	var mark := stamp_geometry(at, out, height)
	b._emit(ink, b.frame, mark.vertices, mark.normals, mark.uv, mark.indices, w)

static func _keeper(b, at: Vector3, out: Vector3, w: Dictionary, width := 0.036) -> void:
	_panel(b, "helm", at, Vector2(width + 0.014, 0.044), out, w, 0.008)
	_panel(b, "rubber", at + out * 0.008, Vector2(width + 0.004, 0.033), out, w, 0.002)
	_panel(b, "web", at + out * 0.010, Vector2(width, 0.021), out, w, 0.003, 0.1)

# Taper a soft magazine pocket round its load, then pinch it at the
# binding. The rounded gusset and the flap share the same waist weights.
static func pouch(b, x: float) -> void:
	var mid := {b.SPINE: 0.4, b.CHEST: 0.6}
	var base := {b.SPINE: 0.58, b.CHEST: 0.42}
	var top := {b.SPINE: 0.3, b.CHEST: 0.7}
	var z := -0.152 + absf(x) * 0.035
	b.tube("web", [Vector3(x, 1.219, z), Vector3(x, 1.204, z), Vector3(x, 1.183, z),
			Vector3(x, 1.159, z), Vector3(x, 1.122, z), Vector3(x, 1.098, z + 0.004)],
		[Vector2(0.036, 0.021), Vector2(0.041, 0.03), Vector2(0.04, 0.028),
			Vector2(0.039, 0.029), Vector2(0.041, 0.03), Vector2(0.038, 0.024)],
		Vector3.FORWARD, [top, top, mid, mid, base, base], 3.5, true, true, 10, 1)
	b._binding("web", [Vector3(x - 0.037, 1.119, z - 0.019), Vector3(x - 0.029, 1.101, z - 0.024),
		Vector3(x, 1.096, z - 0.025), Vector3(x + 0.029, 1.101, z - 0.024), Vector3(x + 0.037, 1.119, z - 0.019)],
		0.006, Vector3.FORWARD, base, 0.0025)

# A continuous shoulder cup and its underturned rim. It stays on the
# upper arm so its lower edge can pass the chest straps when aiming.
static func shoulder(b, s: float, x: float, U: Dictionary) -> void:
	var at := x + s * 0.006
	b.tube("gear", [Vector3(x, 1.51, 0), Vector3(at, 1.49, 0), Vector3(at, 1.461, 0),
			Vector3(at, 1.433, 0), Vector3(at, 1.417, 0), Vector3(at, 1.411, 0)],
		[Vector2(0.045, 0.05), Vector2(0.064, 0.067), Vector2(0.076, 0.079),
			Vector2(0.081, 0.083), Vector2(0.081, 0.082), Vector2(0.075, 0.077)],
		Vector3.FORWARD, [U, U, U, U, U, U], 2.12, true, false, 16, 1)
	b.band("strap", Vector3(at, 1.417, 0), Vector3.UP, Vector2(0.082, 0.084), 0.011, Vector3.FORWARD, U, 2.15)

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
	_panel(b, "web", Vector3(0, 1.408, -0.175), Vector2(0.163, 0.081), front, C, 0.006)
	_panel(b, "strap", Vector3(0, 1.408, -0.181), Vector2(0.145, 0.068), front, C, 0.004)
	stamp(b, Vector3(0, 1.408, -0.186), front, 0.051, C, "tape")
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
		# The tails below the compression buckles hang clear of the bag.
		var pin := Vector3(x, base + 0.038, back + 0.006)
		var len := 0.132 + 0.014 * s
		var tie: int = b.flex_start("strap")
		b._binding("strap", [pin, pin + Vector3(0, -0.031, 0.009), pin + Vector3(s * 0.003, -0.077, 0.012),
			pin + Vector3(s * 0.013, -len, 0.021)], 0.021, Vector3.BACK, C, 0.0025)
		b.flex_end("strap", tie, 4, pin.y, -len)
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

# Shoe last in horizontal sections. A broad toe, narrow arch and raised
# instep meet the tongue, with the welt sitting just above the tread.
static func boot(b, x: float, foot: int) -> void:
	const CUT := [[144, 47, 66, 55], [124, 54, 70, 83], [108, 58, 74, 109],
		[99, 60, 76, 139], [91, 62, 78, 174], [77, 63, 79, 192],
		[56, 64, 80, 198], [36, 64, 81, 199], [32, 61, 79, 195]]
	const SIDES := 28
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for row: Array in CUT:
		for j in SIDES + 1:
			var a := TAU * j / SIDES - PI
			var u: float = b._spow(sin(a), 0.69)
			var f: float = 0.5 + 0.5 * b._spow(cos(a), 0.72)
			var z := lerpf(row[2], -row[3], f)
			var arch := 1.0 - smoothstep(0.0, 62.0, absf(z + 0.8))
			var width: float = row[1] - 6.0 * arch - 4.0 * (1.0 - f)
			v.append(Vector3(x - (width * u - 2.5 * signf(x) * f) * 0.001, 0.001 * row[0], 0.001 * z))
			uv.append(Vector2(0.097 * a, (row[0] - z * 0.3) * 0.001))
	b._closed_rows("glove", v, uv, SIDES)
	var F := {foot: 1.0}
	b.rbox("strap", Vector3(0.132, 0.015, 0.294), Vector3(x, 0.04, -0.056), Vector3.ZERO, 4.0, F, false, 16, 6)
	b.rbox("rubber", Vector3(0.135, 0.03, 0.298), Vector3(x, 0.025, -0.056), Vector3.ZERO, 4.6, F, false, 16, 6)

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


# Close-talk radio cup on a sprung boom. It sits just off the lips,
# leaving the sides of the nose, jaw and chin exposed.
static func microphone(b, officer: bool) -> void:
	var H := {b.HEAD: 1.0}
	var pivot := Vector3(-0.112, 1.658, -0.008) if officer else Vector3(-0.127, 1.668, -0.01)
	b.cyl("gun", 0.011, 0.01, 0.012, pivot, Vector3(0, 0, 90), H, 10)
	b._binding("rubber", [pivot, pivot + Vector3(0, -0.016, -0.024),
		Vector3(-0.101, 1.62, -0.072), Vector3(-0.068, 1.611, -0.111),
		Vector3(-0.029, 1.619, -0.129)], 0.009, Vector3.UP, H, 0.004)
	var at := Vector3(-0.004, 1.628, -0.129)
	b.rbox("rubber", Vector3(0.076, 0.055, 0.038), at, Vector3(-17, -6, 0), 2.6, H, false, 16, 8)
	b.rbox("gun", Vector3(0.06, 0.042, 0.02), at + Vector3(0.001, 0, -0.014), Vector3(-17, -6, 0), 3.0, H)
	for i in range(-2, 3):
		b.rbox("dark", Vector3(0.032 - 0.003 * absf(i), 0.003, 0.004), at + Vector3(0.002, i * 0.006, -0.025 - 0.0017 * i),
			Vector3(-17, -6, 0), 2.8, H)

# A bowed splinter guard attached to the helmet by two side arms.
# It narrows above the vents so the cheekbones remain visible.
static func guard(b, runner: bool) -> void:
	const SIDES := 16
	const CUT := [[1665, 16, 136, 8], [1667, 18, 137, 9], [1655, 36, 143, 19],
		[1638, 52, 145, 31], [1624, 64, 144, 48], [1605, 68, 140, 53],
		[1589, 52, 128, 41], [1580, 33, 108, 19]]
	var H := {b.HEAD: 1.0}
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for row: Array in CUT:
		for j in SIDES + 1:
			var t := 1.0 - 2.0 * j / SIDES
			var x: float = row[1] * t
			var y: float = row[0] + (5.0 if row[0] < 1632 else -5.0) * t * t
			var depth: float = row[2] - row[3] * t * t
			v.append(Vector3(x, y, -depth) * 0.001)
			uv.append(Vector2(x, y) * 0.001)
	b._closed_rows("helm", v, uv, SIDES, [], false)
	for s: float in [-1, 1]:
		var arm := [Vector3(s * 0.048, 1.621, -0.114), Vector3(s * 0.067, 1.622, -0.091),
			Vector3(s * 0.086, 1.635, -0.055), Vector3(s * (0.105 if runner else 0.095), 1.667, -0.028),
			Vector3(s * 0.104, 1.721, -0.034)]
		b._binding("helm", arm, 0.033 if runner else 0.018, Vector3(s, 0, -0.3), H, 0.005)
		b.cyl("metal", 0.005, 0.005, 0.014, arm[2], Vector3(0, 0, 90), H, 10)
		b._binding("rubber", [Vector3(0, 1.667, -0.137), Vector3(s * 0.018, 1.662, -0.128),
			Vector3(s * 0.036, 1.65, -0.124), Vector3(s * 0.052, 1.633, -0.114),
			Vector3(s * 0.064, 1.629, -0.096)], 0.004, Vector3.FORWARD, H, 0.002)
	if runner:
		b._binding("gun", [Vector3(-0.076, 1.619, -0.078), Vector3(-0.062, 1.598, -0.104),
			Vector3(-0.035, 1.587, -0.119), Vector3(0, 1.586, -0.131), Vector3(0.035, 1.587, -0.119),
			Vector3(0.062, 1.598, -0.104), Vector3(0.076, 1.619, -0.078)], 0.019, Vector3.FORWARD, H, 0.006)
	for j in (3 if runner else 4):
		var y := 1.642 - j * 0.011
		var z := -0.146 + maxf(0.0, j - 1) * 0.0016
		b._binding("dark", [Vector3(-0.031, y, z + 0.011), Vector3(-0.016, y, z + 0.003),
			Vector3(0, y, z), Vector3(0.016, y, z + 0.003), Vector3(0.031, y, z + 0.011)],
			0.005, Vector3.FORWARD, H, 0.002)

static func wrap(b, tied: bool) -> void:
	const SIDES := 32
	# A fitted gaiter rises over the bridge. The hem disappears under
	# the scarf, with the bias folds gathering on either side of the jaw.
	const CUT := [[1669, 76, 93, 12, -7], [1671, 82, 98, 12, -7],
		[1667, 84, 99, 12, -8], [1655, 84, 99, 13, -5],
		[1643, 85, 98, 18, -2], [1636, 83, 95, 20, -2],
		[1625, 83, 99, 21, 3], [1614, 81, 97, 22, 6],
		[1607, 80, 95, 22, 9], [1602, 81, 99, 23, 8],
		[1591, 78, 94, 24, 6], [1576, 72, 91, 23, 6],
		[1564, 66, 83, 20, 5], [1543, 65, 74, 12, 1]]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for row: Array in CUT:
		for j in SIDES + 1:
			var a := TAU * j / SIDES - PI
			var side := sin(a)
			var front := maxf(cos(a), 0.0)
			var pleat := sin(row[0] * 0.112 + 4.2 * side)
			var bridge := pow(front, 13.0) * smoothstep(1614, 1653, row[0])
			var y: float = row[0] + row[4] * (1.0 - front) + side * 4.0 * pleat + 4.5 * bridge
			if tied:
				# The tied scarf falls away from the cheekbones and gathers at one side.
				y -= (14.0 * absf(side) + 6.0 * side) * smoothstep(1550, 1670, row[0])
			var depth: float = cos(a) * (row[2] + 2.0 * pleat) + row[3] + 23.0 * bridge
			v.append(Vector3(-side * row[1], y, -depth) * 0.001)
			uv.append(Vector2(a * 0.084, y * 0.001))
	b._closed_rows("web" if tied else "cover", v, uv, SIDES)
	var H := {b.HEAD: 1.0}
	var seam := []
	for j in range(9, 24):
		seam.append(v[SIDES + 1 + j] + Vector3.FORWARD * 0.001)
	b._binding("cloth" if tied else "web", seam, 0.004, Vector3.FORWARD, H, 0.002)

# Both eyes share a little lit texture. The iris is drawn at full diameter
# and cropped by the eyelids, so the neutral gaze never becomes a pair of dots.
static var _eyes: ImageTexture
static func eyes() -> ImageTexture:
	if _eyes:
		return _eyes
	var im := Image.create(128, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 128:
			var p := Vector2(x - 63.5, y - 29.0) / 25.0
			var r := p.length()
			var fibre := sin(p.angle() * 32.0 + 3.0 * r) * 0.034
			var iris := Color(0.23 + fibre, 0.20 + fibre, 0.148 + fibre)
			iris = iris.lerp(Color("171715"), smoothstep(0.71, 0.98, r))
			iris = Color("0c0e10").lerp(iris, smoothstep(0.4, 0.47, r))
			var c := iris.lerp(Color("716e68"), smoothstep(0.97, 1.035, r))
			c *= (0.39 + 0.61 * smoothstep(-0.72, 0.32, p.y)) * (1.0 - 0.31 * smoothstep(1.25, 2.5, absf(p.x)))
			c = c.lerp(Color("bdbfb9"), 1.0 - smoothstep(0.045, 0.14, p.distance_to(Vector2(-0.31, -0.17))))
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	_eyes = ImageTexture.create_from_image(im)
	return _eyes

static func eye(b, s: float) -> void:
	var H := {b.HEAD: 1.0}
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var z := -0.0885
	var upper := []
	var lower := []
	for j in 5:
		for i in 13:
			var u := i / 12.0
			var x := (0.5 - u) * 0.030
			var dome := 0.04 + 0.96 * sin(PI * u)
			var h := (0.0034 - 0.0076 * j / 4.0) * dome + 0.082 * x * s
			var p := Vector3(0.033 * s + x, 1.688 + h, z + x * s * 0.36 - 0.005 * dome + 44.0 * h * h)
			v.append(p)
			uv.append(Vector2(u, 0.50 - h / 0.015))
			n.append(Vector3(x * 37.0 + 0.18 * s, h * 72.0, -1.0).normalized())
			if j == 0 and i % 3 == 0: upper.append(p + Vector3(0, 0.0013, 0.0002))
			if j == 4 and i % 3 == 0: lower.append(p - Vector3(0, 0.0012, 0))
			if i < 12 and j < 4:
				var a := j * 13 + i
				idx.append_array([a, a+1, a+13, a+1, a+14, a+13])
	b._emit("eye", b.frame, v, n, uv, idx, H)
	# Two tapered lids follow the surface of the eye back to the socket.
	for j in 2:
		var edge: Array = upper if j == 0 else lower
		var radii := [Vector2(0.001, 0.001), Vector2(0.002, 0.0016), Vector2(0.0021, 0.0016),
			Vector2(0.002, 0.0016), Vector2(0.001, 0.001)]
		b.tube("skin", edge, radii, Vector3.FORWARD, [H, H, H, H, H], 2.1, false, false, 8, 2)

# A continuous stretch hood. The profile follows the brow, nose bridge
# and chin, then runs into the scarf without a separate block for a nose.
static func balaclava(b) -> void:
	const SIDES := 32
	const CUT := [[1790, 9, 12, -5, 0], [1760, 72, 84, -2, 0], [1722, 86, 100, 0, 0],
		[1703, 86, 102, 0, 4], [1693, 84, 97, 1, 8], [1687, 84, 95, 1, 10],
		[1678, 84, 98, 1, 11], [1663, 83, 99, 3, 20], [1653, 81, 97, 6, 22],
		[1644, 80, 94, 9, 14], [1631, 78, 90, 16, 7], [1613, 74, 86, 22, 5],
		[1597, 69, 80, 29, 2], [1576, 60, 75, 28, 0], [1554, 57, 68, 12, 0]]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for row: Array in CUT:
		for i in SIDES + 1:
			var angle := TAU * i / SIDES - PI
			var z := cos(angle)
			var x := sin(angle)
			var pleat := smoothstep(0.0, 60.0, 1660.0 - row[0]) * sin(row[0] * 0.118 + 3.8 * x)
			var depth: float = z * (row[2] + 3.0 * pleat) + row[3] + row[4] * pow(maxf(0.0, z), 28.0)
			v.append(Vector3(-x * row[1], row[0] + 4.0 * pleat, -depth) * 0.001)
			uv.append(Vector2(0.092 * angle, row[0] * 0.001))
	b._closed_rows("bala", v, uv, SIDES)
	b._line_mask()

# A hood cut open in front, running from the crown into the scarf.
static func cowl(b) -> void:
	const CUT := [[1832, 4, 6, 0.0], [1824, 48, 54, 0.0], [1800, 84, 94, 0.0],
		[1760, 102, 115, 0.0], [1745, 107, 120, 0.0], [1740, 108, 120, 0.21], [1720, 111, 120, 0.67],
		[1680, 112, 121, 0.84], [1630, 108, 123, 0.76], [1580, 105, 122, 0.63],
		[1540, 101, 110, 0.32], [1515, 105, 100, 0.12]]
	const SIDES := 32
	var H := {b.HEAD: 1.0}
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var lip := []
	for row: Array in CUT:
		var gap: float = row[3]
		for i in SIDES + 1:
			var a := lerpf(gap, TAU - gap, float(i) / SIDES)
			var flare := (3.0 * sin(7.0 * a + row[0] * 0.023) + 1.4 * sin(12.0 * a)) * smoothstep(0.0, 130.0, 1810.0 - row[0])
			var p := Vector3(-sin(a) * (row[1] + flare), row[0], 8.0 - cos(a) * (row[2] + flare)) * 0.001
			v.append(p)
			uv.append(Vector2(0.111 * a, p.y))
			if i == 0 and gap > 0.0: lip.append(p)
	b._closed_rows("web", v, uv, SIDES, [], false)
	for s: float in [-1, 1]:
		var edge := [Vector3(s * 0.003, 1.744, -0.113)]
		for pt: Vector3 in lip:
			edge.append(Vector3(s * pt.x, pt.y, pt.z))
		b._binding("strap", edge, 0.012, Vector3(s, 0, -1), H, 0.005)


static func face(b, look: Dictionary) -> void:
	b.body(b.HEAD)
	var H := {b.HEAD: 1.0}
	var masked: bool = look.get("masked", false)
	for s: float in [-1, 1]:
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
		if not masked and not look.get("scarf", false):
			return # The radio cup already has a boom.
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
			var light := 0.92 + 0.08 * n[i].y
			if mat in ["cloth", "gear", "web", "cover"]:
				# Lay grime into cloth folds and fade the exposed ridges.
				var ridge := sin(27.0 * p.z + 8.0 * y) * sin(52.0 * x + 15.0 * y)
				var grain := 0.045 * ridge + 0.023 * sin(93.0 * y - 38.0 * p.z)
				var wear := smoothstep(0.22, 0.91, n[i].y) * (0.56 + 0.44 * ridge)
				light *= 1.0 + grain + 0.15 * wear
				c = c.lerp(Color(1.0, 0.96, 0.87), wear)
				if mat == "cloth" and x > 0.137:
					var seam := minf(absf(y - 1.31), absf(y - 1.012))
					light *= 0.78 + 0.22 * smoothstep(0.0, 0.064, seam)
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
				var lit := smoothstep(1.68, 1.712, y) if y < 1.74 else smoothstep(1.756, 1.794, y)
				c = Color(0.28, 0.38, 0.44).lerp(Color(0.88, 0.96, 1.0), lit)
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
