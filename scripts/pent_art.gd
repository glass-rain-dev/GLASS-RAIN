extends RefCounted
# ---------------------------------------------------------------------------
# The Penthouse: what stands where, and the making of it. main.gd (LEVEL 6) has
# the place built and stands the garrison; here are its walls and the ways
# through them (`WALLS`), its rooms (`plan_of`), its light and its air. Every
# piece is made solid and drawn side by side in the scripts this makes:
# pent_shell.gd the walls, floors, ceilings and glass, pent_rooms.gd what each
# room is furnished with, out of pent_stuff.gd's pieces, pent_rain.gd the glass
# hung in the round hall, pent_city.gd the city under it all; pent_storm.gd is
# what the typhoon has done. Only what can be seen from where you stand is
# drawn (`look_from`), and the light no lamp throws straight was worked out
# beforehand: tools/bake_penthouse.gd, to be run again whenever a wall or a
# lamp here is moved.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Tex = preload("res://scripts/tex.gd")
const Kit = preload("res://scripts/pent_kit.gd")
const MarshKit = preload("res://scripts/marsh_kit.gd")
const Shell = preload("res://scripts/pent_shell.gd")
const City = preload("res://scripts/pent_city.gd")
const Rooms = preload("res://scripts/pent_rooms.gd")
const Rain = preload("res://scripts/pent_rain.gd")
const Life = preload("res://scripts/pent_life.gd")
const Storm = preload("res://scripts/pent_storm.gd")

const TOP := 7.0                     # under the roof
const ROOF := 7.6                    # and over it
const W := 49.85                     # the inside of the glass
const D := 34.85
const HALL := 3.4                    # half a corridor
const RING := 8.6                    # the round hall
const RING_OUT := 9.5
const HOLES := [Rect2(-20.1, 8.6, 11.2, 11.2), Rect2(30.4, 12.9, 11.2, 11.2), Rect2(-49.0, 25.5, 9.0, 9.0)]   # where a pod comes in: the lounge, the club, the foyer's end

enum {FOYER, GALLERY, ROUND, NORTH, SOUTH, WEST, EAST, LIBRARY, LOUNGE, DINING, KITCHEN, STUDY, CLUB, BEDROOM, POOL, PANTRY, DRESSING, BAR, COLD, OUTSIDE}

# Every wall inside: [which way it runs, where its middle is, how thick, from,
# to, the ways through it: [where along it, half its width, its head]].
const DOOR := 3.4
const WALLS := [
	["z", -3.8, 0.8, 8.3, 24.3, [[15.0, 1.25, DOOR]]], ["z", -3.8, 0.8, -26.3, -8.3, [[-15.0, 1.25, DOOR]]],
	["z", 3.8, 0.8, 8.3, 24.3, [[15.0, 1.25, DOOR]]], ["z", 3.8, 0.8, -26.3, -8.3, [[-15.0, 1.25, DOOR]]],
	["x", 3.8, 0.8, -W, -8.3, [[-37.0, 1.25, DOOR]]], ["x", -3.8, 0.8, -W, -8.3, [[-37.0, 1.25, DOOR], [-29.05, 1.2, 3.2]]],
	["x", 3.8, 0.8, 8.3, W, [[37.0, 1.25, DOOR]]], ["x", -3.8, 0.8, 8.3, W, [[37.0, 1.25, DOOR]]],
	["x", 24.7, 0.8, -W, W, [[-14.0, 1.4, DOOR], [0.0, HALL, 4.6], [14.0, 1.4, DOOR], [47.0, 1.2, 3.2]]],
	["x", -26.7, 0.8, -W, W, [[-14.0, 1.4, DOOR], [0.0, HALL, 4.6], [7.6, 1.2, 3.2], [14.6, 1.4, DOOR], [40.0, 1.4, DOOR]]],
	["z", -26.0, 0.8, 4.2, 24.3, [[14.25, 1.25, DOOR]]], ["z", -26.0, 0.8, -26.3, -4.2, [[-22.8, 1.2, 3.2], [-14.0, 1.25, DOOR]]],
	["z", 26.0, 0.8, 4.2, 24.3, [[14.25, 1.25, DOOR]]], ["z", 26.0, 0.8, -26.3, -4.2, [[-14.0, 1.25, DOOR]]],
	["z", -31.9, 0.4, -10.4, -4.2, [[-7.2, 1.2, 3.2]]], ["x", -10.2, 0.4, -32.1, -26.4, []],      # the pantry
	["z", 11.2, 0.4, -26.3, -20.2, [[-23.2, 1.2, 3.2]]], ["x", -20.4, 0.4, 4.2, 11.4, []],         # the dressing room
	["z", 44.0, 0.4, 14.8, 24.3, [[19.4, 1.2, 3.2]]], ["x", 15.0, 0.4, 43.8, W, []],              # the bar
	["z", -32.2, 0.4, -26.3, -19.2, [[-22.8, 1.2, 3.2]]], ["x", -19.4, 0.4, -32.4, -26.4, []],     # the cold room
]

var main: Node3D
var nav: Node3D
var fk: RefCounted                   # main's FortKit, for what is solid and on the navmesh
var gale := false
var title := false                   # only what the title's backdrop sees
var kit: Kit
var shell: Shell
var furnish: Rooms
var rain: Rain
var life: Life
var city: City
var storm: Storm                     # what the typhoon has done (`gale`)
var solids: StaticBody3D             # what is solid and off the navmesh
var homes: Array[Node3D] = []        # a room's own node each
var mats := {}
var lit: Array[ShaderMaterial] = []  # everything lit by pent.gdshaderinc
var lamps: Array = []                # for the bake: [where, colour, strength, reach, live, the way it points, half its cone]
var glows: Array = []                # the lamps that are lights: [light, its strength, its room, how it wavers]
var plugs: Array = []                # each hole's kit, its node
var over: Node3D                     # the hole being laid: what hangs in it goes with it
var flights: Array = []
var moves: Array = []                # what turns by itself: [its node, about what, how fast]
var flames: Array = []               # candles and the fire: [where, how tall, its room]
var ways: Array = []                 # every way through a wall: [where in it, half, 0, head, thick, runs, wall]
var _seen: PackedInt32Array          # which rooms each place sees (the bake's)
var _cell := -1

func _init(owner: Node3D, region: Node3D, fort: RefCounted, typhoon: bool, title_ := false) -> void:
	main = owner
	nav = region
	fk = fort
	gale = typhoon
	title = title_
	solids = StaticBody3D.new()
	main.add_child(solids)
	for i in Kit.ROOMS:
		var n := Node3D.new()
		n.name = "Room%d" % i
		main.add_child(n)
		homes.append(n)
	for w: Array in WALLS:
		for g: Array in w[5]:
			var at := Vector2(float(g[0]), float(w[1])) if w[0] == "x" else Vector2(float(w[1]), float(g[0]))
			ways.append([at, float(g[1]), 0.0, float(g[2]), float(w[2]), w[0]])
	_make()
	kit = Kit.new()
	kit.mats = mats
	kit.homes = homes
	shell = Shell.new(self)
	city = City.new(self)
	furnish = Rooms.new(self)
	if gale:
		storm = Storm.new(self)

static func roll(p: Vector3, key := 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([key, roundi(p.x * 8.0), roundi(p.y * 8.0), roundi(p.z * 8.0)])
	return rng

# The same number for the same place every time, 0 to 1 (main.gd _ty_hash).
static func ty_hash(p: Vector3) -> float:
	var v := Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1030, 1.0), fposmod(p.z * 0.0973, 1.0))
	v += Vector3.ONE * v.dot(Vector3(v.y, v.z, v.x) + Vector3.ONE * 33.33)
	return fposmod((v.x + v.y) * v.z, 1.0)

# ---- what it is made of ----

func shaded(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m

# ...and lit as everything here is.
func dress(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("relief", MarshKit.relief())
	m.set_shader_parameter("waterline", -100.0)
	m.set_shader_parameter("bounce", BOUNCE)
	var light := light_of(gale)
	if light.is_empty():
		m.set_shader_parameter("seen", 0.0)
	else:
		m.set_shader_parameter("lamp_map", light["lamp"])
		m.set_shader_parameter("way_map", light["way"])
		m.set_shader_parameter("pane_map", light["pane"])
	lit.append(m)
	return m

func _make() -> void:
	mats[Kit.SOLID] = dress(shaded("res://scripts/pent_solid.gdshader"))
	mats[Kit.FLOOR] = dress(shaded("res://scripts/pent_floor.gdshader"))
	mats[Kit.GLOW] = dress(shaded("res://scripts/pent_glow.gdshader"))
	mats[Kit.SHADE] = Build.mat({albedo_color = Color.BLACK})
	mats[Kit.CLOTH] = dress(shaded("res://scripts/pent_cloth.gdshader"))
	mats[Kit.LEAF] = dress(shaded("res://scripts/pent_leaf.gdshader"))
	mats[Kit.PANE] = dress(shaded("res://scripts/pent_glass.gdshader"))
	mats[Kit.FLUTE] = mats[Kit.PANE]
	mats[Kit.WATER] = dress(shaded("res://scripts/pent_water.gdshader"))
	(mats[Kit.SOLID] as ShaderMaterial).set_shader_parameter("star_map", stars())
	var light := light_of(gale)
	if not light.is_empty():
		_seen = light["seen"]

# The light as it was worked out (tools/bake_penthouse.gd), made ready once a session.
static var _lights := {}

static func light_of(typhoon: bool) -> Dictionary:
	var path := "res://models/pent_light%s.res" % ("_gale" if typhoon else "")
	if _lights.has(path):
		return _lights[path]
	if not ResourceLoader.exists(path) or OS.get_environment("PENT_DARK") == "1":
		return {}
	var res := load(path)
	var out := {"seen": res.get_meta("seen"), "lamp_raw": res.get_meta("lamp_raw"), "pane_raw": res.get_meta("pane_raw")}
	for q: Array in [["lamp", Image.FORMAT_RGBE9995], ["way", Image.FORMAT_RGBA8], ["pane", Image.FORMAT_RGBA8]]:
		var raw: PackedByteArray = res.get_meta(q[0] + "_raw")
		var slices: Array[Image] = []
		var one := 208 * 27 * 4
		for z in 148:
			slices.append(Image.create_from_data(208, 27, false, q[1], raw.slice(z * one, (z + 1) * one)))
		var t := ImageTexture3D.new()
		t.create(q[1], 208, 27, 148, false, slices)
		out[q[0]] = t
	_lights[path] = out
	return out

# The study's ceiling: a summer's sky, gold on blue, some of it joined up into
# figures nobody has named. Red a star, green a line.
static var _stars: ImageTexture

static func stars() -> ImageTexture:
	if _stars != null:
		return _stars
	const N := 1024
	var im := Image.create(N, N, false, Image.FORMAT_RG8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var dot := func(c: Vector2, r: float, bright: float) -> void:
		var k := ceili(r * 1.6)
		for y in range(maxi(0, int(c.y) - k), mini(N, int(c.y) + k + 1)):
			for x in range(maxi(0, int(c.x) - k), mini(N, int(c.x) + k + 1)):
				var d := Vector2(x, y).distance_to(c) / r
				var v := bright * exp(-d * d * 1.6)
				var o := im.get_pixel(x, y)
				if v > o.r:
					im.set_pixel(x, y, Color(v, o.g, 0.0))
	for q in 760:
		dot.call(Vector2(rng.randf(), rng.randf()) * float(N), rng.randf_range(0.9, 1.5), rng.randf_range(0.25, 0.8))
	# (the milky way, on the slant)
	for q in 520:
		var u := rng.randf()
		dot.call((Vector2(u, 0.18 + 0.62 * u) + Vector2(-0.53, 0.85) * (rng.randfn(0.0, 0.055))) * float(N), rng.randf_range(0.8, 1.2), rng.randf_range(0.15, 0.55))
	for q in 17:
		var c := Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.08, 0.92)) * float(N)
		var way := rng.randf() * TAU
		var pts: Array[Vector2] = [c]
		for k in rng.randi_range(3, 6):
			way += rng.randf_range(-1.1, 1.1)
			pts.append(pts[-1] + Vector2.from_angle(way) * rng.randf_range(26.0, 62.0))
		for p in pts:
			dot.call(p, rng.randf_range(2.6, 4.6), 1.0)
		for k in pts.size() - 1:
			var a := pts[k]
			var b := pts[k + 1]
			var len := a.distance_to(b)
			var s := 8.0
			while s < len - 8.0:
				var p := a.lerp(b, s / len)
				for y in 2:
					for x in 2:
						var i := Vector2i(int(p.x) + x, int(p.y) + y)
						if i.x >= 0 and i.y >= 0 and i.x < N and i.y < N:
							var w := (1.0 - absf(p.x - float(i.x))) * (1.0 - absf(p.y - float(i.y)))
							var o := im.get_pixel(i.x, i.y)
							im.set_pixel(i.x, i.y, Color(o.r, minf(1.0, maxf(o.g, clampf(w, 0.0, 1.0))), 0.0))
				s += 0.7
	im.generate_mipmaps()
	_stars = ImageTexture.create_from_image(im)
	return _stars

func tell(what: String, v: Variant) -> void:
	for m in lit:
		m.set_shader_parameter(what, v)

# ---- what stops you ----

func solid(size: Vector3, at: Vector3, surface := "stone", yaw := 0.0) -> void:
	fk.collide_box(size, Transform3D(Basis(Vector3.UP, yaw), at), surface)

# A plain block that only throws a shadow (what is drawn of the walls does not).
func shade(size: Vector3, at: Vector3, basis := Basis.IDENTITY) -> void:
	var r := kit.room
	kit.room = OUTSIDE
	kit.box(Kit.SHADE, size, Transform3D(basis, at), 0.0)
	kit.room = r

# ---- the lamps ----

const BOUNCE := 2.1                 # the light round the corners, against what it truly is
const SKY := Vector3(0.30, 0.40, 0.62)      # what comes in off the sky through the glass (pent.gdshaderinc `sky_col`)
const OPEN := 2.1                   # ...and that much more of it where the typhoon has the glass out
const LAMPS := 1.6                  # every one of them, this much stronger than it is asked for...
const REACH := 0.9                  # ...and reaching this share as far (the last tenth of it lit nothing you could see, and cost a quarter of them)

# A light at `at`: `live` it is one the engine draws (its room's, let go of when
# that is out of sight), else it is only in the bake. `way` and `cone` for one
# that points: half its angle in degrees. `waver` how it burns: 0 steady, 1 a
# flame, 2 failing.
func lamp(at: Vector3, col: Color, strength: float, reach: float, live := true, way := Vector3.ZERO, cone := 0.0, shadow := false, waver := 0) -> Light3D:
	strength *= LAMPS
	reach *= REACH
	if gale and waver == 0 and ty_hash(at * 1.7) < 0.2:
		waver = 2                              # (some of those still lit are failing)
	lamps.append([at, col, strength, reach, live, way, cone])
	if not live:
		return null
	var l: Light3D
	if cone > 0.0:
		var s := SpotLight3D.new()
		Build.props(s, {spot_range = reach, spot_angle = cone, spot_attenuation = 1.0, spot_angle_attenuation = 0.8})
		l = s
	else:
		var o := OmniLight3D.new()
		Build.props(o, {omni_range = reach, omni_attenuation = 1.0})
		l = o
	Build.props(l, {light_color = col, light_energy = strength, shadow_enabled = shadow, light_specular = 0.7, light_volumetric_fog_energy = 0.7, light_size = 0.06})
	if shadow:
		Build.props(l, {shadow_bias = 0.04, shadow_normal_bias = 1.2, distance_fade_enabled = true, distance_fade_begin = 34.0, distance_fade_length = 8.0, distance_fade_shadow = 30.0})
	else:
		Build.props(l, {distance_fade_enabled = true, distance_fade_begin = 48.0, distance_fade_length = 10.0})
	l.light_cull_mask = 0xFFFFF & ~(4 | 8 | 16 | 32 | 64) | int(Kit.SIDE[kit.room])
	(over if over != null else homes[kit.room]).add_child(l)
	l.position = at
	if cone > 0.0:
		l.basis = Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.BACK)
	glows.append([l, strength, kit.room, waver, randf() * 9.0])
	return l

# Whether the typhoon has put a lamp here out.
func dark(at: Vector3, share := 0.55) -> bool:
	return gale and ty_hash(at + Vector3(0.7, 0.0, 0.3)) < share

# ---- what is seen, and by what light ----

# Draw what can be seen from here, and put by the rest.
func look_from(p: Vector3) -> void:
	var c := Vector2i(floori((p.x + 52.0) * 0.5), floori((p.z + 37.0) * 0.5))
	var k := c.y * 52 + c.x if c.x >= 0 and c.y >= 0 and c.x < 52 and c.y < 37 else -1
	if k == _cell or _seen.is_empty():
		return
	_cell = k
	var bits := _seen[k] if k >= 0 else 0
	if k >= 0:
		bits |= 1 << room_at(Vector2(p.x, p.z))
	for i in OUTSIDE:
		homes[i].visible = bits == 0 or (bits >> i) & 1 == 1

# What light there is at a place that no lamp throws straight at it.
func light_at(p: Vector3) -> Vector3:
	var l := light_of(gale)
	if l.is_empty():
		return Vector3(0.05, 0.047, 0.046)
	var g := Vector3i(((p - Vector3(-52.0, -1.75, -37.0)) * 2.0).floor())
	if g.x < 0 or g.y < 0 or g.z < 0 or g.x >= 208 or g.y >= 27 or g.z >= 148:
		return Vector3(0.05, 0.047, 0.046)
	var o := ((g.z * 27 + g.y) * 208 + g.x) * 4
	var q: int = (l["lamp_raw"] as PackedByteArray).decode_u32(o)
	var e := pow(2.0, float(q >> 27) - 24.0)
	var v := Vector3(float(q & 511), float((q >> 9) & 511), float((q >> 18) & 511)) * e * BOUNCE
	var pane: PackedByteArray = l["pane_raw"]
	var up := float(pane[o]) / 255.0
	var dn := float(pane[o + 1]) / 255.0
	return v + SKY * (OPEN if gale else 1.0) * up * up + Vector3(0.95, 0.50, 0.20) * dn * dn + Vector3(0.012, 0.011, 0.011)

# What stands in each room, taken once, for its polished things to show. (Their
# edges are kept off the walls and the floor: near its edge a probe says less.)
const PROBE_LAYER := 1 << 16          # render layer 17: nothing else is on it
const CUT := {FOYER: [-49.85, -28.0, -7.5, 7.5, 28.0, 49.85], GALLERY: [-49.85, -25.0, 0.0, 25.0, 49.85], WEST: [-49.85, -29.5, -9.3], EAST: [9.3, 29.5, 49.85]}
var probes := 0

# They hang on a node of their own, never on their rooms': one that is hidden with
# its room is taken all over again as the room comes back into sight, and until it
# has been the room's floor shows the sky.
func _probes() -> void:
	var all := Node3D.new()
	homes[FOYER].get_parent().add_child(all)
	for room: int in OUTSIDE:
		var plan: PackedVector2Array = plan_of(room)[0]
		var lo := plan[0]
		var hi := plan[0]
		for q in plan:
			lo = lo.min(q)
			hi = hi.max(q)
		var top := tall_at((lo + hi) * 0.5 if room != KITCHEN else Vector2(-40.0, -14.0)).y
		var xs: Array = CUT.get(room, [lo.x, hi.x])
		var edge := 0.12 if xs.size() == 2 else 0.5
		for k in xs.size() - 1:
			var r := ReflectionProbe.new()
			Build.props(r, {size = Vector3(float(xs[k + 1]) - float(xs[k]) + edge * 2.0, top + edge * 2.0, hi.y - lo.y + edge * 2.0), box_projection = true, interior = true, update_mode = ReflectionProbe.UPDATE_ONCE,
				ambient_mode = ReflectionProbe.AMBIENT_DISABLED, cull_mask = 2, enable_shadows = false, max_distance = 420.0, intensity = 1.0, blend_distance = 0.0 if xs.size() == 2 else 0.48,
				layers = 1 | PROBE_LAYER})
			all.add_child(r)
			r.position = Vector3((float(xs[k]) + float(xs[k + 1])) * 0.5, top * 0.5, (lo.y + hi.y) * 0.5)
			r.origin_offset = Vector3(0.0, 1.8 - top * 0.5, 0.0)
			probes += 1

# ---- the rooms' plans ----


static func quarter(a0: float, a1: float, half: float, r: float, n := 4) -> Array:
	# the round hall's outside, seen from the room in its corner, a door in its middle
	var mid := (a0 + a1) * 0.5
	var h := asin(half / r) * signf(a1 - a0)
	var pts := PackedVector2Array()
	pts.append_array(Kit.arc(Vector2.ZERO, r, a0, mid - h, n))
	pts.append_array(Kit.arc(Vector2.ZERO, r, mid + h, a1, n))
	return [pts, n]

# A room's corners, going round with it on your right; which of them are on a
# curve; and (for the round hall's own doors) the ways that are not in `ways`.
static func plan_of(room: int) -> Array:
	var none := PackedByteArray()
	match room:
		FOYER: return [Kit.hall(-W, W, 25.1, D), none, []]
		GALLERY: return [Kit.hall(-W, W, -D, -27.1), none, []]
		NORTH: return [Kit.hall(-HALL, HALL, -26.3, -9.3), none, []]
		SOUTH: return [Kit.hall(-HALL, HALL, 9.3, 24.3), none, []]
		WEST: return [Kit.hall(-W, -9.3, -HALL, HALL), none, []]
		EAST: return [Kit.hall(9.3, W, -HALL, HALL), none, []]
		LIBRARY: return [Kit.hall(-W, -26.4, 4.2, 24.3), none, []]
		POOL: return [Kit.hall(26.4, W, -26.3, -4.2), none, []]
		PANTRY: return [Kit.hall(-31.7, -26.4, -10.0, -4.2), none, []]
		DRESSING: return [Kit.hall(4.2, 11.0, -26.3, -20.6), none, []]
		BAR: return [Kit.hall(44.2, W, 15.2, 24.3), none, []]
		COLD: return [Kit.hall(-32.0, -26.4, -26.3, -19.6), none, []]
		KITCHEN:
			return [PackedVector2Array([Vector2(-W, -26.3), Vector2(-32.4, -26.3), Vector2(-32.4, -19.2), Vector2(-26.4, -19.2), Vector2(-26.4, -10.4),
				Vector2(-32.1, -10.4), Vector2(-32.1, -4.2), Vector2(-W, -4.2)]), none, []]
		CLUB:
			return [PackedVector2Array([Vector2(26.4, 4.2), Vector2(W, 4.2), Vector2(W, 14.8), Vector2(43.8, 14.8), Vector2(43.8, 24.3), Vector2(26.4, 24.3)]), none, []]
		ROUND:
			var pts := PackedVector2Array()
			var soft := PackedByteArray()
			var open: Array = []
			var wide := asin(HALL / RING)
			var door := asin(1.3 / RING)
			for q in 4:
				var o := PI * 0.5 * float(q)
				for s: Array in [[o - wide, o + wide, 8, 4.74], [o + wide, o + PI * 0.25 - door, 3, 0.0], [o + PI * 0.25 - door, o + PI * 0.25 + door, 2, DOOR], [o + PI * 0.25 + door, o + PI * 0.5 - wide, 3, 0.0]]:
					var a := Kit.arc(Vector2.ZERO, RING, float(s[0]), float(s[1]), int(s[2]))
					for k in int(s[2]):
						pts.append(a[k])
						soft.append(1)
						if float(s[3]) > 0.0:
							open.append([(a[k] + a[k + 1]) * 0.5, a[k].distance_to(a[k + 1]) * 0.5 - 0.002, 0.0, float(s[3])])
			return [pts, soft, open]
	# the four rooms round the round hall, each with a corner of itself taken by it
	var x0 := 4.2
	var x1 := 25.6
	var z1 := 24.3 if room in [LOUNGE, STUDY] else 26.3
	var a := asin(4.2 / RING_OUT)
	var arc := quarter(PI * 0.5 - a, a, 1.3, RING_OUT)[0] as PackedVector2Array      # (in the quarter to the south-east, from the south round to the east)
	var pts := PackedVector2Array()
	match room:
		STUDY:
			pts = arc.duplicate()
			pts.append_array([Vector2(x1, x0), Vector2(x1, z1), Vector2(x0, z1)])
		LOUNGE:
			pts = PackedVector2Array([Vector2(-x1, x0)])
			for i in range(arc.size() - 1, -1, -1):
				pts.append(Vector2(-arc[i].x, arc[i].y))
			pts.append_array([Vector2(-x0, z1), Vector2(-x1, z1)])
		DINING:
			pts = PackedVector2Array([Vector2(-x1, -z1), Vector2(-x0, -z1)])
			for p in arc:
				pts.append(Vector2(-p.x, -p.y))
			pts.append(Vector2(-x1, -x0))
		BEDROOM:
			pts = PackedVector2Array([Vector2(11.4, -z1), Vector2(x1, -z1), Vector2(x1, -x0)])
			for i in range(arc.size() - 1, -1, -1):
				pts.append(Vector2(arc[i].x, -arc[i].y))
			pts.append_array([Vector2(x0, -20.2), Vector2(11.4, -20.2)])
	var soft := PackedByteArray()
	for p in pts:
		soft.append(1 if absf(p.length() - RING_OUT) < 0.01 and minf(absf(p.x), absf(p.y)) > 4.25 else 0)
	var open: Array = []
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		var mid := (p + q) * 0.5
		if absf(absf(mid.x) - absf(mid.y)) < 0.02 and absf(p.distance_to(q) - 2.6) < 0.1:
			open.append([mid, p.distance_to(q) * 0.5 - 0.002, 0.0, DOOR])
			soft[i] = 0                         # (the door's edges are corners)
			soft[(i + 1) % pts.size()] = 0
	return [pts, soft, open]

# The ways out of a room: those in its walls, and its own.
func ways_of(room: int) -> Array:
	var p := plan_of(room)
	var out: Array = (p[2] as Array).duplicate()
	var plan: PackedVector2Array = p[0]
	for w: Array in ways:
		for i in plan.size():
			var a := plan[i]
			var b := plan[(i + 1) % plan.size()]
			var d := (b - a).normalized()
			var o := (w[0] as Vector2) - a
			if absf(o.dot(Vector2(-d.y, d.x))) < float(w[4]) * 0.5 + 0.05 and o.dot(d) > 0.0 and o.dot(d) < a.distance_to(b):
				out.append([w[0], w[1], w[2], w[3]])
	return out

# Which room a place is in (by its floor).
static func room_at(p: Vector2) -> int:
	if absf(p.x) > 50.2 or absf(p.y) > 35.2:
		return OUTSIDE
	if p.y > 24.7:
		return FOYER
	if p.y < -26.7:
		return GALLERY
	if p.length() < 9.0:
		return ROUND
	if absf(p.x) < 3.8:
		return SOUTH if p.y > 0.0 else NORTH
	if absf(p.y) < 3.8:
		return EAST if p.x > 0.0 else WEST
	if p.y > 0.0:
		if p.x < -26.0:
			return LIBRARY
		if p.x < 0.0:
			return LOUNGE
		if p.x < 26.0:
			return STUDY
		return BAR if p.x > 44.0 and p.y > 15.0 else CLUB
	if p.x < -26.0:
		if p.x > -31.9 and p.y > -10.2:
			return PANTRY
		return COLD if p.x > -32.2 and p.y < -19.4 else KITCHEN
	if p.x < 0.0:
		return DINING
	if p.x < 26.0:
		return DRESSING if p.x < 11.2 and p.y < -20.4 else BEDROOM
	return POOL

# How low and how high the air of a place goes: x its floor, y its ceiling.
static func tall_at(p: Vector2) -> Vector2:
	var room := room_at(p)
	var low := -1.2 if Rect2(32.0, -19.5, 14.0, 8.0).has_point(p) else 0.0
	var high: float = [7.05, 6.95, 12.3, 4.65, 4.65, 4.65, 4.65, 6.95, 7.0, 6.95, 4.9, 6.98, 5.65, 6.95, 6.95, 3.9, 4.4, 4.4, 3.8, 0.0][room]
	if (room == KITCHEN and p.x < -48.2) or (room == CLUB and p.x > 48.4) or (room == BAR and p.x > 48.8):
		high = 7.0
	elif room == CLUB and (HOLES[1] as Rect2).has_point(p):
		high = 6.7
	return Vector2(low, high)

# ---- the light ----

const SUN_TURN := Vector3(-29.0, -37.0, 0.0)
const SUN_TO_SKY := 4.0              # how much the storm's own light is, beside the sky's

static func sun_way() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(SUN_TURN.x), deg_to_rad(SUN_TURN.y), 0.0)).z

# The night, and the light it gives: a low cold one off the storm from the
# south-west, its shadows a little soft, and next to nothing else. (A plain
# blurred shadow in one map: as a light with a size, in two, it cost 0.6 ms a
# frame more at 1080p and looked the same.)
func air() -> Environment:
	var storm := DirectionalLight3D.new()
	Build.props(storm, {
		rotation = Vector3(deg_to_rad(SUN_TURN.x), deg_to_rad(SUN_TURN.y), 0.0), light_color = Color(0.60, 0.71, 1.0), light_energy = 0.62, shadow_enabled = true,
		light_angular_distance = 0.0, shadow_blur = 1.6, directional_shadow_max_distance = 72.0, directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL,
		shadow_bias = 0.05, shadow_normal_bias = 1.4, light_volumetric_fog_energy = 2.2, light_specular = 0.22,      # (there is no moon to see in the floor: only its glare)
	})
	storm.set_meta("dappled", true)
	main.add_child(storm)
	_storm = storm
	main.set("_storm_light", storm)
	var sky := Sky.new()
	var look := shaded("res://scripts/pent_sky.gdshader", {clouds = MarshKit.relief()})
	sky.sky_material = look
	main.set("_pent_sky", look)
	var env := Environment.new()
	Build.props(env, {
		background_mode = Environment.BG_SKY, sky = sky, ambient_light_source = Environment.AMBIENT_SOURCE_COLOR,
		ambient_light_color = Color(0.50, 0.47, 0.46), ambient_light_energy = 0.30, reflected_light_source = Environment.REFLECTION_SOURCE_SKY,
		tonemap_mode = Environment.TONE_MAPPER_ACES, tonemap_exposure = 1.3, ssao_enabled = true, ssao_radius = 0.9, ssao_intensity = 1.7, ssao_power = 1.4,
		glow_enabled = true, glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE, glow_intensity = 0.55, glow_bloom = 0.04, glow_hdr_threshold = 1.05,
		ssr_enabled = true, ssr_max_steps = 128, ssr_fade_in = 0.04, ssr_fade_out = 0.6, ssr_depth_tolerance = 0.30,
		fog_enabled = true, fog_density = 0.0011, fog_light_color = Color(0.05, 0.055, 0.08), fog_sky_affect = 0.0,
		volumetric_fog_enabled = true, volumetric_fog_density = 0.0075, volumetric_fog_albedo = Color(0.86, 0.88, 0.95), volumetric_fog_length = 46.0,
		volumetric_fog_anisotropy = 0.35, volumetric_fog_ambient_inject = 0.0, volumetric_fog_sky_affect = 0.0,
		adjustment_enabled = true, adjustment_saturation = 1.0, adjustment_contrast = 1.04,
	})
	return env

# ---- the making of it ----

func place() -> void:
	shell.all()
	furnish.all()
	rain = Rain.new(self)
	homes[ROUND].add_child(rain)
	_basin()
	city.all()
	if storm != null:
		storm.all()

# A flame `tall` metres high standing on `at`.
func flame(at: Vector3, tall: float) -> void:
	flames.append([at, tall, kit.room])

var _flame: ShaderMaterial

func _burn() -> void:
	var by := {}
	for f: Array in flames:
		if not by.has(f[2]):
			by[f[2]] = []
		(by[f[2]] as Array).append(f)
	var look := shaded("res://scripts/pent_flame.gdshader", {grain = Tex.masonry_grain()})
	_flame = look
	for room: int in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.center_offset = Vector3(0.0, 0.5, 0.0)
		mm.mesh = q
		mm.instance_count = by[room].size()
		for i in mm.instance_count:
			var f: Array = by[room][i]
			var tall := float(f[1])
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(tall * (1.0 if tall > 0.2 else 0.62), tall * (1.5 if tall > 0.2 else 1.0), 1.0)), f[0]))
			mm.set_instance_custom_data(i, Color(ty_hash(f[0]), 1.0 if tall > 0.2 else 0.0, 0.0, 0.0))
		var mi := MultiMeshInstance3D.new()
		Build.props(mi, {multimesh = mm, material_override = look, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, layers = int(Kit.SIDE[room])})
		homes[room].add_child(mi)

# The black basin under the glass.
func _basin() -> void:
	kit.room = ROUND
	kit.heavy = true
	kit.use(Kit.NERO, Shell.BLACK, 0.45)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(2.18, 0.0), Vector2(2.18, 0.10), Vector2(2.06, 0.13), Vector2(2.02, 0.42), Vector2(2.10, 0.47), Vector2(2.14, 0.55), Vector2(2.10, 0.60), Vector2(1.80, 0.60), Vector2(1.77, 0.56), Vector2(1.77, 0.10), Vector2(0.0, 0.08)]), Transform3D(), 64)
	kit.use(Kit.BRASS, Shell.BRASS, 0.4)
	kit.turned(Kit.SOLID, PackedVector2Array([Vector2(2.025, 0.40), Vector2(2.055, 0.415), Vector2(2.055, 0.44), Vector2(2.07, 0.455)]), Transform3D(), 64)
	kit.heavy = false
	kit.use(1, Color.WHITE, 0.0)
	kit.sheet(Kit.WATER, Kit.circle(Vector2.ZERO, 1.775, 48), 0.47)
	# (its rim, all round; and what you stand in, if you get in)
	for i in 20:
		var a := TAU * float(i) / 20.0
		solid(Vector3(0.36, 0.6, 0.70), Vector3(sin(a) * 1.96, 0.3, cos(a) * 1.96), "stone", a + PI * 0.5)
	fk.collide_cyl(1.9, 0.1, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)))
	if not gale:
		lamp(Vector3(0.0, 10.4, 0.0), Color(0.78, 0.88, 1.0), 1.5, 11.5, true, Vector3.DOWN, 30.0)
	kit.room = POOL
	kit.use(0, Color.WHITE, 0.0)
	kit.sheet(Kit.WATER, Kit.hall(32.0, 46.0, -19.5, -11.5), POOL_Y if not gale else -0.02)      # (the gale has it up over its lip)

func done() -> void:
	_burn()
	kit.commit(main)
	_probes()
	life = Life.new(self)
	main.add_child(life)
	for p: Array in plugs:
		(p[0] as Kit).commit(p[1])
	made()

# The storm by its state (main.gd `storm_level`), 0 a dry night: how much rain
# there is, how far over it leans, how fast it falls; drops running down the
# glass, drops standing on it; how thick the air is.
const STORMS := [
	{"rain": 0.0, "slant": 0.0, "fast": 22.0, "run": 0.0, "stand": 0.0, "storm": 0.0},
	{"rain": 0.45, "slant": 0.05, "fast": 18.0, "run": 0.22, "stand": 0.65, "storm": 0.25},
	{"rain": 0.9, "slant": 0.10, "fast": 24.0, "run": 0.65, "stand": 0.9, "storm": 0.5},
	{"rain": 1.5, "slant": 0.16, "fast": 28.0, "run": 1.0, "stand": 1.0, "storm": 0.75},
	{"rain": 2.4, "slant": 0.42, "fast": 34.0, "run": 1.0, "stand": 1.0, "storm": 1.0},
]

# `clear` thins what runs down the glass (the title's, to see in by).
func weather(state: int, clear := 1.0) -> void:
	var w: Dictionary = STORMS[clampi(state, 0, 4)]
	city.weather(w["storm"], w["rain"], w["slant"], w["fast"])
	tell("running", w["run"])
	var g: ShaderMaterial = mats[Kit.PANE]
	g.set_shader_parameter("streaks", float(w["run"]) * clear)
	g.set_shader_parameter("beads", w["stand"])
	g.set_shader_parameter("lean", float(w["slant"]) * 0.5)
	var sky: ShaderMaterial = main.get("_pent_sky")
	if sky != null:
		sky.set_shader_parameter("storm", w["storm"])

# The lightning. It is the storm's own light turned to where the bolt was, and
# back to its place in the dark after it.
const BOLT := 5.2                    # how bright, beside the storm's 0.62
var _bolt := Vector3(0.5, 0.35, -0.7)
var _storm: DirectionalLight3D
var _rest := 0.62
var _struck := false
var _back: Tween

func strike() -> void:
	var a := randf() * TAU
	_bolt = Vector3(cos(a), randf_range(0.30, 0.62), sin(a)).normalized()
	_struck = true
	var sky: ShaderMaterial = main.get("_pent_sky")
	if sky != null:
		sky.set_shader_parameter("bolt", _bolt)
	if _storm != null:
		if _back != null:
			_back.kill()
		_storm.basis = Basis.looking_at(-_bolt)

func flash(v: float) -> void:
	tell("flash", v)
	city.flash(v, _bolt)
	rain.flash(v)
	if _storm == null or not _struck:
		return
	_storm.light_energy = BOLT * v * left
	if v <= 0.0:
		_struck = false
		_storm.rotation = Vector3(deg_to_rad(SUN_TURN.x), deg_to_rad(SUN_TURN.y), 0.0)
		_back = life.create_tween()
		_back.tween_property(_storm, "light_energy", _rest * left, 1.1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

# The Bad Man's dark (main.gd `shroud`): what is left of the light here, 1 all of
# it, and how thick his fog lies. Lamps, what they throw round corners, the light
# at the glass and the storm's own go down together, and the glass, the city, the
# rain and the flames, which take no fog, fade in it as the rooms do.
var left := 1.0

func shroud(much: float, thick: float) -> void:
	left = much
	tell("left", much)
	tell("murk", thick)
	city.shroud(thick)
	rain.shroud(much)
	if _flame != null:
		_flame.set_shader_parameter("murk", thick)
	for g: Array in glows:
		if is_instance_valid(g[0]):
			(g[0] as Light3D).light_energy = float(g[1]) * much
	if _storm != null and not _struck:
		_storm.light_energy = _rest * much

# How high water stands at a place (main.gd `_wet_fn`): -INF where it is dry.
const POOL_AT := Rect2(32.0, -19.5, 14.0, 8.0)
const POOL_Y := -0.14

func wet(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	if p.y < 0.3 and POOL_AT.has_point(q):
		return POOL_Y if not gale else -0.02
	if p.y < 0.75 and q.length() < 1.78:
		return 0.47
	return storm.wet(p) if storm != null else -INF

# Where nobody may be set down: [the middle of it, how far round].
func wells() -> Array:
	return [[Vector3(0.0, 0.0, 0.0), 3.0], [Vector3(35.0, 0.0, -15.5), 4.6], [Vector3(39.0, 0.0, -15.5), 4.6], [Vector3(43.0, 0.0, -15.5), 4.6]]

# It is built: what built it is done with.
func made() -> void:
	shell = null
	furnish = null
	kit = null
	plugs.clear()
	fk = null

# (it and what it made hold one another: main.gd `_exit_tree`)
func let_go() -> void:
	made()
	city = null
	life = null
	rain = null
	storm = null

