extends "res://scripts/map_art.gd"
# Post-war estate. All new ornaments follow the openings and actual broken
# wall segments. Never fill a gap where the builder left a way through.
var bronze := Build.mat({albedo_color = Color("856140"), metallic = 0.64, roughness = 0.52})
var trim := Build.mat({albedo_color = Color("4a3730"), roughness = 0.86})
var bare := Build.mat({albedo_color = Color("251f1e"), roughness = 0.91})
var ice := Build.mat({albedo_color = Color("aac6d4"), roughness = 0.23, metallic = 0.25})
var glass := Build.mat({albedo_color = Color("709598"), roughness = 0.21, metallic = 0.54, cull_mode = BaseMaterial3D.CULL_DISABLED})
var nickel := Build.mat({albedo_color = Color("948b78"), metallic = 0.62, roughness = 0.39})
var wine := Build.mat({albedo_color = Color("862516"), metallic = 0.26, roughness = 0.31})
var ivory := Build.mat({albedo_color = Color("c0ae8c"), roughness = 0.71})
var teal := Build.mat({albedo_color = Color("426261"), roughness = 0.79})
var snow: Material
var storm := false

static func coat(which: int, blizzard: bool) -> ShaderMaterial:
	return surface(preload("res://scripts/homestead.gdshader"), {
		grain = Tex.masonry_grain(), finish = which, whiteout = blizzard
	})

func setup(blizzard: bool, powder: Material) -> void:
	storm = blizzard
	snow = powder

func fringe(start: Vector3, width: float, drop: float) -> void:
	var x := 0.0
	while x < width:
		var p := start + Vector3.RIGHT * x
		var h := drop * (0.17 + 0.83 * pow(rng.randf(), 2))
		rod(p, p + Vector3(-h * 0.08 if storm else 0.0, -h, 0), 0.018 + h * 0.07, ice, 0.002, 5, false)
		x += rng.randf_range(0.06, 0.18) if rng.randf() > 0.18 else rng.randf_range(0.4, 1.7)

# Upper sash, fragments of bottle-green panes and bent slat blinds.
func window(at: float, a: float, b: float, lo: float, hi: float, bars: int) -> void:
	var out := signf(at)
	var mid := (a + b) * 0.5
	var w := b - a
	for x: float in [a, b]:
		block(Vector3(x, (hi + lo) * 0.5, at), Vector3(0.115, hi - lo, 0.43), trim)
	block(Vector3(mid, hi, at), Vector3(w + 0.25, 0.115, 0.45), trim)
	block(Vector3(mid, lo - 0.045, at), Vector3(w + 0.33, 0.13, 0.59), bronze)
	block(Vector3(mid, lo + 0.03, at + out * 0.222), Vector3(w + 0.32, 0.07, 0.158), snow, 0.022)
	var span := w / (bars + 1)
	var xf := kit.frame
	var st := kit._tool(glass, xf * Vector3(mid, hi, at), false)
	for j in bars + 1:
		var anchor := Vector3(a + j * span + 0.02, hi - 0.04, at)
		for i in 5:
			var p := anchor + Vector3.RIGHT * i * (span - 0.04) / 5.0
			var q := p + Vector3.RIGHT * (span - 0.04) / 5.0
			var tip := p.lerp(q, rng.randf_range(0.05, 0.92)) - Vector3.UP * rng.randf_range(0.08, 0.47)
			FortKit._poly(st, [p, q, tip], Vector3.BACK, xf)
	if rng.randf() < 0.6:
		fringe(Vector3(a, lo - 0.1, at + out * 0.25), w, 0.33)
	if mid < -45.0 and rng.randf() < 0.57:
		var x0 := a + 0.07 + span * rng.randi_range(0, bars)
		for k in rng.randi_range(4, 11):
			var p := Vector3(x0, hi - 0.09 - 0.077 * k, at - out * 0.112)
			beam(p, p + Vector3(span - 0.14, -k * 0.017, 0), 0.082, 0.039, nickel, 0.004)

# Broken laths and reinforcement, deliberately short of the next wall.
func splinters(p: Vector3, along_z: bool, length: float) -> void:
	var tangent := Vector3.BACK if along_z else Vector3.RIGHT
	for k in 5:
		var start := p + tangent * length * rng.randf_range(-0.46, 0.46)
		var bend := start + tangent * rng.randf_range(-0.11, 0.11) + Vector3.UP * rng.randf_range(0.19, 0.56)
		if k % 2 == 0:
			rod(start - Vector3.UP * 0.07, bend, 0.023, bronze, -1.0, 5)
			rod(bend, bend + tangent * rng.randf_range(-0.29, 0.29) + Vector3.UP * 0.1, 0.022, bronze, -1.0, 5)
		else:
			beam(start - Vector3.UP * 0.05, bend, 0.065, 0.094, bare)

func front() -> void:
	for s: float in [-1.0, 1.0]:
		var x := -39.0 + s * 1.58
		block(Vector3(x, 1.94, 15.0), Vector3(0.185, 3.46, 0.45), trim)
		for k in 4:
			block(Vector3(x + s * (0.22 + k * 0.203), 1.96, 15.066), Vector3(0.092, 3.36, 0.2), bronze)
	block(Vector3(-39, 3.68, 15), Vector3(5.18, 0.153, 0.46), trim)
	# The thin copper canopy is gone in the whiteout. Only the threshold
	# and two steel footings are still in place then.
	if not storm:
		for k in 25:
			block(Vector3(-42.34 + k * 0.278, 3.819, 18.1), Vector3(0.175, 0.059, 6.18), trim)
		block(Vector3(-39, 4.064, 21.2), Vector3(7.12, 0.107, 0.21), snow, 0.036)
		fringe(Vector3(-42.39, 3.81, 21.22), 6.82, 0.52)
		for x: float in [-42, -36]:
			for s: float in [-1, 1]:
				rod(Vector3(x, 3.12, 20.8), Vector3(x + s * 0.55, 3.83, 20.8), 0.041, bronze)
	for x: float in [-42, -36]:
		rod(Vector3(x, 0, 20.8), Vector3(x, 0.37, 20.8), 0.166, trim, 0.133)
	for s: float in [-1, 1]:
		var z := 16.8 if s > 0.0 else -16.6
		block(Vector3(-56.43, 12.93, z), Vector3(22.84, 0.13, 0.24), snow, 0.041)
		fringe(Vector3(-67.6, 12.61, z), 22.5, 0.61)
		for f in 3:
			var y := 0.3 + 4.2 * f
			# Ribbed teak screens between bays at the surviving end.
			for j in (6 if f < 2 else 4):
				var x := -65.96 + j * 6
				for k in 5:
					block(Vector3(x + 0.125 * k, y + 1.94, s * 15.045), Vector3(0.067, 3.85, 0.153), trim)
			block(Vector3(-54, y + 3.81, s * 15.085), Vector3(24, 0.18, 0.24), bronze)
			block(Vector3(-54, y + 3.939, s * 15.136), Vector3(24, 0.089, 0.118), snow, 0.019)
		for x: float in [-65.2, -53.2]:
			var p := Vector3(x, 0.38, 15.23 * s)
			rod(p, p + Vector3.UP * 12.21, 0.087, bronze)
			for j in 5:
				var v := p + Vector3.UP * (0.53 + 2.8 * j)
				rod(v, v + Vector3.UP * 0.104, 0.105, bare)
	# Balcony sunbursts in the remaining panels, stopping at the break.
	for i in 8:
		var x := -59.84 + i * 1.84 if i < 5 else -48.32 + (i - 5) * 2.04
		var p := Vector3(x + 0.82, 4.53, 17.5)
		for j in 5:
			rod(p, p + Vector3((j - 2) * 0.378, 0.87, 0), 0.021, bronze, -1, 5)
	fringe(Vector3(-59.95, 4.22, 17.57), 17.73, 0.38)

func saloon(p: Vector3, b: Basis) -> void:
	var old := kit.frame
	kit.frame = old * Transform3D(b, p)
	var enamel := coat(5, storm)
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * 0.962, 0.74, 0), Vector3(0.065, 0.236, 5.26), enamel, 0.031)
		block(Vector3(s * 1.002, 0.7, 0), Vector3(0.033, 0.043, 5.26), nickel)
		block(Vector3(s * 0.854, 1.069, 0.26), Vector3(0.076, 0.46, 0.1), trim)
		block(Vector3(s * 0.876, 1.293, 0.25), Vector3(0.045, 0.043, 2.49), nickel)
		beam(Vector3(s * 0.91, 0.881, -1.41), Vector3(s * 0.844, 1.291, -0.883), 0.072, 0.07, nickel)
		beam(Vector3(s * 0.91, 0.881, 1.87), Vector3(s * 0.844, 1.291, 1.392), 0.114, 0.093, enamel)
		for end: float in [-1.0, 1.0]:
			var axle := Vector3(1.003 * s, 0.268, 1.7 * end)
			for k in 10:
				var a := PI * k / 10
				var arm := Vector3(0, sin(a), cos(a))
				var next := arm.rotated(Vector3.RIGHT, -PI * 0.1)
				rod(axle + arm * 0.353, axle + next * 0.353, 0.027, nickel, -1.0, 5)
				if k % 2 == 0:
					rod(axle, axle + arm * 0.159, 0.026, bronze)
			rod(axle - Vector3.RIGHT * s * 0.034, axle, 0.2, nickel)
			rod(axle, axle + Vector3.RIGHT * s * 0.021, 0.105, trim)
			block(Vector3(1.012 * s, 0.798, end * 0.57 + 0.13), Vector3(0.04, 0.049, 0.215), nickel)
			block(Vector3(0.998 * s, 0.575, end * 1.16 + 0.13), Vector3(0.014, 0.53, 0.016), bare, 0.0)
		block(Vector3(s * 0.803, 0.778, 2.686), Vector3(0.32, 0.361, 0.186), nickel, 0.06)
		for i in 2:
			var v := Vector3(s * 0.795, 0.69 + i * 0.156, 2.766)
			rod(v, v + Vector3.BACK * 0.087, 0.083, wine, 0.048, 12)
			var u := Vector3(s * (0.57 + i * 0.241), 0.666, -2.655)
			rod(u, u + Vector3.FORWARD * 0.064, 0.126, nickel, -1, 12)
			rod(u + Vector3.FORWARD * 0.064, u + Vector3.FORWARD * 0.076, 0.097, glass, -1, 12)
		block(Vector3(0, 0.415, s * 2.735), Vector3(1.91, 0.11, 0.105), nickel, 0.043)
	block(Vector3(0, 0.624, 2.67), Vector3(1.48, 0.196, 0.087), bare)
	block(Vector3(0, 0.63, 2.732), Vector3(0.48, 0.179, 0.02), ivory)
	for i in 18:
		block(Vector3((i - 8.5) * 0.048, 0.644, -2.664), Vector3(0.021, 0.237, 0.04), nickel, 0.003)
	block(Vector3(0, 1.364, 0.25), Vector3(1.801, 0.107, 2.446), snow, 0.049)
	for i in 2:
		block(Vector3(0, 1.047, 0.1 + i), Vector3(1.41, 0.206, 0.146), trim, 0.049)
	kit.frame = old

func bookcase(p: Vector3, b: Basis) -> void:
	var old := kit.frame
	kit.frame = old * Transform3D(b, p)
	var spines := [teal, bronze, trim, bare, wine]
	for row in 6:
		var y := 0.113 + 0.385 * row
		block(Vector3(0, y, 0.245), Vector3(2.34, 0.047, 0.15), trim)
		var x := -1.11
		while x < 1.055:
			var width := rng.randf_range(0.038, 0.089)
			var h := rng.randf_range(0.207, 0.331)
			if rng.randf() < 0.14:
				x += rng.randf_range(0.15, 0.51)
				continue
			var q := Vector3(x + width * 0.5, y + 0.024 + h * 0.5, 0.244)
			block(q, Vector3(width, h, 0.093), spines[rng.randi() % spines.size()], 0.004)
			if rng.randf() < 0.57:
				block(q + Vector3(0, h * 0.27, 0.047), Vector3(width * 0.83, 0.011, 0.004), ivory, 0.0)
			x += width + 0.006
	kit.frame = old

func cushions(p: Vector3, b: Basis) -> void:
	for j in 3:
		var pos := p + b.x * (j - 1) * 0.66
		block(pos + b * Vector3(0, 0.517, -0.077), Vector3(0.646, 0.155, 0.733), teal, 0.061, b)
		block(pos + b * Vector3(0, 0.702, 0.267), Vector3(0.637, 0.324, 0.136), teal, 0.055, b)
		for s: float in [-1, 1]:
			block(pos + b * Vector3(0.147 * s, 0.709, 0.194), Vector3(0.032, 0.032, 0.028), bronze, 0.01, b)

func piano(p: Vector3, b: Basis) -> void:
	var old := kit.frame
	kit.frame = old * Transform3D(b, p)
	block(Vector3(0, 0.806, 1.008), Vector3(1.46, 0.112, 0.224), trim)
	for k in 46:
		var x := (k - 22.5) * 0.029
		if k not in [6, 7, 17, 32]:
			block(Vector3(x, 0.886, 1.033), Vector3(0.027, 0.057, 0.166), ivory, 0.002)
		if k % 7 in [0, 1, 3, 4, 5]:
			block(Vector3(x + 0.014, 0.924, 0.997), Vector3(0.017, 0.034, 0.095), bare, 0.003)
		rod(Vector3(x, 1.041, 0.8), Vector3(x * 0.74 + 0.106, 1.041, -0.72 + 0.009 * k), 0.004, bronze, -1.0, 4, false)
	for s: float in [-1.0, 1.0]:
		block(Vector3(0.676 * s, 1.034, 0), Vector3(0.061, 0.108, 1.84), trim)
		beam(Vector3(0.456 * s, 1.063, 0.8), Vector3(0.306 * s + 0.12, 1.063, -0.735), 0.041, 0.043, bronze)
		rod(Vector3(0.084 * s, 0.74, 0.69), Vector3(0.084 * s, 0.131, 0.72), 0.038, trim)
		block(Vector3(0.084 * s, 0.128, 0.81), Vector3(0.054, 0.037, 0.24), bronze)
	block(Vector3(0, 1.05, 0.837), Vector3(1.34, 0.064, 0.055), bronze)
	kit.frame = old

func interior() -> void:
	# Stone hearth, walnut slats, a brass star clock, and the last two
	# sets of low cabinetry. Fit the wall faces outside their original gaps.
	for i in 2:
		var y := 0.3 + 4.2 * i
		for j in 18:
			block(Vector3(-54.116, y + 1.92, 4.29 + j * 0.205), Vector3(0.069, 3.86, 0.116), trim)
		for z: float in [-4.14, 4.14]:
			for x: float in [-54, -42]:
				if i != 0 or z < 0 or x < -50:
					block(Vector3(x, y + 0.116, z), Vector3(9.38, 0.219, 0.087), trim)
				block(Vector3(x, y + 3.63, z), Vector3(11.93, 0.172, 0.148), bare)
		# Clock on the west side of the partition by the piano.
		var c := Vector3(-54.19, y + 2.31, 6.11)
		rod(c, c + Vector3.LEFT * 0.089, 0.37, bronze, -1.0, 20)
		rod(c + Vector3.LEFT * 0.09, c + Vector3.LEFT * 0.098, 0.318, ivory, -1.0, 20)
		for j in 24:
			var v := Vector3.UP.rotated(Vector3.RIGHT, PI * j / 12)
			rod(c + v * 0.354, c + v * (0.93 if j % 2 == 0 else 0.695), 0.039, bronze, 0.012, 5)
		for v: Vector3 in [Vector3(0, 0.192, -0.19), Vector3(0, -0.129, 0.086)]:
			rod(c + Vector3.LEFT * 0.117, c + Vector3.LEFT * 0.117 + v, 0.017, bare)
	# Kitchen doors, drawer fronts, pulls and a tarnished mixer at the sink.
	for i in 12:
		var x := -64.58 + 0.83 * i
		block(Vector3(x, 0.689, -13.729), Vector3(0.798, 0.649, 0.072), teal)
		block(Vector3(x, 1.111, -13.723), Vector3(0.798, 0.154, 0.071), trim)
		block(Vector3(x, 1.116, -13.676), Vector3(0.37, 0.031, 0.073), nickel)
	rod(Vector3(-60.62, 1.21, -14.25), Vector3(-60.62, 1.66, -14.25), 0.034, nickel)
	rod(Vector3(-60.62, 1.66, -14.25), Vector3(-60.62, 1.66, -13.96), 0.034, nickel)
	block(Vector3(-60.62, 1.223, -14.06), Vector3(0.78, 0.026, 0.381), bare)

# Eight generations of snow-loaded branches around a tapering trunk.
# Each fork has a white ridge, drooping green tips and a dark underside.
# Keep the original trunk radii, crown clearance, instancing and mesh LODs.
static func spruce(sd: int, h: float, bark: Material, needles: Material) -> ArrayMesh:
	var shape := RandomNumberGenerator.new()
	shape.seed = sd
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	FortKit._frustum(wood, 0.035 * h, 0.005 * h, h * 0.97, 10, Transform3D(Basis.IDENTITY, Vector3.UP * h * 0.485), false, false)
	for k in 7:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 7.0)
		var start := side * h * 0.063 - Vector3.UP * 0.14
		var delta := Vector3.UP * shape.randf_range(0.44, 1.15) - start
		FortKit._frustum(wood, 0.014 * h, 0.008 * h, delta.length(), 5, Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())), start + delta * 0.5), true, false)
	for k in 11:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
		var start := Vector3.UP * h * shape.randf_range(0.055, 0.38)
		var delta := side * h * shape.randf_range(0.039, 0.081) + Vector3.UP * shape.randf_range(-0.27, 0.23)
		FortKit._frustum(wood, 0.076, 0.021, delta.length(), 5, Transform3D(Basis(Quaternion(Vector3.UP, delta.normalized())), start + delta * 0.5), false, true)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 60:
		var t := k / 59.0
		var radius := h * lerpf(0.284, 0.041, t) * shape.randf_range(0.74, 1.09)
		var p := Vector3.UP * h * lerpf(0.433, 0.956, t)
		var d := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + shape.randf_range(-0.16, 0.16))
		var droop := lerpf(-0.35, 0.58, t * t) * radius
		var side := d.cross(Vector3.UP)
		var up := (Vector3.UP + d * 0.42).normalized()
		leaf.set_color(Color(0.82, 0.82, 0.82) * (0.76 + 0.24 * t))
		for s: float in [-1.0, 1.0]:
			var n := (up + side * s * 0.55).normalized()
			var outer := (side * s - Vector3.UP * 0.63).normalized()
			for j in 4:
				var u := float(j) / 4.0
				var a := p + d * u * radius + Vector3.UP * droop * u * u
				var v := u + 0.25
				var b := p + d * v * radius + Vector3.UP * droop * v * v
				var width := radius * (0.32 - u * 0.215) * shape.randf_range(0.81, 1.27)
				var tip := b + d * width * 0.4 + outer * width
				var lip := a + outer * width * 0.79
				FortKit._tri(leaf, a, b, tip, up, up, outer, Vector3.UP)
				FortKit._tri(leaf, a, tip, lip, up, outer, n, Vector3.UP)
				FortKit._tri(leaf, a, tip, b, Vector3.DOWN, outer, Vector3.DOWN, Vector3.DOWN)
				FortKit._tri(leaf, a, lip, tip, Vector3.DOWN, outer, outer, Vector3.DOWN)
	var im := ImporterMesh.new()
	for st: SurfaceTool in [wood, leaf]:
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, bark if st == wood else needles)
	if OS.get_environment("NOLOD") != "1":
		im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
