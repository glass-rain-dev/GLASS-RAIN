extends Node3D
# The sky over THE RAIN's last stage (2026-12-22, asked for).
#
# The rain is going up, so that is where it freezes. From the rim in, over
# `FREEZE` seconds (sooner, the more he has been hurt), it closes over the whole
# place: a dome of ice cracked like struck glass, the cracks of it running
# ahead. Shut, it is his to drop, and he drops it a part at a time (`fall`), four
# of them, as it broke: jagged, and no two alike (`_break_up`). One hard after
# another. Nothing on the ground says which. The part he has hold of goes red
# along its cracks, sags, and comes; you look up. What has fallen has fallen:
# under the hole it left there is nothing more to come.
#
# It was the air, frozen. As the first of it goes the air goes out through the
# hole, and every sound with it (`_ears`). With all of it gone there is none: the
# sun is hard and small, and over you is what is always over you. It comes back
# from the horizon in (`CLOSE`), and then the frost begins again.
#
# rain.gd says when (`least`, `fall`, `let_go`); hospital.gd is the ground under it.

const Main = preload("res://scripts/main.gd")
const Hos = preload("res://scripts/hospital.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Strike = preload("res://scripts/boss_fx.gd")

const TOP := 79.0              # how high it is overhead; RIM out, it is down behind the roofs
const ELL := 111.0
const RIM := 107.0
const THICK := 1.6
const QUARTERS := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]     # (x, z), as plaza.gdshader's `frost`
# Which of the four a shard of it goes with is which side of two lines its middle
# is, north to south [z, x] and west to east [x, z], crossing over the statue: so
# where they part from each other is along the shards' own edges.
const DOWN_IT := [[-107, 15], [-70, 4], [-44, 11], [-24, 3], [-9, 3.5], [0, 0], [14, -1.5], [29, -5], [52, -2], [76, -16], [107, -9]]
const ACROSS_IT := [[-107, -14], [-78, -3], [-50, -8], [-30, 2], [-13, 3], [0, 0], [16, -2], [33, -5], [58, 3], [82, -9], [107, -2]]
# ...and where it was struck, that the rest of its cracks run out from: [x, z, how many]
const STRUCK := [[4, -3, 11], [-46, 21, 9], [38, 40, 8], [29, -47, 9], [-31, -52, 7], [71, -6, 7], [-12, 71, 7], [-80, -22, 6]]
const FREEZE := 38.0
const EVERY := 1.18            # from one fourth to the next
const LURCH := 0.95            # red, and sagging, before it goes
const FALL := 1.0              # and down (rain_ice.gdshader G)
const INDOORS := 0.38          # (hospital_risen.gd's own tell and fall, 0.95 and 0.62 of 1.0, end when this lands)
const MARGIN := 0.8            # (the line between two of them is no way out: it is under whichever comes first, and only that one)
const HURT := 90.0
const HURT_MEN := 400.0
const QUIET := 4.0             # nothing to be heard, still, for this long after the last of it (from the first of it on: _breach)
const CLOSE := 15.0            # until there is a sky again
const LUMPS := 64

var st := "freeze"             # freeze | shut | falling | bare | gone
var hos: Node3D
var rain: Node3D               # downpour.gd's: the light is in its hands
var f := 0.0                   # how much of it has frozen
var _least := 0.0
var _t := 0.0
var _mat: ShaderMaterial
var _ice: Array[MeshInstance3D] = []
var _q := [-1.0, -1.0, -1.0, -1.0]     # the time since he took hold of each
var _down := [false, false, false, false]
var _struck := false           # one of this fall has had you: on a line, the next to it does not have you as well
var _indoors := -1             # the one coming down on a doorway with you in it: what is over the doorway comes with it
var _fell := 0
var _lumps: Array[MultiMeshInstance3D] = []
var _since := [-1.0, -1.0, -1.0, -1.0]
var _frost := Vector4.ZERO
var _rise: ShaderMaterial
var _dust: ShaderMaterial        # what is left of it, hanging, with nothing to fall through (rain_glint.gdshader)
var _hang: MultiMeshInstance3D
var _drift := 0.0                 # how far the stars have gone round
var _run := 0.0
var _amount := 0.0
var _creak_t := 3.0
var _env: Environment
var _sun: DirectionalLight3D
var _was := {}
var _open := 0.0               # how much of the light of space is in the place
var _low: AudioEffectLowPassFilter
var _amp: AudioEffectAmplify
var _p: CharacterBody3D
var _look := 0                 # (the water's picture of it, to be taken again)
var _breach := -1.0            # since the first of it dropped, and the air went

func _you() -> CharacterBody3D:
	if _p == null or not is_instance_valid(_p):
		_p = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _p

# ==== the ice ====

class Lay:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var mid: Vector3
	var num: float
	var land: Vector2
	var inward := Vector2.ZERO
	var split := 0.0             # (this side of it is where the four of them part)

	# (a, b, c each [where, in from the edge, corner]; wound to be seen from the side `out` points to)
	func tri(a: Array, b: Array, c: Array, out: Vector3, face: float, to_edge: float, facet: float) -> void:
		var pts := [a, b, c]
		if ((b[0] as Vector3) - a[0]).cross((c[0] as Vector3) - a[0]).dot(out) > 0.0:
			pts = [a, c, b]
		for q: Array in pts:
			v.append(q[0])
			n.append(out)
			uv.append(Vector2(q[1], face))
			uv2.append(Vector2(to_edge, facet))
			col.append(Color(q[2], split))
			c0.append_array([mid.x, mid.y, mid.z, num])
			c1.append_array([land.x, land.y, inward.x, inward.y])

static var _quarter: Array = []        # the four meshes, made once
static var _lump: ArrayMesh

static func _high(p: Vector2) -> float:
	return TOP * sqrt(maxf(1.0 - p.length_squared() / (ELL * ELL), 0.0))

# What is under a pane where it comes down.
static func _roof(p: Vector2) -> float:
	if absf(p.x) < 21.0 and p.y < -27.0 and p.y > -44.0:
		return 38.0
	if absf(p.x) > 31.0 and absf(p.x) < 46.0 and absf(p.y) < 17.0:
		return 24.0
	if absf(p.x) > 17.0 and absf(p.x) < 36.0 and p.y < -20.0 and p.y > -34.0:
		return 17.0
	return 0.0

# (about 40 ms: hospital.gd does it as the map is built)
static func warm() -> void:
	if not _quarter.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var lay: Array[Lay] = [Lay.new(), Lay.new(), Lay.new(), Lay.new()]
	var shards := _break_up(rng)
	_whose(shards)
	for p: PackedVector2Array in shards:
		var m := _middle(p)
		var q := _side(m.x, m.y)
		_pane(lay[q], p, q, rng)
	for l in lay:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = l.v
		a[Mesh.ARRAY_NORMAL] = l.n
		a[Mesh.ARRAY_TEX_UV] = l.uv
		a[Mesh.ARRAY_TEX_UV2] = l.uv2
		a[Mesh.ARRAY_COLOR] = l.col
		a[Mesh.ARRAY_CUSTOM0] = l.c0
		a[Mesh.ARRAY_CUSTOM1] = l.c1
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		m.custom_aabb = AABB(Vector3(-118.0, -6.0, -118.0), Vector3(236.0, 96.0, 236.0))
		_quarter.append(m)
	# a lump of it, for the tiles: a box knocked out of true
	var sl := Lay.new()
	var c := []
	for i in 8:
		c.append(Vector3(0.5 if i & 1 else -0.5, 0.42 if i & 2 else -0.42, 0.5 if i & 4 else -0.5) + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.18, 0.18), rng.randf_range(-0.2, 0.2)))
	for s: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var out := Vector3.ZERO
		for i: int in s:
			out += c[i]
		out = out.normalized()
		for q: Array in [[s[0], s[1], s[2]], [s[0], s[2], s[3]]]:
			var flat: Vector3 = ((c[q[1]] as Vector3) - c[q[0]]).cross((c[q[2]] as Vector3) - c[q[0]]).normalized()
			sl.tri([c[q[0]], 0.0, Color.BLACK], [c[q[1]], 0.0, Color.BLACK], [c[q[2]], 0.0, Color.BLACK], flat if flat.dot(out) > 0.0 else -flat, 0.0, 0.0, 0.0)
	var la := []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = sl.v
	la[Mesh.ARRAY_NORMAL] = sl.n
	_lump = ArrayMesh.new()
	_lump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, la)

static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5

# How far off the middle one of the two great cracks is, `t` along it.
static func _off(crack: Array, t: float) -> float:
	for i in range(1, crack.size()):
		if t <= float(crack[i][0]) or i == crack.size() - 1:
			return lerpf(crack[i - 1][1], crack[i][1], clampf((t - float(crack[i - 1][0])) / (float(crack[i][0]) - float(crack[i - 1][0])), 0.0, 1.0))
	return 0.0

static func _middle(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for v in p:
		c += v / p.size()
	return c

static func _side(x: float, z: float) -> int:
	var south := z >= _off(ACROSS_IT, x)
	return (0 if south else 3) if x >= _off(DOWN_IT, z) else (1 if south else 2)

# Which of the four each half metre of it is in, to be asked of quickly.
const CELLS := 432
static var _map := PackedByteArray()
static func _whose(shards: Array) -> void:
	_map.resize(CELLS * CELLS)
	_map.fill(9)
	for p: PackedVector2Array in shards:
		var m := _middle(p)
		var q := _side(m.x, m.y)
		var lo := INF
		var hi := -INF
		for v in p:
			lo = minf(lo, v.y)
			hi = maxf(hi, v.y)
		for r in range(maxi(ceili(lo * 2.0 + CELLS * 0.5 - 0.5), 0), mini(floori(hi * 2.0 + CELLS * 0.5 - 0.5), CELLS - 1) + 1):
			# (they bulge everywhere: one run of each row)
			var z := (r + 0.5 - CELLS * 0.5) * 0.5
			var a := INF
			var b := -INF
			for i in p.size():
				var u := p[i]
				var w := p[(i + 1) % p.size()]
				if (u.y <= z) != (w.y <= z):
					var x := lerpf(u.x, w.x, (z - u.y) / (w.y - u.y))
					a = minf(a, x)
					b = maxf(b, x)
			for c in range(maxi(ceili(a * 2.0 + CELLS * 0.5 - 0.5), 0), mini(floori(b * 2.0 + CELLS * 0.5 - 0.5), CELLS - 1) + 1):
				_map[r * CELLS + c] = q

static func _at(x: float, z: float) -> int:
	var c := floori(x * 2.0 + CELLS * 0.5)
	var r := floori(z * 2.0 + CELLS * 0.5)
	if c < 0 or r < 0 or c >= CELLS or r >= CELLS or _map.is_empty() or _map[r * CELLS + c] > 3:
		return _side(x, z)
	return _map[r * CELLS + c]

# All of it, broken as glass breaks: right through from each place it was struck,
# and every piece of that across from one of its corners, until it is as small as
# it comes, there where it is over you, and three times that at the rim.
static func _break_up(rng: RandomNumberGenerator) -> Array:
	var disc := PackedVector2Array()
	for i in 40:
		disc.append(Vector2.from_angle(TAU * i / 40.0) * RIM)
	var parts := [disc]
	for k: Array in STRUCK:
		var at := Vector2(k[0], k[1])
		for i in parts.size():
			if Geometry2D.is_point_in_polygon(at, parts[i]):
				var whole: PackedVector2Array = parts[i]
				parts.remove_at(i)
				var from := rng.randf() * TAU
				var to: Array[float] = []
				for j in int(k[2]):
					to.append(from + TAU * (j + rng.randf_range(-0.34, 0.34)) / float(k[2]))
				for j in to.size():
					var a := Vector2.from_angle(to[j])
					var b := Vector2.from_angle(to[(j + 1) % to.size()])
					parts.append_array(Geometry2D.intersect_polygons(whole, PackedVector2Array([at, at + a * 400.0, at + (a + b).normalized() * 400.0, at + b * 400.0])))
				break
	var done := []
	while not parts.is_empty():
		var p: PackedVector2Array = parts.pop_back()
		var c := _middle(p)
		if _area(p) < lerpf(26.0, 150.0, smoothstep(8.0, RIM * 0.9, c.length())) * rng.randf_range(0.45, 1.5):
			done.append(p)
			continue
		# (across it from the corner that faces its longest side, not quite to the middle of that)
		var long := 0
		for i in p.size():
			if p[i].distance_squared_to(p[(i + 1) % p.size()]) > p[long].distance_squared_to(p[(long + 1) % p.size()]):
				long = i
		var on := p[long].lerp(p[(long + 1) % p.size()], rng.randf_range(0.3, 0.7))
		var corner := (long + 2) % p.size()
		for i in p.size():
			if absf((p[i] - on).normalized().dot((p[(long + 1) % p.size()] - p[long]).normalized())) < absf((p[corner] - on).normalized().dot((p[(long + 1) % p.size()] - p[long]).normalized())):
				corner = i
		var way := (p[corner] - on).normalized().rotated(rng.randf_range(-0.22, 0.22))
		var wide := way.orthogonal() * 400.0
		for s: float in [-1.0, 1.0]:
			for r: PackedVector2Array in Geometry2D.intersect_polygons(p, PackedVector2Array([on - way * 400.0, on + way * 400.0, on + way * 400.0 + wide * s, on - way * 400.0 + wide * s])):
				if _area(r) > 0.1:
					parts.append(r)
	return done

static func _pane(l: Lay, poly: PackedVector2Array, q: int, rng: RandomNumberGenerator) -> void:
	var m := _middle(poly)
	m += Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * minf((poly[0] as Vector2).distance_to(m) * 0.16, 1.6)
	l.mid = Vector3(m.x, _high(m), m.y)
	l.num = rng.randf()
	l.land = Vector2(_roof(m), rng.randf_range(0.0, 0.11) + 0.05 * m.length() / RIM)
	var up := Vector3(m.x / (ELL * ELL), l.mid.y / (TOP * TOP), m.y / (ELL * ELL)).normalized()
	var rim: Array[Vector3] = []
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		rim.append(Vector3(a.x, _high(a), a.y))
		if a.distance_to(b) > 6.0:
			var h := (a + b) * 0.5
			rim.append(Vector3(h.x, _high(h), h.y))
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var to := Geometry3D.get_closest_point_to_segment_uncapped(l.mid, a, b).distance_to(l.mid)
		var facet := rng.randf()
		var half := (a + b) * 0.5
		var across := Vector2(b.z - a.z, a.x - b.x).normalized()
		l.inward = across if across.dot(Vector2(l.mid.x - a.x, l.mid.z - a.z)) > 0.0 else -across
		l.split = 1.0 if _at(half.x - l.inward.x * 0.6, half.z - l.inward.y * 0.6) != q else 0.0
		l.tri([l.mid, 1.0, Color(0, 0, 1)], [a, 0.0, Color(1, 0, 0)], [b, 0.0, Color(0, 1, 0)], -up, 0.0, to, facet)
		l.tri([l.mid + up * THICK, 1.0, Color(0, 0, 1)], [a + up * THICK, 0.0, Color(1, 0, 0)], [b + up * THICK, 0.0, Color(0, 1, 0)], up, 2.0, to, facet)
		var off := (a + b) * 0.5 - l.mid
		off = (off - up * off.dot(up)).normalized()
		l.tri([a, 0.5, Color.BLACK], [b, 0.5, Color.BLACK], [b + up * THICK, 0.5, Color.BLACK], off, 1.0, 4.0, facet)
		l.tri([a, 0.5, Color.BLACK], [b + up * THICK, 0.5, Color.BLACK], [a + up * THICK, 0.5, Color.BLACK], off, 1.0, 4.0, facet)

func set_up(of: Node3D, downpour: Node3D) -> void:
	hos = of
	rain = downpour
	warm()
	var noise: Texture2D = hos._sky.get_shader_parameter("cloud_noise")
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/rain_ice.gdshader")
	_mat.set_shader_parameter("noise", noise)
	hos._tiles.set_shader_parameter("four", four())
	var lm := ShaderMaterial.new()
	lm.shader = load("res://scripts/rain_shard.gdshader")
	lm.set_shader_parameter("noise", noise)
	_sun = hos.main.get_node_or_null("HosSun") as DirectionalLight3D
	if _sun != null:
		_mat.set_shader_parameter("sun_dir", _sun.global_basis.z.normalized())
	_env = get_world_3d().environment
	for i in 4:
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = _quarter[i], material_override = _mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(mi)
		_ice.append(mi)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _lump
		mm.instance_count = LUMPS
		for k in LUMPS:
			var at := Vector3(12.0, 0.0, 12.0)
			for tries in 12:
				at = Vector3(randf_range(0.8, Hos.HX - 1.0) * QUARTERS[i].x, 0.0, randf_range(0.8, Hos.HZ - 1.0) * QUARTERS[i].y)
				if Hos.on_tiles(at, 0.8) and Hos.clear_of_stone(at, 0.7) and under(i, at, -0.5):
					break
			var s := lerpf(0.16, 0.85, pow(randf(), 2.2))
			mm.set_instance_transform(k, Transform3D(Basis.from_euler(Vector3(randf_range(-0.4, 0.4), randf() * TAU, randf_range(-0.4, 0.4))) * Basis.from_scale(Vector3(s * randf_range(0.7, 1.5), s, s * randf_range(0.7, 1.4))), at + Vector3(0.0, s * 0.22, 0.0)))
			mm.set_instance_custom_data(k, Color(randf_range(1.5, 7.0) / sqrt(s + 0.4), randf_range(0.0, 0.12), randf(), randf()))
		var li := MultiMeshInstance3D.new()
		Build.props(li, {multimesh = mm, material_override = lm, visible = false, custom_aabb = AABB(Vector3(-36.0, -1.0, -32.0), Vector3(72.0, 8.0, 64.0))})
		add_child(li)
		_lumps.append(li)
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	_rise = ShaderMaterial.new()
	_rise.shader = load("res://scripts/rain_rise.gdshader")
	qm.material = _rise
	var rm := MultiMesh.new()
	rm.transform_format = MultiMesh.TRANSFORM_3D
	rm.mesh = qm
	rm.instance_count = 1700
	for i in rm.instance_count:
		rm.set_instance_transform(i, Transform3D.IDENTITY)
	var ri := MultiMeshInstance3D.new()
	Build.props(ri, {multimesh = rm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, custom_aabb = AABB(Vector3(-50.0, 0.0, -46.0), Vector3(100.0, 80.0, 92.0))})
	add_child(ri)
	var gq := QuadMesh.new()
	gq.size = Vector2.ONE
	_dust = ShaderMaterial.new()
	_dust.shader = load("res://scripts/rain_glint.gdshader")
	gq.material = _dust
	var gm := MultiMesh.new()
	gm.transform_format = MultiMesh.TRANSFORM_3D
	gm.mesh = gq
	gm.instance_count = 1100
	for i in gm.instance_count:
		gm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(randf_range(-36.0, 36.0), 0.3 + 26.0 * pow(randf(), 1.5), randf_range(-32.0, 32.0))))
	_hang = MultiMeshInstance3D.new()
	Build.props(_hang, {multimesh = gm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visible = false, custom_aabb = AABB(Vector3(-40.0, 0.0, -36.0), Vector3(80.0, 30.0, 72.0))})
	add_child(_hang)
	_again()

# All of it at once, for the map's rehearsal (main.gd _rehearse_fx).
func pose(root: Node3D, of: Node3D, at: Vector3) -> void:
	root.add_child(self)
	global_position = at - Vector3(0.0, 1.0, 0.0)
	set_process(false)
	set_up(of, null)
	f = 1.0
	_show()
	_mat.set_shader_parameter("solid", 1.0)
	_ice[0].set_instance_shader_parameter("wrath", 1.0)
	for l in _lumps:
		l.visible = true
		l.set_instance_shader_parameter("since", 3.0)
	_rise.set_shader_parameter("amount", 1.0)
	_snow()

# From nothing: a clear sky, and the first of the frost at its rim.
func _again() -> void:
	st = "freeze"
	f = 0.0
	_least = 0.0
	_t = 0.0
	_fell = 0
	_struck = false
	_indoors = -1
	_open = 0.0
	_breach = -1.0
	for i in 4:
		_q[i] = -1.0
		_down[i] = false
		_ice[i].visible = true
		_ice[i].set_instance_shader_parameter("drop", -1.0)
		_ice[i].set_instance_shader_parameter("lurch", 0.0)
		_ice[i].set_instance_shader_parameter("wrath", 0.0)
	_mat.set_shader_parameter("solid", 0.0)
	_mat.set_shader_parameter("melt", 0.0)
	_mat.set_shader_parameter("pulse", -1.0)
	_show()

func _show() -> void:
	_mat.set_shader_parameter("front", 1.32 - 1.86 * f)

# ==== what rain.gd says ====

# It is to be at least this far on (he is hurt, and hurries it).
func least(k: float) -> void:
	_least = maxf(_least, k)

func is_shut() -> bool:
	return st == "shut"

# He drops it. Gives the seconds until the last of it is down.
func fall() -> float:
	st = "falling"
	_t = 0.0
	_was = {"fog": _env.fog_density, "vol": _env.volumetric_fog_density}
	if _sun != null:
		_was["blur"] = _sun.shadow_blur
		_was["dark"] = _sun.shadow_opacity
	if rain != null and is_instance_valid(rain):
		rain.set("calm", true)
	return EVERY * 3.0 + LURCH + FALL

# The same for the tiles (plaza.gdshader `four`): how much of each metre from 40 back to 40 on is under each of the four.
static func four() -> ImageTexture:
	var im := Image.create(80, 80, false, Image.FORMAT_RGBA8)
	for y in 80:
		for x in 80:
			var c := Color(0, 0, 0, 0)
			for i in 4:
				c[_at(x - 40.0 + (0.25 if i & 1 else 0.75), y - 40.0 + (0.25 if i & 2 else 0.75))] += 0.25
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)

# Which of the four is over this.
static func quarter(p: Vector3) -> int:
	return _at(p.x, p.z)

# ...and whether one of them is, `m` metres about it: near enough to it, or, less than none, well in under it.
static func under(q: int, p: Vector3, m := MARGIN) -> bool:
	var n := 1 if _at(p.x, p.z) == q else 0
	for i in 8:
		var a := Vector2.from_angle(TAU * i / 8.0) * absf(m)
		n += 1 if _at(p.x + a.x, p.z + a.y) == q else 0
	return n > 0 if m >= 0.0 else n == 9

# The one you are under, or are about to be; if that has fallen, one beside it.
func _choose() -> int:
	var left: Array = range(4).filter(func(i: int) -> bool: return _q[i] < 0.0)
	var p := _you()
	if p != null:
		for ahead: float in [0.55, 0.0]:
			var q := quarter(p.global_position + p.velocity * ahead)
			if q in left:
				return q
	return left.pick_random()

func _process(delta: float) -> void:
	_t += delta
	_run += delta * (0.34 if st != "freeze" else 0.24)
	# (nothing goes up, or down, where there is no air: it stops as the last of it lands, and thickens again as the sky shuts)
	var wet := smoothstep(QUIET, CLOSE - 2.0, _t) if st == "bare" else 1.0 if st != "gone" else 0.0
	_amount = move_toward(_amount, wet, delta * (3.0 if st == "bare" and _t < QUIET else 0.4))
	if st == "bare":
		hos._tiles.set_shader_parameter("rise", _amount)
	_rise.set_shader_parameter("run", _run)
	_rise.set_shader_parameter("amount", _amount)
	match st:
		"freeze":
			_freeze(delta)
		"falling":
			_falling(delta)
		"bare":
			_bare()
	for i in 4:
		if _since[i] >= 0.0:
			_since[i] += delta
			_lumps[i].set_instance_shader_parameter("since", _since[i])
			_frost[i] = maxf(0.0, 1.12 - _since[i] / 13.0) * smoothstep(0.0, 0.12, _since[i])
			if _since[i] > 14.0:
				_since[i] = -1.0
				_frost[i] = 0.0
				_lumps[i].visible = false
			hos._tiles.set_shader_parameter("frost", _frost)
	if _look > 0:
		_look -= 1
		if _look == 0:
			hos._reflect()

func _freeze(delta: float) -> void:
	f = minf(f + delta / FREEZE, 1.0)
	if f < _least:
		f = minf(f + delta * 0.30, _least)
	_show()
	var k := smoothstep(0.1, 0.95, f)
	_light(lerpf(1.0, 0.40, k), lerpf(1.0, 0.78, k))
	_creak_t -= delta
	if _creak_t <= 0.0:
		_creak_t = randf_range(2.6, 5.2) * lerpf(1.0, 0.55, f)
		var a := randf() * TAU
		var r := clampf(1.1 - 1.4 * f, 0.1, 0.9) * RIM
		Sfx.play_3d(self, Vector3(cos(a) * r, _high(Vector2(r, 0.0)), sin(a) * r), "sky_creak", 1.0 + 5.0 * f, randf_range(0.7, 1.25), 90.0)
	if f >= 1.0:
		st = "shut"
		_t = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_method(func(x: float) -> void: _mat.set_shader_parameter("pulse", x), 1.1, -0.35, 1.0)
		tw.tween_method(func(x: float) -> void: _mat.set_shader_parameter("solid", x), 0.0, 1.0, 0.5)
		Sfx.play_2d(self, "sky_shut", 4.0, 1.0)
		hos._shake(0.12)
		_look = 40

func _light(sun: float, amb: float) -> void:
	if rain != null and is_instance_valid(rain):
		rain.call("light_by", sun, amb)

func _falling(delta: float) -> void:
	if _fell < 4 and _t >= EVERY * _fell:
		var q := _choose()
		_q[q] = 0.0
		if _fell == 0:
			hos._sky.set_shader_parameter("air", 0.0)      # (behind the ice there is nothing now)
		_fell += 1
		Sfx.play_3d(self, Vector3(QUARTERS[q].x * 26.0, 44.0, QUARTERS[q].y * 24.0), "sky_crack", 9.0, randf_range(0.92, 1.06), 80.0)
		hos._shake(0.10)
	var gone := 0
	for q in 4:
		if _q[q] < 0.0:
			continue
		var was: float = _q[q]
		_q[q] += delta
		var t: float = _q[q]
		var u := clampf(t / LURCH, 0.0, 1.0)
		_ice[q].set_instance_shader_parameter("wrath", smoothstep(0.0, 0.14, t))
		_ice[q].set_instance_shader_parameter("lurch", 0.5 * smoothstep(0.0, 0.08, u) + 0.5 * smoothstep(0.42, 0.5, u) + 0.8 * smoothstep(0.82, 0.9, u))
		_ice[q].set_instance_shader_parameter("drop", t - LURCH)
		if _indoors < 0 and not _down[q] and t >= INDOORS and t < LURCH and hos.risen != null:
			# (a doorway is no shelter from it: the building comes down on that, the two of them landing together)
			var p := _you()
			var near: Array = hos.risen.too_close(p.global_position) if p != null and under(q, p.global_position) else []
			if not near.is_empty() and near[2]:
				_indoors = q
				hos.risen.topple(near[0], near[1], true)
		if was < LURCH and t >= LURCH:
			Sfx.play_3d(self, Vector3(QUARTERS[q].x * 16.0, 30.0, QUARTERS[q].y * 14.0), "sky_fall", 8.0, randf_range(0.94, 1.06), 80.0)
			if _breach < 0.0:
				# (there is a hole in it, and out goes the air: half a breath, and nothing from here on)
				_breach = 0.0
				Sfx.play_2d(self, "air_out", 5.0, 1.0)
		if not _down[q] and t >= LURCH + FALL:
			_down[q] = true
			_land(q)
		if t >= LURCH + FALL + 0.24:
			_ice[q].visible = false
		gone += 1 if _down[q] else 0
	if _breach >= 0.0:
		_breach += delta
		_ears(1.0 - smoothstep(0.05, 0.42, _breach))
	_open = move_toward(_open, gone / 4.0, delta * 1.6)
	_bareness(_open)
	if gone == 4:
		st = "bare"
		_t = 0.0
		if rain != null and is_instance_valid(rain):
			_poured = rain.get("_ratio_to")
			rain.call("set_strength", 0.0, 0.25)
		_look = 14

# How much of space's own light there is: a hard sun, and nothing to fill the shade.
var _bared := 0.0
var _poured := 1.0             # how hard it was raining before there was nothing for it to rain through
func _bareness(k: float) -> void:
	_bared = k
	_hang.visible = k > 0.01
	_dust.set_shader_parameter("amount", k)
	_drift += get_process_delta_time() * 0.006
	hos._sky.set_shader_parameter("drift", _drift)
	_light(lerpf(0.40, 2.5, k), lerpf(0.78, 0.34, k))
	_env.fog_density = float(_was["fog"]) * (1.0 - k)
	_env.volumetric_fog_density = float(_was["vol"]) * (1.0 - k)
	if _sun != null:
		_sun.shadow_blur = lerpf(float(_was["blur"]), 0.5, k)
		_sun.shadow_opacity = lerpf(float(_was["dark"]), 1.0, k)

func _bare() -> void:
	if _t > 0.24:
		for m in _ice:
			m.visible = false
	_open = maxf(_open, minf(_t * 1.5 + 0.75, 1.0))
	var back := smoothstep(2.4, CLOSE, _t)
	hos._sky.set_shader_parameter("air", back)
	if back <= 0.0:
		_bareness(_open)
	else:
		_open = 1.0
		_bareness(1.0 - back)
		_light(lerpf(2.5, 1.0, back), lerpf(0.34, 1.0, back))
	# nothing yet; and then a long way off, and nearer
	_ears(0.0 if _t < QUIET else pow(clampf((_t - QUIET) / 6.0, 0.0, 1.0), 1.6))
	var was := _t - get_process_delta_time()
	if was < QUIET and _t >= QUIET:
		Sfx.play_2d(self, "air_in", 6.0, 1.0)
		if rain != null and is_instance_valid(rain):
			rain.call("set_strength", _poured, CLOSE - QUIET - 2.0)
	for at: float in [CLOSE * 0.45, CLOSE * 0.7, CLOSE - 0.1]:
		if was < at and _t >= at:
			_look = 1
	if _t >= CLOSE:
		hos._sky.set_shader_parameter("air", 1.0)
		_ears(1.0)
		_put_back()
		_again()

func _put_back() -> void:
	if _hang != null:
		_hang.visible = false
	if _was.is_empty():
		return
	_env.fog_density = _was["fog"]
	_env.volumetric_fog_density = _was["vol"]
	if _sun != null:
		_sun.shadow_blur = _was["blur"]
		_sun.shadow_opacity = _was["dark"]
	_was = {}
	if rain != null and is_instance_valid(rain):
		rain.set("calm", false)

# ---- one of them down ----

func _land(q: int) -> void:
	var s: Vector2 = QUARTERS[q]
	var mid := Vector3(s.x * 15.0, 0.0, s.y * 13.0)
	var p := _you()
	var near := 1.0 if p == null else clampf(1.35 - Vector2(p.global_position.x - mid.x, p.global_position.z - mid.z).length() / 60.0, 0.45, 1.2)
	Sfx.play_3d(self, mid + Vector3(0.0, 3.0, 0.0), "sky_land", 11.0, randf_range(0.93, 1.05), 70.0)
	hos._shake(0.6 * near)
	_since[q] = 0.0
	_lumps[q].visible = true
	for i in 5:
		var at := mid + Vector3(randf_range(-11.0, 11.0), 0.8, randf_range(-9.0, 9.0))
		_powder(at, 7.0, 8, Vector3(s.x * randf_range(-3.0, 5.0), 3.0, s.y * randf_range(-3.0, 5.0)), 2.6, 6.0)
	for i in 4:
		var at := mid + Vector3(randf_range(-12.0, 12.0), 0.3, randf_range(-10.0, 10.0))
		Strike.spray(get_tree().current_scene, at, Vector3.UP, Color(0.80, 0.92, 1.0, 0.95), 0.34, 17.0, 16)
		hos.ripple(at, 3.4)
	# (the walls of it are shaken where they hang)
	if hos.risen != null and is_instance_valid(hos.risen):
		for b in Hos.BUILDINGS.size():
			var at: Vector3 = Hos.BUILDINGS[b]["at"]
			if at.x * s.x >= 0.0 and at.z * s.y >= 0.0:
				hos.risen.jolt(b, 1.5)
		hos.risen._strike_men(func(at: Vector3) -> bool: return under(q, at), HURT_MEN)
	if p != null and under(q, p.global_position, -MARGIN if _struck else MARGIN) and _indoors != q:
		_struck = true
		hos._strike_you(HURT, p.global_position + Vector3(0.0, 2.6, 0.0))
		hos._dust_over(p, 0.75, Color(0.62, 0.72, 0.80))
		# (away from the lines, further into what has fallen: thrown the other way, you came down under the next)
		p.call("launch", Vector3(s.x, 0.0, s.y).normalized() * 7.0 + Vector3.UP * 8.0)

# Snow, thrown up.
func _powder(at: Vector3, size: float, n: int, push: Vector3, life: float, wide: float) -> void:
	var p := Fx._emitter(get_tree().current_scene, at, Hos._dust(), maxi(3, int(n * Fx._smoke_share(at, n))), life)
	Build.props(p, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(wide, 0.6, wide), explosiveness = 0.95, lifetime_randomness = 0.4,
		direction = push.normalized(), spread = 70.0, initial_velocity_min = 1.5, initial_velocity_max = 5.0 + push.length(), damping_min = 2.5, damping_max = 5.0,
		gravity = Vector3(0.0, 0.5, 0.0), scale_amount_min = size * 0.35, scale_amount_max = size, angle_max = 360.0, angular_velocity_min = -20.0, angular_velocity_max = 20.0,
	})
	p.scale_amount_curve = Fx._curve([Vector2(0.0, 0.35), Vector2(0.16, 0.85), Vector2(1.0, 1.7)])
	p.color_ramp = Fx._ramp([[0.0, Color(0.86, 0.94, 1.0, 0.0)], [0.07, Color(0.86, 0.94, 1.0, 0.72)], [0.45, Color(0.76, 0.85, 0.93, 0.34)], [1.0, Color(0.7, 0.8, 0.9, 0.0)]])

# ==== what you can hear ====

# 1 everything; 0 nothing at all. It is laid over the
# whole of the sound, beside the volume (which is the settings' and the ending's).
func _ears(k: float) -> void:
	if k >= 0.999:
		_unmuffle()
		return
	if _low == null:
		_low = AudioEffectLowPassFilter.new()
		_amp = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(0, _low)
		AudioServer.add_bus_effect(0, _amp)
	_low.cutoff_hz = 210.0 * pow(20000.0 / 210.0, k)
	_amp.volume_db = lerpf(-70.0, 0.0, pow(k, 0.32))

func _unmuffle() -> void:
	if _low == null:
		return
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) in [_low, _amp]:
			AudioServer.remove_bus_effect(0, i)
	_low = null
	_amp = null

func _exit_tree() -> void:
	_unmuffle()          # (never the next map's)

# ==== the end of it ====

# He has no hold on it. What is up there comes down as snow, and there is air.
func let_go() -> void:
	if st == "gone":
		return
	var air := 1.0 if st == "freeze" or st == "shut" else smoothstep(2.4, CLOSE, _t) if st == "bare" else 0.0
	var ears := 1.0 if _low == null else 0.0
	st = "gone"
	_snow()
	var tw := create_tween().set_parallel(true)
	# (and the light and the haze as they were: what comes after is not under this)
	var from := _bared
	var sun := 1.0
	var amb := 1.0
	if rain != null and is_instance_valid(rain):
		rain.set("calm", false)
		if air < 1.0:
			rain.call("set_strength", _poured, 2.6)
		sun = rain.get("sun_k")
		amb = rain.get("amb_k")
	tw.tween_method(func(k: float) -> void:
		if not _was.is_empty():
			_bareness(from * (1.0 - k))
		_light(lerpf(sun, 1.0, k), lerpf(amb, 1.0, k)), 0.0, 1.0, 2.6)
	tw.tween_method(func(k: float) -> void: _mat.set_shader_parameter("melt", k), 0.0, 1.0, 3.2)
	if air < 1.0:
		tw.tween_method(func(k: float) -> void: hos._sky.set_shader_parameter("air", k), air, 1.0, 2.6)
		tw.tween_method(func(k: float) -> void: hos._tiles.set_shader_parameter("rise", k), _amount, 1.0, 2.6)
	if ears < 1.0:
		tw.tween_method(_ears, 0.0, 1.0, 1.4)
	for i in 4:
		_ice[i].set_instance_shader_parameter("wrath", 0.0)
	tw.chain().tween_callback(func() -> void:
		_put_back()
		hos._sky.set_shader_parameter("air", 1.0)
		for m in _ice:
			m.visible = false
		hos._reflect())

func _snow() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(0.075, 0.075)
	qm.material = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, albedo_texture = Fx.soft_dot(),
		albedo_color = Color(0.86, 0.92, 1.0, 0.8), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
	})
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX, emission_box_extents = Vector3(30.0, 8.0, 26.0), direction = Vector3.DOWN, spread = 20.0,
		initial_velocity_min = 1.5, initial_velocity_max = 3.0, gravity = Vector3(0.0, -0.6, 0.0), turbulence_enabled = true, turbulence_noise_strength = 0.6,
		turbulence_noise_scale = 5.0, scale_min = 0.5, scale_max = 1.6,
	})
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = 2200, lifetime = 7.0, one_shot = true, explosiveness = 0.35, process_material = pm, draw_pass_1 = qm, position = Vector3(0.0, 17.0, 0.0),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visibility_aabb = AABB(Vector3(-34.0, -20.0, -30.0), Vector3(68.0, 40.0, 60.0)),
	})
	add_child(p)
