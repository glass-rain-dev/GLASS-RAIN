extends "res://scripts/map_art.gd"
# THE EMPLACEMENT's dressing (main.gd LEVEL 16 lays the ground, the trenches and
# what the garrison stands on; siegegun.gd is the gun): the trenches' revetting,
# sandbags, duckboards and lamps, the dugouts and the magazine, what stands
# about on top, the fence, and beyond it the pines and the Rooftops' city.
const Skyline = preload("res://scripts/rooftop_skyline.gdshader")
const EMBER := Color(1.0, 0.43, 0.17)
const COLD := Color(0.74, 0.86, 1.0)

var main: Node3D
var gun: Node3D
var m := {}                      # materials by name
var dry := {}                    # ...and the same under a roof, no snow on them
var rough := false               # the typhoon's: lamps out, boards torn off, things down

func setup(scene: Node3D, piece: Node3D, storm: bool) -> void:
	main = scene
	gun = piece
	rough = storm
	var skin: Shader = preload("res://scripts/emplacement.gdshader")
	var grain := Tex.masonry_grain()
	for e: Array in [["snow", 0, Color.WHITE, "snow"], ["mud", 1, Color.WHITE, "mud"], ["earth", 2, Color.WHITE, "earth"], ["conc", 3, Color(0.27, 0.275, 0.285), "stone"],
			["timber", 5, Color(0.2, 0.165, 0.13), "wood"], ["plank", 5, Color(0.27, 0.235, 0.19), "wood"], ["sack", 6, Color(0.36, 0.32, 0.24), "sand"],
			["sheet", 7, Color.WHITE, "steel"], ["iron", 8, Color(0.16, 0.165, 0.175), "steel"], ["canvas", 6, Color(0.12, 0.135, 0.105), "sand"],
			["crate", 5, Color(0.15, 0.165, 0.115), "wood"], ["drum", 4, Color(0.13, 0.15, 0.16), "steel"]]:
		for k: Dictionary in [m, dry]:
			k[e[0]] = surface(skin, {grain = grain, finish = e[1], tint = e[2], snow_k = 1.0 if is_same(k, m) else 0.0})
			(k[e[0]] as Material).set_meta(&"surface_kind", e[3])
	m["lit"] = Build.mat({albedo_color = Color(1.0, 0.5, 0.25), emission_enabled = true, emission = EMBER, emission_energy_multiplier = 4.5})
	m["cold"] = Build.mat({albedo_color = Color(0.9, 0.95, 1.0), emission_enabled = true, emission = COLD, emission_energy_multiplier = 7.0})
	m["dead"] = Build.mat({albedo_color = Color(0.05, 0.05, 0.055), roughness = 0.3})
	m["drift"] = surface(skin, {grain = grain, finish = 0, fresh = true})
	(m["drift"] as Material).set_meta(&"surface_kind", "snow")
	m["link"] = surface(preload("res://scripts/chainlink.gdshader"), {})
	dry.merge(m)

func solid(size: Vector3, xf: Transform3D, mat: Material, bevel := 0.03) -> void:
	kit.box(size, xf, mat, true, bevel)

static func facing(d: Vector2) -> Basis:
	return Basis.looking_at(Vector3(d.x, 0.0, d.y), Vector3.UP)

static func v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

# ------------------------------------------------------------ the trenches --

# A caged work lamp on a wall: `out` the way it faces.
func lamp(at: Vector3, out: Vector3, reach := 7.0, energy := 1.5) -> void:
	var dark: bool = rough and main._ty_hash(at) < 0.5
	var b := Basis.looking_at(out, Vector3.UP)
	block(at, Vector3(0.2, 0.28, 0.08), m["iron"], 0.01, b)
	kit.cyl(0.062, 0.075, 0.17, Transform3D(b, at + out * 0.1), m["dead"] if dark else m["lit"], false, 10, false)
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.4
		var o := at + out * 0.1 + b * Vector3(cos(a), 0.0, sin(a)) * 0.098
		rod(o - Vector3(0.0, 0.11, 0.0), o + Vector3(0.0, 0.11, 0.0), 0.006, m["iron"], -1.0, 4, false)
	for y: float in [-0.06, 0.06]:
		kit.cyl(0.1, 0.1, 0.012, Transform3D(Basis.IDENTITY, at + out * 0.1 + Vector3(0.0, y, 0.0)), m["iron"], false, 10, false)
	if not dark:
		main._omni(at + out * 0.42, EMBER, reach, energy)

# The walls of the trenches: posts, boards or iron between them, a cable on
# insulators along the top, sandbags on the lip, lamps.
func revet(runs: Array, h: Callable, floor_y: float) -> void:
	var bags: Array = []
	var n := 0
	for e: Array in runs:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var inn: Vector2 = e[2]
		var l := a.distance_to(b)
		var d := (b - a) / l
		var bs := facing(inn)
		var k := maxi(1, roundi(l / 1.65))
		for i in k + 1:
			var p := a.lerp(b, float(i) / float(k)) + inn * 0.09
			if i == 0 or i == k:
				p += d * (0.1 if i == 0 else -0.1)
			var top: float = float(h.call(p.x - inn.x * 0.3, p.y - inn.y * 0.3)) + rng.randf_range(-0.04, 0.16)
			block(v3(p, (floor_y - 0.1 + top) * 0.5), Vector3(0.15, top - floor_y + 0.1, 0.15), m["timber"], 0.015, bs * Basis(Vector3(0.0, 0.0, 1.0), rng.randf_range(-0.015, 0.015)))
		for i in k:
			_panel(a.lerp(b, float(i) / float(k)), a.lerp(b, float(i + 1) / float(k)), inn, bs, h, floor_y)
		if l > 2.2:
			_cable(a, b, inn, k, floor_y + 2.28)
			var lit := maxi(1, int(l / 9.0))
			for i in lit:
				n += 1
				if l < 5.0 and n % 2 == 0:
					continue
				lamp(v3(a.lerp(b, (float(i) + 0.5) / float(lit)) + inn * 0.12, floor_y + 2.05), v3(inn, 0.0))
		# bags along the lip, two deep here and there
		var at := 0.35
		while at < l - 0.3:
			if rng.randf() < 0.93:
				for c in 2 if main._ty_hash(v3(a + d * floorf(at / 2.6) * 2.6, 5.0)) < 0.42 else 1:
					var p := a + d * (at + 0.3 * float(c)) - inn * (0.34 + rng.randf_range(-0.04, 0.05))
					bags.append(Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * Basis(Vector3(0.0, 0.0, 1.0), rng.randf_range(-0.06, 0.06)),
						v3(p, float(h.call(p.x, p.y)) + 0.07 + 0.2 * float(c))))
			at += 0.63
	lay_bags(bags)

# What holds the earth back between two posts: iron on end, boards, or nothing.
func _panel(p0: Vector2, p1: Vector2, inn: Vector2, bs: Basis, h: Callable, floor_y: float) -> void:
	var mid := (p0 + p1) * 0.5
	var w := p0.distance_to(p1)
	var top: float = h.call(mid.x - inn.x * 0.2, mid.y - inn.y * 0.2)
	var tall := top - floor_y
	var pick := rng.randf()
	if pick < 0.34 and tall > 1.2:
		var hh := tall * rng.randf_range(0.82, 1.0)
		block(v3(mid + inn * 0.03, floor_y + hh * 0.5), Vector3(w + 0.1, hh, 0.02), m["sheet"], 0.0, bs * Basis(Vector3.RIGHT, rng.randf_range(0.0, 0.02)))
	elif pick < 0.86:
		var y := floor_y + 0.12
		while y < top - 0.06:
			var bh := rng.randf_range(0.17, 0.26)
			if rng.randf() > (0.2 if rough else 0.1):
				block(v3(mid + inn * 0.035, y + bh * 0.5), Vector3(w + 0.05, bh - 0.015, 0.035), m["plank"] if rng.randf() < 0.6 else m["timber"], 0.006,
					bs * Basis(Vector3(0.0, 0.0, 1.0), rng.randf_range(-0.012, 0.012)))
			y += bh

# The lamps' cable, sagging from post to post.
func _cable(a: Vector2, b: Vector2, inn: Vector2, spans: int, y: float) -> void:
	for i in spans:
		var p0 := a.lerp(b, float(i) / float(spans)) + inn * 0.2
		var p1 := a.lerp(b, float(i + 1) / float(spans)) + inn * 0.2
		var was := v3(p0, y)
		for s in 3:
			var u := float(s + 1) / 3.0
			var to := v3(p0.lerp(p1, u), y - 0.44 * u * (1.0 - u))
			rod(was, to, 0.013, m["dead"], -1.0, 5, false)
			was = to

# A sandbag: full in the middle, flat where it lies on the next, its ends drawn
# in to their ties.
static var _bag_mesh: Mesh
func _bag() -> Mesh:
	if _bag_mesh != null:
		return _bag_mesh
	const N := 9
	const S := 12
	var at := func(u: float, a: float) -> Vector3:
		var x := lerpf(-1.0, 1.0, u)
		var full := pow(maxf(0.0, 1.0 - pow(absf(x), 3.4)), 0.42)
		var c := cos(a)
		var s := sin(a)
		var flat := Vector2(signf(c) * pow(absf(c), 0.62), signf(s) * pow(absf(s), 0.72))
		return Vector3(x * 0.335, flat.y * lerpf(0.035, 0.125, full) - 0.02 * (1.0 - full), flat.x * lerpf(0.1, 0.205, full))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in N:
		for j in S:
			var p00: Vector3 = at.call(float(i) / N, TAU * float(j) / S)
			var p10: Vector3 = at.call(float(i + 1) / N, TAU * float(j) / S)
			var p11: Vector3 = at.call(float(i + 1) / N, TAU * float(j + 1) / S)
			var p01: Vector3 = at.call(float(i) / N, TAU * float(j + 1) / S)
			for t: Array in [[p00, p10, p11], [p00, p11, p01]]:
				for v: Vector3 in t:
					st.set_normal((v * Vector3(1.6, 8.0, 3.4)).normalized())
					st.add_vertex(v)
	for s: float in [-1.0, 1.0]:                       # the ends, shut
		for j in S:
			var a: Vector3 = at.call(0.5 + 0.5 * s, TAU * float(j) / S)
			var b: Vector3 = at.call(0.5 + 0.5 * s, TAU * float(j + 1) / S)
			var c := Vector3(a.x + 0.02 * s, -0.02, 0.0)
			for v: Vector3 in [c, b, a] if s < 0.0 else [c, a, b]:
				st.set_normal(Vector3(s, 0.0, 0.0))
				st.add_vertex(v)
	_bag_mesh = st.commit()
	return _bag_mesh

func lay_bags(at: Array) -> void:
	var mesh := _bag()
	mesh.surface_set_material(0, m["sack"])
	main._lay_chunks([mesh], [at], 30.0)

# Duckboards down the middle of the trenches: slats on two runners.
func boards(lines: Array, floor_y: float, skip: Callable) -> void:
	var slats: Array = []
	for line: Array in lines:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var l := a.distance_to(line[i + 1])
			var d: Vector2 = ((line[i + 1] as Vector2) - a) / l
			var bs := facing(d)
			var s := 0.1
			while s < l:
				var p := a + d * s
				if not skip.call(p) and rng.randf() < 0.96:
					slats.append(Transform3D(bs * Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), v3(p, floor_y + 0.05)))
				s += 0.21
	var st := SurfaceTool.new()
	var slat := BoxMesh.new()
	slat.size = Vector3(1.15, 0.035, 0.14)
	st.append_from(slat, 0, Transform3D.IDENTITY)
	slat.size = Vector3(0.07, 0.05, 0.22)
	for x: float in [-0.42, 0.42]:
		st.append_from(slat, 0, Transform3D(Basis.IDENTITY, Vector3(x, -0.035, 0.0)))
	var mesh := st.commit()
	mesh.surface_set_material(0, m["plank"])
	main._lay_chunks([mesh], [slats], 30.0)

# A step against a trench's side to fight from: two lifts of boxes and boards.
func fire_step(at: Vector2, inn: Vector2, wide: float, floor_y: float) -> void:
	var bs := facing(inn)
	for e: Array in [[1.05, 0.95, 0.0], [0.58, 1.9, 0.5]]:
		var deep: float = e[0]
		var up: float = e[1]
		var w := wide - float(e[2])
		solid(Vector3(w, up, deep), Transform3D(bs, v3(at + inn * deep * 0.5, floor_y + up * 0.5)), m["plank"], 0.02)
		for i in 3:
			block(v3(at + inn * (deep + 0.02), floor_y + up - 0.12 - 0.3 * float(i)), Vector3(w, 0.2, 0.05), m["timber"], 0.01, bs)

# A crossing over a trench: sleepers on iron, `along` the way you walk it.
func crossing(at: Vector2, along: Vector2, span: float, wide: float, top: float) -> void:
	var bs := facing(along)
	solid(Vector3(wide, 0.16, span), Transform3D(bs, v3(at, top - 0.08)), m["plank"], 0.02)
	for x: float in [-0.36, 0.36]:
		block(v3(at, top - 0.21) + bs.x * x * wide, Vector3(0.2, 0.14, span), m["iron"], 0.01, bs)
	var n := int(span / 0.36)
	for i in n:
		block(v3(at, top + 0.012) + bs.z * (float(i) - float(n - 1) * 0.5) * 0.36, Vector3(wide + rng.randf_range(-0.12, 0.1), 0.05, 0.3), m["plank"], 0.01,
			bs * Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)))

# ------------------------------------------------------- crates and drums ---

func crate(at: Vector3, size: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0.0, size.y * 0.5, 0.0))
	solid(size, xf, m["crate"], 0.015)
	for s: float in [-0.5, 0.5]:
		for t: float in [-0.5, 0.5]:
			kit.box(Vector3(size.x + 0.04, 0.09, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(0.0, t * (size.y - 0.1), s * size.z)), m["plank"], false, 0.006)
			kit.box(Vector3(0.09, size.y, 0.05), xf * Transform3D(Basis.IDENTITY, Vector3(t * (size.x - 0.1), 0.0, s * size.z)), m["plank"], false, 0.006)

func drum(at: Vector3) -> void:
	kit.cyl(0.29, 0.29, 0.9, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.45, 0.0)), m["drum"], true, 16)
	for y: float in [0.3, 0.6, 0.88]:
		kit.cyl(0.303, 0.303, 0.04, Transform3D(Basis.IDENTITY, at + Vector3(0.0, y, 0.0)), m["drum"], false, 16)

# A breastwork of bags, chest high and solid (its bags added to `out`).
func breastwork(at: Vector3, yaw: float, l: float, out: Array) -> void:
	var b := Basis(Vector3.UP, yaw)
	kit.collide_box(Vector3(l, 1.2, 0.66), Transform3D(b, at + Vector3(0.0, 0.5, 0.0)), "sand")
	for c in 5:
		var n := int(l / 0.62)
		for i in n:
			for r in 2 if c < 3 else 1:
				var x := (float(i) - float(n - 1) * 0.5 + (0.25 if c % 2 == 1 else -0.1)) * 0.62
				out.append(Transform3D(b * Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), at + b * Vector3(x, 0.08 + 0.21 * float(c), (float(r) - 0.5) * 0.32 if c < 3 else 0.0)))

# ------------------------------------------------------------ the dugouts ---

# A slab of concrete over a room.
func slab(r: Rect2, under: float, top: float) -> void:
	var c := r.get_center()
	solid(Vector3(r.size.x, top - under, r.size.y), Transform3D(Basis.IDENTITY, Vector3(c.x, (top + under) * 0.5, c.y)), m["conc"], 0.04)

func door_frame(at: Vector2, out: Vector2, wide: float, floor_y: float, under: float) -> void:
	var bs := facing(out)
	for s: float in [-1.0, 1.0]:
		block(v3(at, (floor_y + under) * 0.5) + bs.x * s * (wide * 0.5 - 0.08), Vector3(0.18, under - floor_y, 0.24), m["timber"], 0.015, bs)
	block(v3(at, under - 0.09), Vector3(wide, 0.18, 0.26), m["timber"], 0.015, bs)

# What is in a dugout: posts and joists, bunks along the far wall, a table, a
# stove, crates, lamps. `back` is the way to its far wall.
func dugout(r: Rect2, back: Vector2, floor_y: float, under: float) -> void:
	var out := m
	m = dry
	var c := r.get_center()
	var side := Vector2(-back.y, back.x)
	var hb := absf(r.size.dot(back.abs())) * 0.5
	var hs := absf(r.size.dot(side.abs())) * 0.5
	var bs := facing(-back)
	var n := int(hs * 2.0 / 1.3)
	for i in n + 1:
		var p := c + side * (-hs + 0.15 + (hs * 2.0 - 0.3) * float(i) / float(n))
		block(v3(p, under - 0.08), Vector3(0.14, 0.16, hb * 2.0), m["timber"], 0.01, bs)
		block(v3(p + back * (hb - 0.1), (floor_y + under) * 0.5), Vector3(0.14, under - floor_y, 0.14), m["timber"], 0.01, bs)
	for y: float in [0.35, 0.8, 1.3, 1.85, 2.4, 2.8]:
		block(v3(c + back * (hb - 0.03), floor_y + y), Vector3(hs * 2.0, 0.22, 0.04), m["plank"], 0.005, bs)
	# bunks, two high, their blankets
	for s: float in [-1.0, 1.0]:
		var p := c + back * (hb - 0.6) + side * s * (hs - 1.25)
		for y: float in [0.45, 1.45]:
			solid(Vector3(2.0, 0.1, 0.85), Transform3D(bs, v3(p, floor_y + y)), m["plank"], 0.01)
			block(v3(p, floor_y + y + 0.1), Vector3(1.9, 0.12, 0.78), m["canvas"], 0.05, bs)
			block(v3(p, floor_y + y + 0.18) + bs.x * 0.75, Vector3(0.36, 0.11, 0.6), m["sack"], 0.05, bs)
		for q: Vector2 in [Vector2(-0.98, -0.4), Vector2(0.98, -0.4), Vector2(0.98, 0.4), Vector2(-0.98, 0.4)]:
			block(v3(p, floor_y + 0.95) + bs * v3(q, 0.0), Vector3(0.07, 1.9, 0.07), m["timber"], 0.005, bs)
	# a table and what is on it
	var t := c + back * 0.2
	solid(Vector3(1.5, 0.07, 0.8), Transform3D(bs, v3(t, floor_y + 0.78)), m["plank"], 0.01)
	for q: Vector2 in [Vector2(-0.66, -0.32), Vector2(0.66, -0.32), Vector2(0.66, 0.32), Vector2(-0.66, 0.32)]:
		block(v3(t, floor_y + 0.38) + bs * v3(q, 0.0), Vector3(0.07, 0.76, 0.07), m["timber"], 0.005, bs)
	kit.cyl(0.045, 0.04, 0.1, Transform3D(Basis.IDENTITY, v3(t, floor_y + 0.865) + bs.x * 0.3), m["iron"], false, 10)
	block(v3(t, floor_y + 0.83) - bs.x * 0.25, Vector3(0.5, 0.012, 0.36), m["canvas"], 0.0, bs * Basis(Vector3.UP, 0.2))
	# the stove, its pipe up through the roof
	var st := c + back * (hb - 0.45)
	kit.cyl(0.27, 0.25, 0.75, Transform3D(Basis.IDENTITY, v3(st, floor_y + 0.5)), m["iron"], true, 16)
	kit.cyl(0.07, 0.07, under - floor_y + 0.9, Transform3D(Basis.IDENTITY, v3(st, (floor_y + under) * 0.5 + 0.85)), m["iron"], false, 10)
	block(v3(st - back * 0.262, floor_y + 0.42), Vector3(0.2, 0.13, 0.02), m["lit"], 0.0, bs)
	main._omni(v3(st - back * 0.6, floor_y + 0.6), Color(1.0, 0.42, 0.16), 3.6, 1.4)
	lamp(v3(c + side * (hs - 0.02), floor_y + 2.2), v3(-side, 0.0), 7.5, 1.3)
	crate(v3(c - side * (hs - 0.55) + back * 0.1, floor_y), Vector3(0.8, 0.6, 0.55), 0.15)
	crate(v3(c - side * (hs - 0.5) + back * 0.1, floor_y + 0.6), Vector3(0.6, 0.4, 0.45), -0.1)
	m = out

# ----------------------------------------------------------- the magazine ---

# The hall the shells come up in: piers and a header at its trench end, the
# hood the rail climbs out of, noses in racks down both walls.
func magazine(floor_y: float, under: float) -> void:
	var out := m
	m = dry
	var conc: Material = m["conc"]
	for s: float in [-1.0, 1.0]:
		solid(Vector3(2.0, under - floor_y, 0.6), Transform3D(Basis.IDENTITY, Vector3(6.0 * s, (under + floor_y) * 0.5, 19.35)), conc, 0.05)
		for z: float in [19.35, 12.9]:
			block(Vector3(3.45 * s, under - 0.16, z), Vector3(3.1, 0.32, 0.5), conc, 0.03)
		# the racks: round pigeonholes in the wall, the shells' noses out of them
		for i in 2:
			var c := Vector3(6.94 * s, floor_y + 1.62, 14.75 + 3.05 * float(i))
			for k in 18:
				var a0 := TAU * float(k) / 18.0
				var a1 := TAU * float(k + 1) / 18.0
				beam(c + Vector3(0.0, sin(a0), cos(a0)) * 1.42, c + Vector3(0.0, sin(a1), cos(a1)) * 1.42, 0.14, 0.14, m["iron"], 0.01)
			_nose(Transform3D(Basis(Vector3.UP, PI * 0.5 * s), c + Vector3(5.96 * s, 0.0, 0.0)))
			kit.collide_box(Vector3(0.75, 2.2, 2.2), Transform3D(Basis.IDENTITY, c + Vector3(-0.3 * s, -0.1, 0.0)), "steel")
		for i in 3:
			lamp(Vector3(6.92 * s, floor_y + 2.78, 13.25 + 3.05 * float(i)), Vector3(-s, 0.0, 0.0), 8.0, 1.25)
		# the hood over the hoist: two walls
		solid(Vector3(0.45, 1.95, 3.6), Transform3D(Basis.IDENTITY, Vector3(1.86 * s, floor_y + 0.975, 15.9)), conc, 0.04)
	# guard plates from the hood out along the rail's foot, and the trough between
	# them shut (the shell hangs a metre over it: a man walked in under and wedged)
	for s: float in [-1.0, 1.0]:
		solid(Vector3(0.12, 1.0, 5.0), Transform3D(Basis.IDENTITY, Vector3(1.66 * s, floor_y + 0.5, 11.7)), gun.mat("plate"), 0.02)
		block(Vector3(1.66 * s, floor_y + 1.02, 11.7), Vector3(0.2, 0.08, 5.0), m["iron"], 0.01)
	kit.collide_box(Vector3(3.2, 1.0, 5.0), Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 0.5, 11.7)), "steel")
	var top := floor_y + 1.95
	solid(Vector3(4.17, 0.4, 3.2), Transform3D(Basis.IDENTITY, Vector3(0.0, top, 16.1)), conc, 0.04)
	solid(Vector3(4.17, 2.1, 0.5), Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y + 1.05, 17.6)), conc, 0.04)
	block(Vector3(0.0, floor_y + 0.9, 17.2), Vector3(3.3, 1.8, 0.05), m["dead"], 0.0)
	for i in 5:
		block(Vector3(-1.7 + 0.85 * float(i), top + 0.02, 14.49), Vector3(0.36, 0.3, 0.02), gun.mat("ochre"), 0.0)
	for i in 6:                                                # (rails cast into the roof)
		block(Vector3(0.0, under - 0.05, 13.4 + 1.1 * float(i)), Vector3(13.8, 0.12, 0.16), m["iron"], 0.01)
	crate(Vector3(-3.3, floor_y, 18.3), Vector3(1.0, 0.7, 0.7), 0.1)
	m = out

# The nose of a shell in a rack: the last of it, its first band.
func _nose(base: Transform3D) -> void:
	var sec: Array = [Vector2(0.0, 5.7), Vector2(1.25, 5.7), Vector2(1.25, 5.95)]
	for i in 8:
		var u := float(i + 1) / 8.0
		sec.append(Vector2(1.25 * pow(1.0 - u * u, 0.62), 5.95 + 0.75 * u))
	gun._turned(kit, sec, 26, gun.mat("plate"), base)
	gun._hoop(kit, 5.86, 1.1, 1.275, 0.09, gun.mat("ochre"), base, 26)

# ---------------------------------------------------------- up on the snow --

# Shells stacked on timber cradles along Z: `n` on the ground, one fewer on top
# if `two`.
func stack(at: Vector3, yaw: float, n: int, two: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	var spots: Array = []
	for i in n:
		spots.append(Vector3((float(i) - float(n - 1) * 0.5) * 2.95, 1.72, 4.4))
	for i in n - 1 if two else 0:
		spots.append(Vector3((float(i) - float(n - 2) * 0.5) * 2.95, 4.22, 4.4))
	for p: Vector3 in spots:
		gun.canister(kit, Transform3D(b * Basis(Vector3(0.0, 0.0, 1.0), rng.randf() * TAU), at + b * p))
		kit.collide_cyl(1.45, 7.6, Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), at + b * (p + Vector3(0.0, 0.0, -4.0))), "steel")
	for z: float in [-2.6, 0.2, 2.9]:
		block(at + b * Vector3(0.0, 0.12, z), Vector3(2.95 * float(n) + 0.4, 0.3, 0.34), m["timber"], 0.02, b)
		for s: float in [-1.0, 1.0]:
			solid(Vector3(0.3, 0.5, 0.5), Transform3D(b * Basis(Vector3(0.0, 0.0, 1.0), 0.5 * s), at + b * Vector3(s * (1.475 * float(n) - 0.2), 0.4, z)), m["timber"], 0.03)

# A floodlight mast: a lattice, its lamps turned on `on`; `fell`, snapped off
# low with the rest of it down in the snow, dark.
func mast(at: Vector3, on: Vector3, fell: bool, shadow: bool) -> void:
	const H := 11.0
	solid(Vector3(1.5, 0.7, 1.5), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.1, 0.0)), m["conc"], 0.05)
	var top := at + Vector3(0.0, H, 0.0)
	var stands := 2.4 if fell else H
	var feet := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var c := v3(feet[i], 0.0)
		var c1 := v3(feet[(i + 1) % 4], 0.0)
		var y0 := 0.4
		while y0 < stands - 0.1:
			var y1 := minf(y0 + 1.25, stands)
			var up := Vector3(0.0, y1, 0.0)
			var from := at + c * lerpf(0.5, 0.26, y0 / H) + Vector3(0.0, y0, 0.0)
			rod(from, at + c * lerpf(0.5, 0.26, y1 / H) + up, 0.035, m["iron"], -1.0, 5)
			rod(from, at + c1 * lerpf(0.5, 0.26, y1 / H) + up, 0.018, m["iron"], -1.0, 4)
			y0 = y1
	kit.collide_box(Vector3(0.9, stands, 0.9), Transform3D(Basis.IDENTITY, at + Vector3(0.0, stands * 0.5, 0.0)), "steel")
	if fell:
		var d := ((at - on) * Vector3(1.0, 0.0, 1.0)).normalized().rotated(Vector3.UP, 0.5)
		var a := at + Vector3(0.0, 2.3, 0.0)
		var e := at + d * 8.0 + Vector3(0.0, 0.35, 0.0)
		var sd := d.cross(Vector3.UP)
		for s: float in [-1.0, 1.0]:
			rod(a + sd * 0.3 * s, e + sd * 0.26 * s, 0.035, m["iron"], -1.0, 5)
			for i in 6:
				rod(a.lerp(e, float(i) / 6.0) + sd * 0.28 * s, a.lerp(e, float(i + 1) / 6.0) - sd * 0.28 * s, 0.018, m["iron"], -1.0, 4)
		_lamp_bank(e, -d, false)
		return
	var dir := (on - top).normalized()
	_lamp_bank(top, dir, true)
	var l := SpotLight3D.new()
	Build.props(l, {light_color = COLD, light_energy = 42.0, spot_range = 52.0, spot_angle = 36.0, spot_attenuation = 0.7, spot_angle_attenuation = 0.8, shadow_enabled = shadow,
		light_volumetric_fog_energy = 1.1})
	main.add_child(l)
	l.look_at_from_position(top + dir * 0.6, on, Vector3.UP)

func _lamp_bank(at: Vector3, dir: Vector3, on: bool) -> void:
	var b := Basis.looking_at(dir, Vector3.UP)
	var along := b * Basis(Vector3.RIGHT, PI * 0.5)
	block(at, Vector3(2.3, 0.1, 0.12), m["iron"], 0.01, b)
	for i in 4:
		for y: float in [-0.34, 0.34]:
			var p := at + b * Vector3(-0.84 + 0.56 * float(i), y, -0.15)
			kit.cyl(0.17, 0.25, 0.26, Transform3D(along, p), m["iron"], false, 14)
			kit.cyl(0.22, 0.22, 0.02, Transform3D(along, p + dir * 0.135), m["cold"] if on else m["dead"], false, 14, false)

# The slewing crane the shells are swung in by, one hung from it over the snow;
# `fell`, its jib down on the ground.
func crane(at: Vector3, yaw: float, fell: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	var paint: Material = gun.mat("ochre")
	solid(Vector3(2.4, 0.9, 2.4), Transform3D(b, at + Vector3(0.0, 0.35, 0.0)), m["conc"], 0.06)
	kit.cyl(0.75, 0.75, 0.5, Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.0, 0.0)), m["iron"], true, 24)
	solid(Vector3(1.5, 1.7, 1.7), Transform3D(b, at + b * Vector3(0.0, 2.1, 0.7)), gun.mat("plate"), 0.05)
	block(at + b * Vector3(0.0, 2.35, -0.17), Vector3(1.2, 0.9, 0.04), m["dead"], 0.0, b)
	solid(Vector3(1.7, 1.0, 1.1), Transform3D(b, at + b * Vector3(0.0, 1.75, 2.0)), m["conc"], 0.05)
	var foot := at + b * Vector3(0.0, 1.6, -0.2)
	var tip := at + b * (Vector3(1.5, 0.4, -7.6) if fell else Vector3(0.0, 10.4, -6.6))
	var side := b.x
	for s: float in [-1.0, 1.0]:
		beam(foot + side * 0.55 * s, tip + side * 0.16 * s, 0.14, 0.16, paint, 0.01)
		beam(foot + side * 0.4 * s + Vector3(0.0, 0.75, 0.0), tip + side * 0.12 * s + Vector3(0.0, 0.25, 0.0), 0.08, 0.09, paint, 0.01)
		for i in 9:
			var u0 := float(i) / 9.0
			var u1 := float(i + 1) / 9.0
			rod(foot.lerp(tip, u0) + side * lerpf(0.55, 0.16, u0) * s, foot.lerp(tip, u1) + side * lerpf(0.4, 0.12, u1) * s + Vector3(0.0, lerpf(0.75, 0.25, u1), 0.0), 0.028, paint, -1.0, 5)
	if fell:
		kit.collide_box(Vector3(1.0, 0.9, foot.distance_to(tip)), Transform3D(Basis.looking_at(tip - foot, Vector3.UP), (foot + tip) * 0.5), "steel")
		return
	for s: float in [-0.12, 0.12]:
		rod(at + b * Vector3(s, 3.1, 1.4), tip + side * s, 0.018, m["iron"], -1.0, 4)
	var hook := Vector3(tip.x, at.y + 7.4, tip.z)
	rod(tip, hook, 0.022, m["iron"], -1.0, 4)
	solid(Vector3(0.4, 0.6, 0.3), Transform3D(b, hook), m["iron"], 0.06)
	var cb := Basis(Vector3.UP, yaw + 1.1)
	var c := hook + Vector3(0.0, -2.75, 0.0)
	var tail := Transform3D(cb, c + cb * Vector3(0.0, 0.0, 4.4))
	for z: float in [-2.2, 2.2]:
		rod(hook + Vector3(0.0, -0.3, 0.0), c + cb * Vector3(0.0, 1.45, z), 0.016, m["iron"], -1.0, 4)
		gun._hoop(kit, 4.4 - z, 1.44, 1.485, 0.1, m["iron"], tail, 24)
	gun.canister(kit, tail)
	kit.collide_cyl(1.45, 7.6, Transform3D(cb * Basis(Vector3.RIGHT, PI * 0.5), c + cb * Vector3(0.0, 0.0, 0.4)), "steel")

# The spur line the shells come in on, along x, and a flat wagon stood on it.
func railway(x0: float, x1: float, z: float, wagon: float, h: Callable) -> void:
	var x := x0
	while x < x1:
		block(Vector3(x, float(h.call(x, z)) + 0.02, z), Vector3(0.24, 0.16, 2.5), m["timber"], 0.02, Basis(Vector3.UP, rng.randf_range(-0.03, 0.03)))
		x += 0.62
	for s: float in [-0.74, 0.74]:
		x = x0
		while x < x1 - 0.5:
			var e := minf(x + 4.0, x1)
			beam(Vector3(x, float(h.call(x, z)) + 0.17, z + s), Vector3(e, float(h.call(e, z)) + 0.17, z + s), 0.07, 0.14, m["iron"], 0.01)
			x = e
	var at := Vector3(wagon, float(h.call(wagon, z)) + 0.24, z)
	var flat := Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)
	solid(Vector3(11.4, 0.3, 2.6), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 1.05, 0.0)), m["plank"], 0.02)
	kit.collide_box(Vector3(11.4, 1.2, 2.3), Transform3D(Basis.IDENTITY, at + Vector3(0.0, 0.35, 0.0)), "steel")
	for s: float in [-1.0, 1.0]:
		block(at + Vector3(0.0, 0.85, 1.2 * s), Vector3(11.5, 0.3, 0.14), m["iron"], 0.01)
		for e: float in [-3.8, 3.8]:
			for w: float in [-0.85, 0.85]:
				kit.cyl(0.43, 0.43, 0.13, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at + Vector3(e + w, 0.43, 0.76 * s)), m["iron"], false, 20)
			block(at + Vector3(e, 0.5, 0.95 * s), Vector3(2.5, 0.3, 0.1), m["iron"], 0.02)
		for e: float in [-5.9, 5.9]:
			kit.cyl(0.19, 0.19, 0.4, Transform3D(flat, at + Vector3(e, 1.0, 0.8 * s)), m["iron"], false, 14)
	for e: float in [-2.6, 2.6]:
		block(at + Vector3(e, 1.32, 0.0), Vector3(0.4, 0.3, 2.3), m["timber"], 0.02)
	gun.canister(kit, Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(4.4, 2.85, 0.0)))
	kit.collide_cyl(1.45, 7.6, Transform3D(flat, at + Vector3(0.4, 2.85, 0.0)), "steel")

# A watchtower by the wire: its platform at `up`, sides of board and iron, a roof.
func watchtower(at: Vector3, yaw: float, up: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var c1 := Vector2(-c.y, c.x)
		beam(at + b * Vector3(c.x * 1.5, -0.2, c.y * 1.5), at + b * Vector3(c.x * 1.2, up + 3.15, c.y * 1.2), 0.2, 0.2, m["timber"], 0.02)
		kit.collide_box(Vector3(0.26, up, 0.26), Transform3D(b, at + b * Vector3(c.x * 1.4, up * 0.5, c.y * 1.4)), "wood")
		for y: float in [0.4, up * 0.5]:
			rod(at + b * Vector3(c.x * 1.45, y, c.y * 1.45), at + b * Vector3(c1.x * 1.35, y + up * 0.44, c1.y * 1.35), 0.05, m["timber"], -1.0, 6)
		var mid := (c + c1) * 0.5
		var side := Transform3D(b * Basis(Vector3.UP, atan2(mid.x, mid.y)), at + b * Vector3(mid.x * 1.5, up + 0.5, mid.y * 1.5))
		kit.box(Vector3(3.0, 1.0, 0.07), side, m["plank"] if c.x * c.y > 0.0 else m["sheet"], true, 0.0)
	solid(Vector3(3.2, 0.16, 3.2), Transform3D(b, at + Vector3(0.0, up - 0.08, 0.0)), m["plank"], 0.02)
	solid(Vector3(3.8, 0.1, 3.8), Transform3D(b * Basis(Vector3.RIGHT, 0.12), at + Vector3(0.0, up + 3.25, 0.0)), m["sheet"], 0.0)
	lamp(at + b * Vector3(1.1, up + 2.4, 1.1), b * Vector3(-0.7, 0.0, -0.7), 6.0, 1.2)

# ------------------------------------------------------------- the fence ----

# Concrete posts, woven wire 4 m high between them, barbed wire coiled along the
# top and along the foot outside. `gone` says where a panel is down.
func fence(hx: float, hz: float, h: Callable, gone: Callable) -> void:
	var link := SurfaceTool.new()
	link.begin(Mesh.PRIMITIVE_TRIANGLES)
	link.set_material(m["link"])
	var coils: Array = []
	var corners := [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var l := a.distance_to(b)
		var d := (b - a) / l
		var out := Vector2(d.y, -d.x)
		var bs := facing(out)
		var n := roundi(l / 3.0)
		for k in n:
			var p := a + d * l * float(k) / float(n)
			var q := a + d * l * float(k + 1) / float(n)
			var y0: float = h.call(p.x, p.y)
			var y1: float = h.call(q.x, q.y)
			block(v3(p, y0 + 2.0), Vector3(0.17, 4.5, 0.17), m["conc"], 0.02, bs * Basis(Vector3.RIGHT, rng.randf_range(-0.02, 0.02)))
			beam(v3(p, y0 + 4.2), v3(p + out * 0.45, y0 + 4.75), 0.09, 0.09, m["conc"], 0.01)
			var t0 := v3(p, y0 + 4.15)
			var t1 := v3(q, y1 + 4.15)
			if gone.call((p + q) * 0.5):
				t0 = v3(p + out * 3.4, y0 + 0.5 + rng.randf() * 0.7)
				t1 = v3(q + out * 3.3, y1 + 0.4 + rng.randf() * 0.7)
			else:
				for s: Array in [[0.15, 4.36], [0.3, 4.54], [0.45, 4.73]]:
					rod(v3(p + out * float(s[0]), y0 + float(s[1])), v3(q + out * float(s[0]), y1 + float(s[1])), 0.008, m["iron"], -1.0, 3, false)
				rod(t0, t1, 0.02, m["iron"], -1.0, 5, false)
				coils.append(Transform3D(facing(d), v3((p + q) * 0.5, (y0 + y1) * 0.5 + 4.65)))
			coils.append(Transform3D(facing(d), v3((p + q) * 0.5 + out * 1.1, (y0 + y1) * 0.5 + 0.4)))
			var w := p.distance_to(q)
			var at := 3.0 * float(k)
			for e: Array in [[v3(p, y0 - 0.1), Vector2(at, 0.0)], [t0, Vector2(at, 4.25)], [t1, Vector2(at + w, 4.25)], [v3(p, y0 - 0.1), Vector2(at, 0.0)], [t1, Vector2(at + w, 4.25)],
					[v3(q, y1 - 0.1), Vector2(at + w, 0.0)]]:
				link.set_normal(v3(out, 0.0))
				link.set_uv(e[1])
				link.add_vertex(e[0])
	var mi := MeshInstance3D.new()
	mi.mesh = link.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mi)
	main._lay_chunks([_coil()], [coils], 40.0)

# Three metres of coiled barbed wire along Z.
func _coil() -> Mesh:
	const TURNS := 8
	const SIDES := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m["iron"])
	var rings: Array = []
	for i in TURNS * SIDES + 1:
		var u := float(i) / float(TURNS * SIDES)
		var o := Vector3(cos(u * float(TURNS) * TAU), sin(u * float(TURNS) * TAU), 0.0)
		var c := o * (0.34 + 0.03 * sin(u * 37.0)) + Vector3(0.0, 0.0, (u - 0.5) * 3.1)
		rings.append([c + o * 0.011, c + Vector3(0.0, 0.0, 0.011) - o * 0.006, c - Vector3(0.0, 0.0, 0.011) - o * 0.006, o])
	for i in rings.size() - 1:
		var p: Array = rings[i]
		var q: Array = rings[i + 1]
		st.set_normal(p[3])
		for k in 3:
			var k1 := (k + 1) % 3
			for v: Vector3 in [p[k], q[k], q[k1], p[k], q[k1], p[k1]]:
				st.add_vertex(v)
		if i % 5 == 0:             # the barbs
			for s: float in [-1.0, 1.0]:
				for v: Vector3 in [Vector3.ZERO, Vector3(0.05 * s, 0.03, 0.03), Vector3(0.0, 0.012, 0.012)]:
					st.add_vertex((p[0] as Vector3) + v)
	return st.commit()

# ---------------------------------------------------------- what is beyond --

# The pines round it, thick to the south and the sides, gone down the slope to
# the north, where the city is.
func wood(h: Callable, hx: float, hz: float) -> void:
	var needles: Material = main._snowy("pine", Color(0.035, 0.085, 0.07), Color(0.08, 0.14, 0.11), 0.62, 0.9)
	var kinds: Array = []
	var xs: Array = []
	for i in 4:
		kinds.append(FortKit.pine(1640 + i, [9.0, 12.0, 15.0, 18.0][i], m["timber"], needles, 0.16))
		xs.append([])
	for i in 900:
		var a := rng.randf() * TAU
		var r := 54.0 + 190.0 * pow(rng.randf(), 1.5)
		var p := Vector2(sin(a), cos(a)) * r
		if absf(p.x) < hx + 5.0 and absf(p.y) < hz + 5.0:
			continue
		var north := smoothstep(0.35, 0.8, -p.y / r)
		if north > 0.0 and (rng.randf() < north * 0.93 or r < 95.0):
			continue
		xs[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.75, 1.2)),
			v3(p, float(h.call(p.x, p.y)) - 0.3)))
	main._lay_chunks(kinds, xs, 70.0)

# The city the Rooftops are in, seen from the hill: that block's own roofs, water
# towers and signs in the middle of it (x, z, width, depth, height, as roof_art.gd
# has them), the rest of it round them, nearly all dark.
const BLOCK := [[-45, -45, 30, 30, 14], [0, -45, 26, 26, 14], [45, -45, 24, 24, 14], [-45, 10, 28, 28, 18], [10, 5, 30, 30, 14], [10, 13, 22, 8, 18], [45, 45, 24, 24, 11],
	[-30, 52, 26, 26, 11], [5, 48, 20, 20, 11], [47, 0, 22, 24, 16], [-45, -17, 20, 12, 16], [-17, 30, 12, 10, 12.5]]
const STREET := -52.0

func _tower(k: FortKit, wall: Material, at: Vector3, w: float, d: float, top: float) -> void:
	k.box(Vector3(w, top - STREET, d), Transform3D(Basis.IDENTITY, at + Vector3(0.0, (top + STREET) * 0.5, 0.0)), wall, false, 0.0, false)

func city(at: Vector3) -> void:
	var k := FortKit.new(main)
	var wall := surface(Skyline, {})
	var r := RandomNumberGenerator.new()
	r.seed = 1699
	for e: Array in BLOCK:
		_tower(k, wall, at + Vector3(e[0], 0.0, e[1]), e[2], e[3], e[4])
		_tower(k, wall, at + Vector3(float(e[0]) + 4.0, 0.0, float(e[1]) - 3.0), 6.0, 5.0, float(e[4]) + 3.2)
	# (its flatiron, narrowing to a prow, and its round tower)
	for e: Vector2 in [Vector2(6.75, 13.0), Vector2(20.25, 7.0)]:
		var on := Basis(Vector3.UP, 0.2443)
		k.box(Vector3(e.y, 17.0 - STREET, 13.5), Transform3D(on, at + Vector3(-22.0, (17.0 + STREET) * 0.5, -23.0) + on.z * e.x), wall, false, 0.0, false)
	k.cyl(10.5, 10.5, 13.5 - STREET, Transform3D(Basis.IDENTITY, at + Vector3(74.0, (13.5 + STREET) * 0.5, 22.0)), wall, false, 24, false)
	for e: Vector3 in [Vector3(45, 14, -45), Vector3(-45, 18, 10), Vector3(45, 11, 45)]:
		var c := at + e + Vector3(-6.0, 0.0, 5.0)
		k.cyl(2.2, 2.2, 4.0, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 5.2, 0.0)), m["dead"], false, 12, false)
		k.cyl(2.5, 0.1, 1.3, Transform3D(Basis.IDENTITY, c + Vector3(0.0, 7.8, 0.0)), m["dead"], false, 12, false)
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			k.box(Vector3(0.3, 3.4, 0.3), Transform3D(Basis.IDENTITY, c + Vector3(s.x * 1.6, 1.6, s.y * 1.6)), m["dead"], false, 0.0, false)
	# its three billboards, where roof_boards.gd stands them
	for e: Array in [["incisor", Vector3(-43.0, 24.7, 19.5), 0.384, Vector2(14.0, 7.0), 0.8], ["jubilee", Vector3(-19.6, 25.7, -13.4), 0.244, Vector2(14.0, 7.0), 1.1], ["halls", Vector3(38.3, 21.9, -4.2), -1.31, Vector2(16.0, 5.333), 1.6]]:
		var q := QuadMesh.new()
		q.size = e[3]
		q.material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_texture = load("res://boards/%s.res" % e[0]), albedo_color = Color.WHITE * float(e[4])})
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(Basis(Vector3.UP, e[2]), at + (e[1] as Vector3))
		main.add_child(mi)
	# the rest, on the block's own grid: taller toward its middle and its far side
	for i in range(-13, 14):
		for j in range(-9, 5):
			if absi(i) <= 1 and absi(j) <= 1:
				continue
			var far := absf(float(i)) / 13.0
			var c := at + Vector3(float(i) * 46.0 + r.randf_range(-7.0, 7.0), 0.0, float(j) * 46.0 + r.randf_range(-7.0, 7.0))
			if r.randf() < 0.08 + 0.5 * far * far or c.z > -absf(c.x) * 0.95 - 120.0:
				continue                       # (only down on the plain: the hill comes round at the sides)
			var top := r.randf_range(-22.0, 16.0) * (1.0 - 0.3 * far) + 46.0 * pow(r.randf(), 3.5) * (1.0 - far) + (12.0 if j < -2 else 0.0)
			if j > 0 and absi(i) <= 2:
				top = minf(top, 1.0)                # (nothing before the block itself tall enough to hide it)
			var w := r.randf_range(17.0, 32.0)
			var d := r.randf_range(17.0, 32.0)
			_tower(k, wall, c, w, d, top)
			if r.randf() < 0.45:
				_tower(k, wall, c + Vector3(w * r.randf_range(-0.2, 0.2), 0.0, 0.0), w * 0.5, d * 0.5, top + r.randf_range(4.0, 13.0))
			if r.randf() < 0.2:
				k.box(Vector3(0.5, 14.0, 0.5), Transform3D(Basis.IDENTITY, c + Vector3(0.0, top + 7.0, 0.0)), m["dead"], false, 0.0, false)
	k.commit(main)
	k.body.queue_free()

# ------------------------------------------------------------ the typhoon ----

# Snow heaped in a long soft mound (`hard`: it stops a round, and you).
func drift(at: Vector3, size: Vector3, yaw: float, hard: bool) -> void:
	var b := Basis(Vector3.UP, yaw)
	kit.arrays(FortKit.rock(int(absf(at.x * 13.0 + at.z * 7.0)) + 1700, Vector3.ONE).surface_get_arrays(0),
		Transform3D(b * Basis.from_scale(size * Vector3(1.15, 1.0, 1.15)), at + Vector3(0.0, size.y * 0.1, 0.0)), m["drift"], hard)
	if hard:
		kit.collide_box(size * Vector3(0.78, 0.9, 0.78), Transform3D(b, at + Vector3(0.0, size.y * 0.3, 0.0)), "snow")

# Ice hung along an edge from a to b, every spike its own length.
func icicles(a: Vector3, b: Vector3, most: float, out: Array) -> void:
	var n := int(a.distance_to(b) / 0.17)
	for i in n:
		if rng.randf() < 0.35:
			continue
		var l := most * (0.15 + 0.85 * pow(rng.randf(), 2.2))
		out.append(Transform3D(Basis.from_scale(Vector3(0.7 + l * 0.5, l, 0.7 + l * 0.5)), a.lerp(b, (float(i) + rng.randf()) / float(n)) - Vector3(0.0, l * 0.5, 0.0)))

func hang(ice: Array) -> void:
	var c := CylinderMesh.new()
	Build.props(c, {top_radius = 0.035, bottom_radius = 0.003, height = 1.0, radial_segments = 6, rings = 1, cap_bottom = false})
	c.material = Build.mat({albedo_color = Color(0.62, 0.74, 0.88), roughness = 0.12, metallic_specular = 0.8})
	main._lay_chunks([c], [ice], 30.0)

# What has been torn loose: corrugated sheets and planks flat on the snow.
func torn(spots: Array) -> void:
	for p: Vector3 in spots:
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.07, 0.07)) * Basis(Vector3.BACK, rng.randf_range(-0.07, 0.07))
		if rng.randf() < 0.55:
			kit.box(Vector3(rng.randf_range(0.9, 1.3), 0.03, rng.randf_range(1.7, 2.6)), Transform3D(b, p + Vector3(0.0, 0.09, 0.0)), m["sheet"], false, 0.0)
		else:
			kit.box(Vector3(0.2, 0.045, rng.randf_range(1.6, 3.0)), Transform3D(b, p + Vector3(0.0, 0.08, 0.0)), m["plank"], false, 0.0)
