extends RefCounted
# ---------------------------------------------------------------------------
# What is past the edge of the slums: more of them. The far side of the street
# and its two ends are shacks like any other, built whole but shut. Behind
# those the hill goes on up, and the ground falls away the other way to a
# valley and another hill, all of it under thousands of roofs: boxes, each
# drawn as if it were a dozen shacks (slum_far.gdshader), and the towers of a
# better part of town a long way off in the haze. None of it stops anything.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Plan = preload("res://scripts/slum_plan.gd")
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const Stuff = preload("res://scripts/slum_stuff.gd")
const LOOK = preload("res://scripts/slum_far.gdshader")
const LAND = preload("res://scripts/slum_land.gdshader")

const REACH := 330.0

var game: Node3D
var kit: Kit
var put: Shacks
var stuff: Stuff
var gale := false
var rng := RandomNumberGenerator.new()
var mats: Array[ShaderMaterial] = []

func _init(of: RefCounted, sd: int) -> void:
	game = of.game
	kit = of.kit
	put = of.put
	stuff = of.stuff
	gale = of.gale
	rng.seed = sd

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func build() -> void:
	_across()
	_ends()
	_land()
	_roofs()
	_towers()

# ---- the other side of the street ----

# A shut shack's face from a to b (as seen from in front of it, left to right), and
# as much of its roof and sides as shows.
func _front(a: Vector3, b: Vector3, out: Vector3, h: float, deep: float, district: String) -> void:
	var t := (b - a).normalized()
	var y := 0.0
	var k := 0
	var up := Vector3.UP
	while y < h - 0.1:
		var s := minf(f(2.6, 3.2), h - y)
		if h - y - s < 1.5:
			s = h - y
		var look := put.look(district)
		var jut := out * (0.0 if k == 0 else f(-0.5, 0.35))
		var pa := a + up * y + jut
		var pb := b + up * y + jut
		put.wall(pa, pb, s, s, out, look)
		# its two sides
		for e in 2:
			var c := pa if e == 0 else pb
			var side := -t if e == 0 else t
			var back := c - out * deep
			if e == 0:
				put.wall(back, c, s, s, side, look)
			else:
				put.wall(c, back, s, s, side, look)
		var mid := pa.lerp(pb, f(0.35, 0.65))
		var len := pa.distance_to(pb)
		if len > 1.8 and s > 2.1:
			if k == 0 and rng.randf() < 0.6:
				put.blind(mid, t, out, look, f(0.85, 1.0), f(1.95, 2.2), true, 0.0)
			else:
				put.blind(mid + up * f(0.9, 1.2), t, out, look, f(0.7, 1.1), f(0.7, 1.0), false, f(0.7, 1.5) if rng.randf() < 0.3 and not gale else 0.0)
		if y + s >= h - 0.1:
			var q := PackedVector3Array([pb - out * deep + up * (s - f(0.0, 0.4)), pa - out * deep + up * s, pa + up * (s + 0.05), pb + up * (s + 0.05)])
			put.roof(q, look, 0.3)
			var top := (pa + pb) * 0.5 - out * deep * 0.5 + up * s
			if rng.randf() < 0.3:
				stuff.tank(Stuff.put_at(top, f(0.0, 6.0)), 1.0)
			elif rng.randf() < 0.4:
				stuff.dish(Stuff.put_at(top, f(1.8, 3.2)), 0.8)
		y += s
		k += 1

func _across() -> void:
	var x := -42.5
	while x < 42.5:
		var w := f(2.7, 4.8)
		var h := f(2.9, 4.0) if rng.randf() < 0.62 else f(5.2, 6.4)
		_front(Vector3(x + w, 0.0, 40.15 + f(-0.1, 0.4)), Vector3(x + 0.08, 0.0, 40.15 + f(-0.1, 0.4)), Vector3(0.0, 0.0, -1.0), h, 4.6, ["west", "heap", "east", "roofs"][rng.randi() % 4])
		x += w

func _ends() -> void:
	for s: float in [-1.0, 1.0]:
		var z := 24.1
		while z < 40.0:
			var w := minf(f(2.8, 4.6), 41.0 - z)
			var h := f(5.4, 8.6)
			var a := Vector3(s * 42.1, 0.0, z)
			var b := Vector3(s * 42.1, 0.0, z + w - 0.08)
			if s < 0.0:
				_front(b, a, Vector3(1.0, 0.0, 0.0), h, 4.2, "heap")
			else:
				_front(a, b, Vector3(-1.0, 0.0, 0.0), h, 4.2, "east")
			z += w
		# and what was dragged across to shut it: two boxes off a ship, one on the other and not quite square
		box_of(Transform3D(Basis(Vector3.UP, 0.12 * s), Vector3(s * 39.6, 0.0, 30.6)), Color("8f4a34") if s < 0.0 else Color("3f6f86"))
		box_of(Transform3D(Basis(Vector3.UP, -0.1 * s), Vector3(s * 39.8, 2.62, 30.9)), Color("7a7f52") if s < 0.0 else Color("a8683c"))
		stuff.junk(Stuff.put_at(Vector3(s * 38.2, 0.0, 37.0)), 1.6, 1.5)
		stuff.junk(Stuff.put_at(Vector3(s * 38.6, 0.0, 26.0)), 1.3, 1.1)

# A twenty foot box, along z.
func box_of(x: Transform3D, col: Color) -> void:
	kit.frame = x
	var w := 2.44
	var h := 2.6
	var d := 6.06
	var up := Vector3.UP
	var n := 7
	for k in n:
		var z := -d * 0.5 + d * (float(k) + 0.5) / float(n)
		for s: float in [-1.0, 1.0]:
			kit.sheet(Vector3(s * w * 0.5, 0.1, z), up * (h - 0.2), Vector3(s, 0.0, 0.0), d / float(n) + 0.01, col, Kit.TIN, 0.75)
	for k in 3:
		var u := -w * 0.5 + w * (float(k) + 0.5) / 3.0
		for s: float in [-1.0, 1.0]:
			kit.sheet(Vector3(u, 0.1, s * d * 0.5), up * (h - 0.2), Vector3(0.0, 0.0, s), w / 3.0 + 0.01, col, Kit.TIN, 0.75)
	kit.box(Vector3(w - 0.04, 0.06, d - 0.04), Transform3D(Basis(), Vector3(0.0, h - 0.05, 0.0)), col.darkened(0.1), Kit.PLATE, 0.9)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(Vector3(0.16, h, 0.16), Transform3D(Basis(), Vector3(sx * (w * 0.5 - 0.05), h * 0.5, sz * (d * 0.5 - 0.05))), col.darkened(0.12), Kit.PLATE, 0.8)
		for y: float in [0.08, h - 0.07]:
			kit.box(Vector3(0.12, 0.16, d), Transform3D(Basis(), Vector3(sx * (w * 0.5 - 0.03), y, 0.0)), col.darkened(0.12), Kit.PLATE, 0.8)
			kit.box(Vector3(w, 0.16, 0.12), Transform3D(Basis(), Vector3(0.0, y, sx * (d * 0.5 - 0.03))), col.darkened(0.12), Kit.PLATE, 0.8)
	kit.slab(Vector3(w, h, d), Transform3D(Basis(), Vector3(0.0, h * 0.5, 0.0)), "steel")
	kit.frame = Transform3D()

# ---- the lie of the land ----

static func land(x: float, z: float) -> float:
	# up behind, down in front to a valley, and up again across it
	var up := maxf(0.0, -46.0 - z)
	var h := 7.0 + 0.4 * up - 0.0006 * up * up
	if z > -46.0:
		h = 7.0 * smoothstep(20.0, -46.0, z)
	var down := maxf(0.0, z - 44.0)
	h -= 17.0 * smoothstep(0.0, 95.0, down)
	h += 62.0 * smoothstep(120.0, 270.0, down)
	var out := maxf(0.0, absf(x) - 44.0)
	h += (0.26 if x > 0.0 else -0.12) * minf(out, 110.0) * smoothstep(80.0, -60.0, z)
	h += 30.0 * smoothstep(130.0, 260.0, out)
	return h + 2.6 * sin(x * 0.041 + 0.7) * sin(z * 0.036 + 1.9) * smoothstep(0.0, 40.0, maxf(out, maxf(up, down)))

func _own(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("grain", Tex.masonry_grain())
	mats.append(m)
	return m

func _land() -> void:
	const N := 72
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in N + 1:
		for i in N + 1:
			# closer together near the slums
			var u := Vector2(float(i) / float(N) * 2.0 - 1.0, float(j) / float(N) * 2.0 - 1.0)
			var p := Vector2(u.x * (0.35 + 0.65 * absf(u.x)), u.y * (0.35 + 0.65 * absf(u.y))) * (REACH + 60.0)
			var y := land(p.x, p.y) - 0.6
			if absf(p.x) < 43.0 and p.y > -49.0 and p.y < 41.0:
				y = -6.0
			v.append(Vector3(p.x, y, p.y))
			n.append(Vector3(land(p.x - 2.0, p.y) - land(p.x + 2.0, p.y), 4.0, land(p.x, p.y - 2.0) - land(p.x, p.y + 2.0)).normalized())
	for j in N:
		for i in N:
			var o := j * (N + 1) + i
			idx.append_array([o, o + 1, o + N + 1, o + 1, o + N + 2, o + N + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, _own(LAND))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)

func _lay(list: Array, tower: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	mm.mesh = cube
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k])
		mm.set_instance_custom_data(k, Color(rng.randf(), rng.randf(), rng.randf(), tower))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _own(LOOK)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)

func _roofs() -> void:
	var list := []
	var step := 5.4
	var far := 0.0
	for ring in 2:
		step = 5.4 if ring == 0 else 8.6
		far = 118.0 if ring == 0 else REACH
		var n := int(2.0 * far / step)
		for j in n:
			for i in n:
				var p := Vector2(-far + step * (float(i) + 0.5) + f(-1.3, 1.3), -far + step * (float(j) + 0.5) + f(-1.3, 1.3))
				var inner := absf(p.x) < 118.0 and absf(p.y) < 118.0
				if ring == 1 and (inner or p.length() > far):
					continue
				if absf(p.x) < 47.5 and p.y > -53.0 and p.y < 49.0:
					continue
				if rng.randf() < 0.09:
					continue          # (a yard, a way through)
				var w := f(0.72, 1.12) * step
				var d := f(0.72, 1.12) * step
				var h := f(2.8, 4.4) + (3.0 if rng.randf() < 0.42 else 0.0) + (3.0 if rng.randf() < 0.16 else 0.0)
				var y := land(p.x, p.y)
				# nothing beside the slums stands so high it shuts the sky out
				list.append(Transform3D(Basis.from_euler(Vector3(0.0, f(-0.25, 0.25) + 0.5 * sin(p.x * 0.02 + p.y * 0.017), 0.0)) * Basis.from_scale(Vector3(w, h + 5.0, d)), Vector3(p.x, y + h * 0.5 - 2.5, p.y)))
	_lay(list, 0.0)

func _towers() -> void:
	var list := []
	for k in 74:
		var a := lerpf(-0.35, 1.05, rng.randf()) * PI * 0.8
		var r := f(395.0, 540.0)
		var p := Vector2(sin(a - 0.6), cos(a - 0.6)) * r
		var w := f(16.0, 34.0)
		var h := f(26.0, 70.0) + (60.0 if rng.randf() < 0.2 else 0.0)
		list.append(Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(w, h + 40.0, f(16.0, 30.0))), Vector3(p.x, 34.0 + h * 0.5 - 20.0, p.y)))
	_lay(list, 1.0)
