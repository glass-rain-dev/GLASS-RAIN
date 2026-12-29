extends RefCounted
# ---------------------------------------------------------------------------
# The city round the Rooftops: its nearest towers across the avenues, near
# enough to see into; the rest of it out to the edge of sight, in rougher
# blocks; the streets sixty metres down; smoke standing over three places.
# Nothing here can be reached. The near ones are solid (a drone goes round them),
# and stand either well under the roofs you fight on or well over.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/roof_kit.gd")
const Build = preload("res://scripts/build.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const Tex = preload("res://scripts/tex.gd")
const M = Kit.MASON
const S = Kit.STEEL
const FAR := 90
const LOW := -50.0
# [middle x, z, how wide, how long, how high its roof, which front, how it is turned]
const NEAR := [
	[-114.0, -58.0, 28.0, 32.0, 47.0, 0, 0.0], [-111.0, -13.0, 26.0, 28.0, -9.0, 1, 0.0], [-117.0, 30.0, 30.0, 34.0, 38.0, 2, 0.0], [-112.0, 74.0, 26.0, 28.0, -14.0, 3, 0.0],
	[-72.0, -121.0, 32.0, 26.0, -8.0, 4, 0.0], [-28.0, -126.0, 28.0, 30.0, 58.0, 1, 0.0], [17.0, -124.0, 34.0, 26.0, -16.0, 0, 0.0], [62.0, -120.0, 26.0, 30.0, 41.0, 3, 0.0], [103.0, -112.0, 30.0, 26.0, -10.0, 2, 0.0],
	[137.0, -66.0, 28.0, 34.0, -7.5, 1, 0.0], [141.0, -16.0, 24.0, 26.0, 36.0, 4, 0.0], [140.0, 27.0, 30.0, 32.0, -19.0, 0, 0.0], [134.0, 78.0, 28.0, 30.0, -9.0, 3, 0.0],
	[-74.0, 114.0, 30.0, 26.0, 44.0, 4, 0.0], [-30.0, 116.0, 32.0, 28.0, -11.0, 2, 0.0], [14.0, 113.0, 26.0, 24.0, 37.0, 0, 0.0], [57.0, 117.0, 30.0, 30.0, -8.0, 1, 0.0], [100.0, 114.0, 26.0, 28.0, 49.0, 2, 0.0],
]

var a: RefCounted            # roof_art.gd
var k: Kit:
	get:
		return a.kit

func _init(art: RefCounted) -> void:
	a = art

func all() -> void:
	k.frame = Transform3D.IDENTITY
	_streets()
	_near()
	_ring()
	_smoke()

func _streets() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/roof_street.gdshader")
	a.dress(m)
	m.set_shader_parameter("power", 0.35 if a.gale else 1.0)
	var pm := PlaneMesh.new()
	Build.props(pm, {size = Vector2(1400.0, 1400.0), material = m})
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = pm, position = Vector3(0.0, LOW, 0.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	a.main.add_child(mi)

func _near() -> void:
	var t: RefCounted = a.towers
	var fronts: Array[int] = [
		t._front({"wall_kind": 1, "wall_col": Color(0.60, 0.56, 0.50), "trim_kind": 1, "trim_col": Color(0.66, 0.62, 0.56), "cell": Vector2(2.7, 3.6), "head": 2.4, "win": Vector4(0.62, 1.05, 0.0, 0.0), "surround": 0.16, "reveal": 0.22, "sash": 0, "seed": 31.0, "lit": 0.03}),
		t._front({"wall_kind": 0, "wall_col": Color(0.42, 0.245, 0.19), "trim_kind": 1, "trim_col": Color(0.56, 0.52, 0.45), "cell": Vector2(2.9, 3.3), "head": 1.9, "win": Vector4(0.66, 0.92, 0.0, 0.0), "surround": 0.12, "reveal": 0.18, "sash": 0, "seed": 32.0, "lit": 0.03}),
		t._front({"wall_kind": 2, "wall_col": Color(0.52, 0.515, 0.50), "trim_kind": 2, "trim_col": Color(0.50, 0.50, 0.49), "cell": Vector2(3.8, 3.4), "head": 1.6, "win": Vector4(1.55, 0.80, 0.0, 0.0), "surround": 0.0, "reveal": 0.32, "sash": 4, "seed": 33.0, "lit": 0.035}),
		t._front({"wall_kind": 3, "wall_col": Color(0.52, 0.47, 0.40), "trim_kind": 1, "trim_col": Color(0.60, 0.56, 0.50), "cell": Vector2(3.2, 3.5), "head": 2.0, "win": Vector4(0.58, 1.10, 0.0, 0.0), "surround": 0.15, "reveal": 0.20, "sash": 3, "arch": 0.0, "seed": 34.0, "lit": 0.03}),
		t._front({"wall_kind": 5, "wall_col": Color(0.17, 0.20, 0.23), "trim_col": Color(0.17, 0.20, 0.23), "span_kind": 5, "span_col": Color(0.13, 0.17, 0.20), "cell": Vector2(1.7, 3.6), "head": 1.1, "win": Vector4(0.80, 1.42, 0.0, 0.0), "surround": 0.0, "reveal": 0.10, "sash": 2, "seed": 35.0, "lit": 0.03}),
	]
	var bay := [2.7, 2.9, 3.8, 3.2, 1.7]
	var stone := [Color(0.62, 0.58, 0.52), Color(0.50, 0.46, 0.40), Color(0.50, 0.50, 0.49), Color(0.56, 0.51, 0.45), Color(0.20, 0.22, 0.25)]
	for q in NEAR.size():
		var e: Array = NEAR[q]
		k.place = 60 + q
		var plan := Kit.rect(e[0], e[1], e[2], e[3])
		var h: float = e[4]
		var f: int = e[5]
		var rng: RandomNumberGenerator = a.dice(900 + q, 0.0)
		k.walls(fronts[f], plan, h, LOW, bay[f])
		k.of(6.0, rng.randf())
		k.col = Color(0.20, 0.20, 0.21)
		k.lid(M, plan, h - 0.6)
		k.of([1.0, 1.0, 2.0, 1.0, 5.0][f], 0.5)
		k.col = stone[f]
		k.band(M, plan, PackedVector2Array([Vector2(0.0, -1.5), Vector2(0.18, -1.4), Vector2(0.22, -0.7), Vector2(0.62, -0.55), Vector2(0.62, -0.25), Vector2(0.1, -0.2), Vector2(0.1, 0.35), Vector2(-0.32, 0.35), Vector2(-0.32, -0.62)]), h)
		a.solid(Vector3(e[2], h - LOW, e[3]), Vector3(e[0], (h + LOW) * 0.5, e[1]))
		_top(Vector3(e[0], h - 0.6, e[1]), e[2], e[3], rng, h > 0.0)

# What is on a far roof: a stair head, plant, ducts, a tank or two.
func _top(p: Vector3, w: float, d: float, rng: RandomNumberGenerator, high: bool) -> void:
	var stair := Vector3(rng.randf_range(5.0, 8.0), rng.randf_range(3.2, 5.5), rng.randf_range(4.5, 7.0))
	k.of(0.0 if rng.randf() < 0.5 else 2.0, rng.randf())
	k.col = Color(0.42, 0.33, 0.27) if k.kind.x == 0.0 else Color(0.48, 0.47, 0.45)
	k.box(M, stair, Transform3D(Basis.IDENTITY, p + Vector3(rng.randf_range(-0.2, 0.2) * w, stair.y * 0.5, rng.randf_range(-0.2, 0.2) * d)), 0.0)
	if rng.randf() < 0.75:
		var c := p + Vector3(rng.randf_range(-0.34, 0.34) * w, 0.0, rng.randf_range(-0.34, 0.34) * d)
		k.of(2.0, 0.5)
		k.col = Color(0.40, 0.38, 0.37)
		for sx: float in [-1.2, 1.2]:
			for sz: float in [-1.2, 1.2]:
				k.box(S, Vector3(0.24, 3.2, 0.24), Transform3D(Basis.IDENTITY, c + Vector3(sx, 1.6, sz)), 0.0)
		k.of(10.0, 0.3)
		k.col = Color(0.42, 0.35, 0.28)
		k.turned(M, PackedVector2Array([Vector2(0.0, 3.2), Vector2(1.8, 3.2), Vector2(1.75, 6.4), Vector2(1.95, 6.4), Vector2(0.0, 7.8)]), Transform3D(Basis.IDENTITY, c), 16)
	if high:
		return
	for q in rng.randi_range(5, 8):
		var sz := Vector3(rng.randf_range(1.4, 3.6), rng.randf_range(0.9, 1.9), rng.randf_range(1.4, 2.8))
		k.of(1.0, rng.randf_range(0.2, 0.8))
		k.col = Color(0.55, 0.56, 0.55)
		k.box(S, sz, Transform3D(Basis.IDENTITY, p + Vector3(rng.randf_range(-0.42, 0.42) * w, sz.y * 0.5, rng.randf_range(-0.42, 0.42) * d)), 0.0)
	for q in 2:
		var x := rng.randf_range(-0.4, 0.4) * w
		k.box(S, Vector3(0.7, 0.5, d * 0.7), Transform3D(Basis.IDENTITY, p + Vector3(x, 0.45, 0.0)), 0.0)

# The rest of it, in two districts laid to different lines.
func _ring() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/roof_far.gdshader")
	a.dress(m)
	m.set_shader_parameter("power", 0.5 if a.gale else 1.0)
	k.mats[FAR] = m
	var hold := Rect2(-140.0, -150.0, 304.0, 292.0)
	for part: Array in [[0.0, 44.0, 1], [0.36, 47.0, 2]]:
		var turn := Basis(Vector3.UP, part[0])
		var pitch: float = part[1]
		for i in range(-11, 12):
			for j in range(-11, 12):
				var rng: RandomNumberGenerator = a.dice(4000 + int(part[2]) * 500 + i, float(j))
				var c := turn * Vector3(float(i) * pitch + 10.0, 0.0, float(j) * pitch + 4.0)
				var r := Vector2(c.x, c.z).length()
				if r > 470.0 or hold.has_point(Vector2(c.x, c.z)) or (c.z + c.x * 0.45 < 0.0) != (int(part[2]) == 2):
					continue
				if rng.randf() < 0.06:
					continue
				var east := clampf(c.x / maxf(r, 1.0), 0.0, 1.0)
				# taller toward the middle of town, north-west of here, low under the dawn
				var town := exp(-(c - Vector3(-190.0, 0.0, -250.0)).length_squared() / 26000.0) + 0.55 * exp(-(c - Vector3(210.0, 0.0, 260.0)).length_squared() / 12000.0)
				var top := rng.randf_range(-32.0, 12.0) - 10.0 * east
				if rng.randf() < 0.22:
					top += rng.randf_range(10.0, 34.0)
				top += town * rng.randf_range(25.0, 105.0)
				top = minf(top, 120.0)
				k.place = 200 + (int(part[2]) - 1) * 16 + int(fposmod(atan2(c.x, c.z), TAU) / TAU * 16.0) % 16
				_block(c, turn, Vector2(rng.randf_range(20.0, pitch - 13.0), rng.randf_range(20.0, pitch - 13.0)), top, rng)

func _slab(c: Vector3, b: Basis, w: Vector2, y0: float, y1: float) -> void:
	k.box(FAR, Vector3(w.x, y1 - y0, w.y), Transform3D(b, Vector3(c.x, (y0 + y1) * 0.5, c.z)), 0.0)

func _block(c: Vector3, b: Basis, w: Vector2, top: float, rng: RandomNumberGenerator) -> void:
	var glaze := 0.0 if rng.randf() < 0.66 else (1.0 if rng.randf() < 0.55 else 2.0)
	k.of(glaze, rng.randf())
	var stone: Color = [Color(0.42, 0.40, 0.37), Color(0.33, 0.225, 0.185), Color(0.38, 0.38, 0.38), Color(0.45, 0.40, 0.33), Color(0.20, 0.23, 0.27)][rng.randi() % 4 if glaze < 2.0 else 4]
	k.col = stone * rng.randf_range(0.75, 1.1)
	var y := top
	var tall := top > 18.0
	if tall and glaze < 2.0 and rng.randf() < 0.7:
		# stepped back as it goes up
		var n := rng.randi_range(2, 4)
		var y0 := LOW
		var s := w
		for q in n:
			var y1 := lerpf(LOW, top, [0.62, 0.82, 0.93, 1.0][q] if n == 4 else [0.68, 0.88, 1.0, 1.0][q] if n == 3 else [0.78, 1.0, 1.0, 1.0][q])
			_slab(c, b, s, y0, y1)
			y0 = y1 - 0.5
			s *= rng.randf_range(0.66, 0.80)
		w = s / 0.72
		if rng.randf() < 0.6:                                        # a spire
			var r := minf(w.x, w.y) * 0.30
			k.of(3.0, 0.5)
			k.turned(FAR, PackedVector2Array([Vector2(r, 0.0), Vector2(r * 0.55, r * 1.6), Vector2(0.35, r * 2.6), Vector2(0.10, r * 5.0), Vector2(0.0, r * 5.0)]), Transform3D(b, Vector3(c.x, top - 0.2, c.z)), 8)
			return
	else:
		_slab(c, b, w, LOW, top)
		if rng.randf() < 0.3:                                        # a wing of it, lower or higher
			var o := b * Vector3(w.x * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0), 0.0, 0.0)
			_slab(c + o * 0.6, b, Vector2(w.x * 0.5, w.y * 0.7), LOW, top + rng.randf_range(-14.0, 9.0))
	# what stands on it
	k.of(3.0, 0.5)
	k.col = Color(0.26, 0.24, 0.23)
	for q in rng.randi_range(1, 3):
		var sz := Vector2(rng.randf_range(4.0, 9.0), rng.randf_range(4.0, 8.0))
		var o := b * Vector3(rng.randf_range(-0.28, 0.28) * w.x, 0.0, rng.randf_range(-0.28, 0.28) * w.y)
		_slab(c + o, b, sz, y - 0.5, y + rng.randf_range(2.2, 5.5))
	var pick := rng.randf()
	var o := b * Vector3(rng.randf_range(-0.3, 0.3) * w.x, 0.0, rng.randf_range(-0.3, 0.3) * w.y)
	var at := Vector3(c.x + o.x, y, c.z + o.z)
	if pick < 0.42:                                                 # a tank on legs
		for s: float in [-1.0, 1.0]:
			k.box(FAR, Vector3(0.3, 3.6, 2.6), Transform3D(b, at + b * Vector3(s * 1.2, 1.8, 0.0)), 0.0)
		k.turned(FAR, PackedVector2Array([Vector2(0.0, 3.4), Vector2(1.9, 3.4), Vector2(1.85, 6.8), Vector2(2.05, 6.8), Vector2(0.0, 8.3)]), Transform3D(b, at), 10)
	elif pick < 0.58:                                               # a mast
		var h := rng.randf_range(9.0, 24.0)
		k.box(FAR, Vector3(0.45, h, 0.45), Transform3D(b, at + Vector3.UP * h * 0.5), 0.0)
		k.box(FAR, Vector3(2.2, 0.25, 0.25), Transform3D(b, at + Vector3.UP * h * 0.8), 0.0)
	elif pick < 0.66:                                               # stacks
		for q in 2:
			k.cyl(FAR, 1.0, 0.8, 11.0, Transform3D(b, at + b * Vector3(float(q) * 3.0, 5.5, 0.0)), 10)

func _smoke() -> void:
	var sh: Shader = load("res://scripts/roof_smoke.gdshader")
	# [where, how wide, how tall, how thick]
	for e: Array in [[Vector3(-250.0, -14.0, -150.0), 90.0, 150.0, 0.85], [Vector3(190.0, -20.0, -210.0), 70.0, 120.0, 0.70], [Vector3(60.0, -18.0, 330.0), 110.0, 170.0, 0.75], [Vector3(330.0, -16.0, 60.0), 100.0, 120.0, 0.65]]:
		var at: Vector3 = e[0]
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("relief", MarshKit.relief())
		m.set_shader_parameter("own", fposmod(at.x * 0.137, 1.0))
		m.set_shader_parameter("thick", e[3])
		# (which side of it is toward the dawn, as seen from the block: the dawn is east)
		m.set_shader_parameter("lit_side", -1.0 if at.z > 0.0 else 1.0)
		var east := clampf(at.x / at.length(), 0.0, 1.0)
		m.set_shader_parameter("shade", Color(0.060, 0.075, 0.115).lerp(Color(0.150, 0.115, 0.125), east))
		m.set_shader_parameter("lit", Color(0.20, 0.18, 0.21).lerp(Color(0.46, 0.31, 0.25), east))
		if a.gale:
			m.set_shader_parameter("lean", 2.2)
			m.set_shader_parameter("thick", 0.4)
		var qm := QuadMesh.new()
		Build.props(qm, {size = Vector2(e[1], e[2]), subdivide_depth = 10, material = m})
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = qm, position = at + Vector3.UP * float(e[2]) * 0.5, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, extra_cull_margin = 80.0})
		a.main.add_child(mi)
