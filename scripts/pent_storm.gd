extends RefCounted
# ---------------------------------------------------------------------------
# The Penthouse with the typhoon in it (main.gd `_typhoon`; pent_art.gd makes
# this): the north glass and the east blown in bay by bay (pent_shell.gd `TY`),
# what that threw about, the rain still driving in at every hole and down
# through the lantern, and the water it has let in: `_deep` is where that lies
# and where it has run, and the floors are drawn wet by it, and your feet sound
# in it. What is out, down or gone of the rooms' own things they leave out or
# lay down themselves (`art.gale`).
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Kit = preload("res://scripts/pent_kit.gd")
const Shell = preload("res://scripts/pent_shell.gd")
const DOTS := 2.0                    # of the water's map, a metre
const PANES := [[-2.42, -0.04, 0.30, 4.99], [0.04, 2.42, 0.30, 4.99], [-2.42, 2.42, 5.11, 6.86]]

# How the water has got from one room into the next: [where it comes in, into
# which room, how far it has run].
const RUNS := [[Vector2(-14.0, -26.4), 9, 4.6], [Vector2(14.6, -26.4), 13, 4.0], [Vector2(7.6, -26.4), 16, 3.0], [Vector2(40.0, -26.4), 14, 4.0], [Vector2(26.0, -14.0), 13, 4.2],
	[Vector2(37.0, -4.0), 6, 4.4], [Vector2(26.0, 14.25), 11, 3.4], [Vector2(47.0, 24.7), 17, 3.6], [Vector2(44.0, 19.4), 12, 2.8], [Vector2(37.0, 4.0), 6, 3.8], [Vector2(6.1, 6.1), 11, 2.6], [Vector2(-6.1, -6.1), 9, 2.6], [Vector2(6.1, -6.1), 13, 2.6], [Vector2(-6.1, 6.1), 8, 2.6]]

var art: RefCounted
var holes: Array[Dictionary] = []    # each bay with its glass gone
var _by := {}                        # by the room it is in
var _lies: Image

func _init(a: RefCounted) -> void:
	art = a
	for s in 2:
		for q: int in Shell.TY[s]:
			var f := Transform3D(Basis.IDENTITY, Vector3(-47.5 + 5.0 * float(q), 0.0, -35.0)) if s == 0 else Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(50.0, 0.0, -32.5 + 5.0 * float(q)))
			var h := {"f": f, "in": f.basis.z, "room": int(art.room_at(Vector2((f * Vector3(0, 0, 1)).x, (f * Vector3(0, 0, 1)).z)))}
			holes.append(h)
			if not _by.has(h["room"]):
				_by[h["room"]] = []
			(_by[h["room"]] as Array).append(h)

# Is the glass gone beside this place?
func open_at(p: Vector2) -> bool:
	for h in holes:
		var o: Vector3 = (h["f"] as Transform3D).affine_inverse() * Vector3(p.x, 0.0, p.y)
		if absf(o.x) < 2.7 and o.z > -1.0 and o.z < 2.2:
			return true
	return false

func all() -> void:
	_water()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6150
	for h in holes:
		art.kit.room = h["room"]
		_teeth(h["f"], rng)
		_shards(h["f"], rng)
	_papers(rng)
	for room: int in _by:
		_driven(room)
	_lantern()

# ---- the water ----

func _deep(p: Vector2, room: int) -> float:
	var v := 0.0
	for h: Dictionary in _by.get(room, []):
		var o: Vector3 = (h["f"] as Transform3D).affine_inverse() * Vector3(p.x, 0.0, p.y)
		v = maxf(v, 1.25 - sqrt(pow(o.z / 7.2, 2.0) + pow(o.x / 4.2, 2.0)))
	for r: Array in RUNS:
		if int(r[1]) == room:
			v = maxf(v, 1.05 - p.distance_to(r[0]) / float(r[2]))
	match room:
		art.ROUND:
			v = maxf(v, 1.35 - p.length() / 9.5)
		art.NORTH:                            # (down it from the gallery to the round hall)
			v = maxf(v, 0.92 - pow(absf(p.x + 0.7 * sin(p.y * 0.5)) / 3.0, 2.0) * 0.55)
		art.SOUTH, art.WEST, art.EAST:
			v = maxf(v, 1.0 - (p.length() - 9.0) / 6.0)
		art.POOL:                             # (it has come up over its lip)
			var r: Rect2 = art.POOL_AT
			v = maxf(v, 1.15 - p.distance_to(p.clamp(r.position, r.end)) / 5.4)
	return clampf(v, 0.0, 1.0)

func _water() -> void:
	var n := Vector2i(int(100.0 * DOTS), int(70.0 * DOTS))
	_lies = Image.create(n.x, n.y, false, Image.FORMAT_R8)
	for y in n.y:
		for x in n.x:
			var p := Vector2((float(x) + 0.5) / DOTS - 50.0, (float(y) + 0.5) / DOTS - 35.0)
			var v := _deep(p, art.room_at(p))
			if v > 0.0:
				_lies.set_pixel(x, y, Color(v, 0.0, 0.0))
	(art.mats[Kit.FLOOR] as ShaderMaterial).set_shader_parameter("wet_map", ImageTexture.create_from_image(_lies))
	(art.mats[Kit.WATER] as ShaderMaterial).set_shader_parameter("rough_water", 1.0)
	(art.mats[Kit.CLOTH] as ShaderMaterial).set_shader_parameter("blow", 0.035)
	art.tell("sky_col", art.SKY * art.OPEN)   # (nothing between it and the rooms now)
	art.tell("ball_at", Vector3(31.0, 0.5, 14.0))      # (the club's ball is on the floor: pent_rooms.gd `_ball_down`)
	art.tell("ball_turn", 0.0)
	art.tell("lit", 0.5)

# How high it stands on the floor at a place, -INF where it doesn't.
func wet(p: Vector3) -> float:
	var c := Vector2i(int((p.x + 50.0) * DOTS), int((p.z + 35.0) * DOTS))
	if p.y > 0.3 or p.y < -0.2 or not Rect2i(Vector2i.ZERO, _lies.get_size()).has_point(c):
		return -INF
	return 0.012 if _lies.get_pixelv(c).r > 0.5 else -INF

# ---- the glass ----

# What is left of a bay's panes in their bars: teeth, longest at the corners.
func _teeth(f: Transform3D, rng: RandomNumberGenerator) -> void:
	var kit: Kit = art.kit
	for q in 3:
		var p: Array = PANES[q]
		if q == 2 and rng.randf() < 0.45:             # (the pane over the bar held)
			kit.use(0, Color.WHITE, rng.randf())
			kit.quad(Kit.PANE, f * Vector3(p[0], p[2], 0.0), f * Vector3(p[1], p[2], 0.0), f * Vector3(p[1], p[3], 0.0), f * Vector3(p[0], p[3], 0.0),
				Vector2(p[0], p[2]), Vector2(p[1], p[2]), Vector2(p[1], p[3]), Vector2(p[0], p[3]))
			continue
		var c := [Vector2(p[0], p[2]), Vector2(p[1], p[2]), Vector2(p[1], p[3]), Vector2(p[0], p[3])]
		for i in 4:
			var a: Vector2 = c[i]
			var b: Vector2 = c[(i + 1) % 4]
			var d := (b - a).normalized()
			var n := Vector2(-d.y, d.x)
			var len := a.distance_to(b)
			var s := 0.0
			while s < len - 0.03:
				var w := minf(rng.randf_range(0.09, 0.48), len - s)
				var tall := rng.randf_range(0.02, 0.20) if rng.randf() < 0.68 else rng.randf_range(0.22, 0.75)
				var e := minf(s + w * 0.5, len - s - w * 0.5)
				tall *= 1.0 + 1.7 * exp(-e * e * 7.0)
				var tip := a + d * (s + w * rng.randf_range(0.15, 0.85)) + n * tall
				var o := a + d * s
				var v := a + d * (s + w)
				kit.use(2, Color(0.84, 0.94, 0.92), rng.randf())
				kit.tri(Kit.PANE, f * Vector3(o.x, o.y, 0.0), f * Vector3(v.x, v.y, 0.0), f * Vector3(tip.x, tip.y, 0.0))
				s += w

# ...and what isn't: on the floor inside, thick by the sill and thin further in.
func _shards(f: Transform3D, rng: RandomNumberGenerator) -> void:
	var kit: Kit = art.kit
	kit.small = true
	for q in 96:
		var o := Vector3(rng.randf_range(-2.9, 2.9), 0.0, 0.42 + 5.2 * pow(rng.randf(), 2.0))
		_shard(kit, f * o, rng.randf_range(0.02, 0.075) * (2.4 if rng.randf() < 0.14 else 1.0), rng)
	kit.small = false

static func _shard(kit: Kit, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.22, 0.22))
	var a0 := rng.randf() * TAU
	var pt: Array[Vector3] = []
	for k in 3:
		var a := a0 - TAU * (float(k) + rng.randf_range(-0.25, 0.25)) / 3.0
		pt.append(at + Vector3(0.0, 0.008 + r * 0.18, 0.0) + b * (Vector3(cos(a), 0.0, sin(a)) * r * rng.randf_range(0.7, 1.5)))
	kit.use(Kit.PORCELAIN, Color(0.44, 0.55, 0.55) * rng.randf_range(0.55, 1.25), rng.randf())
	kit.tri(Kit.SOLID, pt[0], pt[1], pt[2])

# ---- what it has thrown about ----

const LITTER := [[Rect2(-46.0, -33.6, 92.0, 6.2), 1, 80], [Rect2(-2.8, -25.8, 5.6, 16.0), 3, 20], [Rect2(-7.0, -7.0, 14.0, 14.0), 2, 22], [Rect2(20.0, 25.8, 28.0, 7.6), 0, 30],
	[Rect2(28.0, 9.6, 15.0, 13.6), 12, 22], [Rect2(-22.0, -25.6, 14.0, 4.6), 9, 12], [Rect2(12.4, -25.6, 11.0, 6.0), 13, 12], [Rect2(20.0, -2.8, 28.0, 5.6), 6, 18], [Rect2(27.4, -25.8, 20.0, 4.6), 14, 12]]

# Paper, off every desk and shelf the wind could reach, and leaves off the palms.
func _papers(rng: RandomNumberGenerator) -> void:
	var kit: Kit = art.kit
	kit.small = true
	for l: Array in LITTER:
		kit.room = l[1]
		var r: Rect2 = l[0]
		for q in int(l[2]):
			var p := Vector3(rng.randf_range(r.position.x, r.end.x), rng.randf_range(0.006, 0.016), rng.randf_range(r.position.y, r.end.y))
			var b := Basis(Vector3.UP, rng.randf() * TAU)
			if rng.randf() < 0.78:
				var w := 0.13
				var d := rng.randf_range(0.17, 0.20)
				var up := rng.randf_range(0.0, 0.09) if rng.randf() < 0.5 else 0.0
				kit.use(Kit.PAPER, Color(0.80, 0.78, 0.71) * rng.randf_range(0.7, 1.0), rng.randf())
				var m := [Vector3(-w, 0.0, d), Vector3(w, 0.0, d), Vector3(w, 0.004, -d * 0.2), Vector3(-w, 0.004, -d * 0.2), Vector3(w, up, -d), Vector3(-w, up, -d)]
				for k in 6:
					m[k] = p + b * (m[k] as Vector3)
				kit.facet(Kit.SOLID, m[0], m[1], m[2], m[3], Vector3.UP, Vector2(0, 0.38), Vector2(0.26, 0.38), Vector2(0.26, 0.16), Vector2(0, 0.16))
				kit.facet(Kit.SOLID, m[3], m[2], m[4], m[5], Vector3.UP, Vector2(0, 0.16), Vector2(0.26, 0.16), Vector2(0.26, 0), Vector2(0, 0))
			else:
				kit.use(0, Color(0.20, 0.30, 0.13).lerp(Color(0.34, 0.28, 0.12), rng.randf()), rng.randf())
				kit.blade(p + Vector3(0.0, 0.015, 0.0), b.x + Vector3(0.0, 0.05, 0.0), rng.randf_range(0.25, 0.6), 0.05, 0.05, 3)
	kit.small = false

# ---- the rain that is in here ----

# A room's holes: three sheets of it coming in at each, on the slant.
func _driven(room: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Dictionary in _by[room]:
		var f: Transform3D = h["f"]
		for q in 3:
			var foot: float = [1.5, 2.9, 4.6][q]
			var top := 0.10 + 0.16 * float(q)
			var high := 6.7 - 0.7 * float(q)
			var long := Vector2(foot - top, high).length()
			var c := [Vector3(-2.35, high, top), Vector3(2.35, high, top), Vector3(2.35 + 0.35 * float(q), 0.01, foot), Vector3(-2.35 - 0.35 * float(q), 0.01, foot)]
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2((c[k] as Vector3).x + float(q) * 7.3 + f.origin.x * 1.7 + f.origin.z, 0.0 if k < 2 else long))
				st.set_color(Color(1.0, 1.0, 1.0, (0.52 if k < 2 else 0.10) - 0.10 * float(q)))
				st.add_vertex(f * (c[k] as Vector3))
	_hang(st.commit(), room, 0.42)

# ...and down through the round hall, in rings.
func _lantern() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 20
	for r: float in [0.55, 1.5, 2.6, 3.7, 4.7]:
		for i in N:
			var a := TAU * float(i) / float(N)
			var b := TAU * float(i + 1) / float(N)
			for k: Array in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
				st.set_uv(Vector2(float(k[0]) * r + r * 5.0, 12.2 * float(k[1])))
				st.set_color(Color(1.0, 1.0, 1.0, 0.34 - 0.10 * float(k[1])))
				st.add_vertex(Vector3(cos(float(k[0])) * r, 12.2 - 12.18 * float(k[1]), sin(float(k[0])) * r))
	_hang(st.commit(), art.ROUND, 0.5)

func _hang(mesh: Mesh, room: int, size: float) -> void:
	var m: ShaderMaterial = art.city._mat("res://scripts/pent_downpour.gdshader")
	m.set_shader_parameter("size", size)
	art.city.sheets.append(m)
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = mesh, material_override = m, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, layers = 1 | int(Kit.SIDE[room])})
	(art.homes[room] as Node3D).add_child(mi)

# ---- what it sounds like ----

# The rain and the wind, loud wherever the glass is gone.
func sound() -> void:
	for p: Array in [[Vector3(-32.5, 2.5, -33.5), 1.0], [Vector3(-8.0, 2.5, -33.5), 0.92], [Vector3(15.0, 2.5, -33.5), 1.06], [Vector3(38.0, 2.5, -33.5), 0.86], [Vector3(48.0, 2.5, -12.5), 0.98],
			[Vector3(48.0, 2.5, 10.0), 1.08], [Vector3(48.0, 2.5, 25.5), 0.9]]:
		_loop("rain", p[0], 3.0, 6.0, 42.0, 1.0)
		_loop("wind", (p[0] as Vector3) + Vector3(0.0, 1.5, 0.0), 1.0, 5.0, 38.0, float(p[1]))
	_loop("rain", Vector3(0.0, 1.0, 0.0), 1.0, 6.0, 40.0, 1.12)
	_loop("wind", Vector3(0.0, 11.0, 0.0), 0.0, 6.0, 34.0, 0.78)

func _loop(key: String, at: Vector3, db: float, unit: float, far: float, pitch: float) -> void:
	var snd := AudioStreamPlayer3D.new()
	Build.props(snd, {stream = Sfx._stream(key), volume_db = db, unit_size = unit, max_distance = far, pitch_scale = pitch, position = at})
	art.main.add_child(snd)
	snd.play()
