extends RefCounted
# One small shared mesh and two seeded scuffs per finish. No physics objects.
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
# Fragment dimensions (mm), fragment colour, plume colour and opacity,
# plume scale, mark diameter (metres).
const LOOK := {
	"stone": [Vector3(20, 35, 21), Color("999183"), Color("b5afa4a9"), 1.0, 0.185],
	"wood": [Vector3(10, 84, 7), Color("dc9f63"), Color("c5976588"), 0.77, 0.32],
	"steel": [Vector3(12, 30, 5), Color("969caa"), Color("a2a9ad46"), 0.48, 0.16],
	"glass": [Vector3(30, 57, 5), Color("bbe4f6"), Color("d7faff4c"), 0.62, 0.48],
	"earth": [Vector3(23, 28, 19), Color("735438"), Color("836145c7"), 1.15, 0.24],
	"sand": [Vector3(9, 12, 11), Color("e2c290"), Color("d5b88bcb"), 1.36, 0.26],
	"snow": [Vector3(20, 21, 18), Color("eefaff"), Color("ecf8ffdf"), 1.42, 0.27],
	"mud": [Vector3(21, 34, 18), Color("534332"), Color("75614dae"), 0.72, 0.22],
	"water": [Vector3(13, 36, 12), Color("cae9f5"), Color("d6f5ffac"), 0.9, 0.0],
}
static var _chips := {}
static var _marks := {}
static var _cracks := {}
static var _ripple: PlaneMesh

static func warm() -> void:
	ripple()
	for kind: String in Surfaces.TYPES:
		chip(kind)
		if kind != "water":
			for i in 2:
				mark(kind, i)

static func chip(kind: String) -> ArrayMesh:
	if _chips.has(kind):
		return _chips[kind]
	var size: Vector3 = LOOK[kind][0] * 0.001
	var col: Color = LOOK[kind][1]
	var bright := kind in ["glass", "water", "snow"]
	var shiny := kind in ["glass", "water", "steel", "mud"]
	var mat := Build.mat({
		albedo_color = col, vertex_color_use_as_albedo = true, cull_mode = BaseMaterial3D.CULL_DISABLED,
		metallic = 0.74 if kind == "steel" else 0.0, roughness = 0.15 if shiny else 0.9,
		emission_enabled = bright, emission = col, emission_energy_multiplier = 0.42 if bright else 0.0,
	})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	st.set_smooth_group(-1)
	var tip := Vector3(0.32, 0.66, 0.09)
	var foot := Vector3(-0.26, -0.49, -0.1)
	var rim := [Vector3(-0.52, -0.22, -0.27), Vector3(0.24, -0.24, -0.46),
			Vector3(0.41, 0.04, 0.18), Vector3(-0.08, 0.08, 0.48)]
	for i in 4:
		var j := (i + 1) % 4
		for v: Vector3 in [tip, rim[i], rim[j], foot, rim[j], rim[i]]:
			st.add_vertex(v * size)
	st.generate_normals()
	_chips[kind] = st.commit()
	return _chips[kind]

const SIDE := 96
const MID := Vector2(48, 48)

# A narrow highlight beside a dark cut keeps a split readable on both
# pale timber and charred planks. Jagged segments narrow toward the tip.
static func _stroke(img: Image, a: Vector2, b: Vector2, width: float, ink: Color) -> void:
	var span := b - a
	var steps := maxi(1, ceili(span.length() * 1.5))
	for i in steps + 1:
		var p := a + span * (float(i) / steps)
		var center := Vector2i(p.round())
		for y in range(-2, 3):
			for x in range(-2, 3):
				var pt := center + Vector2i(x, y)
				if pt.x < 0 or pt.y < 0 or pt.x >= SIDE or pt.y >= SIDE:
					continue
				var alpha := clampf(width + 0.64 - p.distance_to(Vector2(pt)), 0.0, 1.0)
				if alpha > 0.0:
					img.set_pixelv(pt, img.get_pixelv(pt).blend(Color(ink, alpha * ink.a)))

static func _splits(img: Image, kind: String, rng: RandomNumberGenerator) -> void:
	var glass := kind == "glass"
	var wood := kind == "wood"
	var count := 15 if glass else (8 if wood else 6)
	var ink := Color("e3f7ffb6") if glass else Color("261b16ce")
	var bevel := Color("3351646c") if glass else Color("eee3ce83")
	var spokes := []
	for i in count:
		var angle := (i + rng.randf_range(-0.3, 0.3)) * TAU / count
		var dir := Vector2.from_angle(angle)
		var p := MID + dir * 5.0
		if wood:
			dir = Vector2(1.0 if i % 2 == 0 else -1.0, rng.randf_range(-0.08, 0.08))
			p = MID + Vector2(0.0, rng.randf_range(-6.2, 6.2))
		var length := rng.randf_range(10.0 if glass else 19.0, 40.0)
		var points := []
		for j in 5:
			var q := p + dir * length * 0.2 + dir.orthogonal() * rng.randf_range(-1.7, 1.7)
			var width := (1.6 if wood else (0.55 if glass else 0.9)) * (1.0 - j * 0.18)
			_stroke(img, p + Vector2.DOWN, q + Vector2.DOWN, width, bevel)
			_stroke(img, p, q, width, ink)
			if glass and j == 2 and rng.randf() < 0.66:
				_stroke(img, q, q + dir.rotated(rng.randf_range(-0.88, 0.88)) * rng.randf_range(5, 16), 0.26, ink)
			points.append(q)
			p = q
		spokes.append(points)
	if glass:
		for i in count:
			for j in 3:
				if rng.randf() < 0.52:
					_stroke(img, spokes[i][j], spokes[(i + 1) % count][j], 0.34, Color("cbe7f4a8"))

static func mark(kind: String, take: int) -> Texture2D:
	var key := kind + str(take)
	if _marks.has(key):
		return _marks[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var rim: Color = LOOK[kind][1]
	var core := Color("171514")
	var radius := 15.0
	match kind:
		"wood":
			radius = 9.0
			core = Color("26120b")
		"glass":
			radius = 5.5
			core = Color("5773849a")
		"steel":
			rim = Color("dce1e6")
			core = Color("11151b")
		"snow": core = Color("778ba4b8")
		"sand": core = Color("795934db")
		"mud", "earth": core = Color("30241bdb")
	var soft := kind in ["earth", "mud", "sand", "snow"]
	var phase := rng.randf_range(-PI, PI)
	if kind in ["stone", "wood", "glass"]:
		_splits(img, kind, rng)
	for y in SIDE:
		for x in SIDE:
			var d := (Vector2(x, y) - MID) / radius
			if kind == "wood":
				d *= Vector2(0.6, 1.3)
			var theta := d.angle()
			var grit := rng.randf()
			var jag := 0.11 * sin(theta * 7.0 + phase) + 0.07 * sin(theta * 11.0) + 0.25 * (grit - 0.5)
			var r := d.length() + jag * (0.42 if kind == "steel" else 1.0)
			var c: Color
			if r < 0.78:
				c = core.lightened(grit * 0.055 + maxf(0.0, d.y) * 0.12)
			elif r < 1.24:
				c = rim.darkened(0.08 + grit * 0.36 + maxf(-d.y, 0.0) * 0.28)
				if soft:
					c = Color(c, 0.65)
			elif r < 2.6 and kind != "glass":
				var fade := pow(1.0 - (r - 1.24) / 1.36, 2.0)
				c = Color(rim if soft else core, fade * (0.22 + 0.36 * grit))
				if grit > 0.96:
					c = Color(rim, fade * 0.85)
			else:
				continue
			img.set_pixel(x, y, img.get_pixel(x, y).blend(c))
	img.fix_alpha_edges()
	img.generate_mipmaps()
	_marks[key] = ImageTexture.create_from_image(img)
	return _marks[key]

# Godot's projected decals do not draw on transparent panes.
static func crack(take: int) -> PlaneMesh:
	if not _cracks.has(take):
		var m := PlaneMesh.new()
		m.size = Vector2.ONE
		m.material = Build.mat({albedo_texture = mark("glass", take), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, cull_mode = BaseMaterial3D.CULL_DISABLED,
			render_priority = 2})
		_cracks[take] = m
	return _cracks[take]

static func ripple() -> PlaneMesh:
	if _ripple != null:
		return _ripple
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var p := Vector2(x, y) - MID
			var r := p.length() + 0.65 * sin(p.angle() * 9.0)
			var a := maxf(0.0, 1.0 - absf(r - 44.0) * 0.52)
			var b := maxf(0.0, 1.0 - absf(r - 33.0) * 0.3)
			img.set_pixel(x, y, Color(0.78, 0.92, 1.0, 0.76 * a + 0.37 * b))
	img.generate_mipmaps()
	_ripple = PlaneMesh.new()
	_ripple.size = Vector2.ONE
	_ripple.material = Build.mat({albedo_texture = ImageTexture.create_from_image(img),
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, cull_mode = BaseMaterial3D.CULL_DISABLED,
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, render_priority = 2})
	return _ripple
