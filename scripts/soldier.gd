extends RefCounted
# The garrison soldier's body: one skinned mesh over a nineteen-bone skeleton.
#
# The old soldier was a hundred little meshes hung off seven rigid pivots, so a
# knee was two capsules meeting at a ball and an elbow did not exist at all:
# both arms were welded to the rifle. This body is a single mesh whose cloth
# runs unbroken from the hip to the boot and from the shoulder to the glove,
# with the knee and the elbow bending inside the sleeve, a torso that twists
# and leans through the waist, and arms that each have a shoulder, an elbow
# and a wrist, so the hands can stay on the rifle while it moves, leave it to
# reload, or let go when the man dies.
#
# It is also far cheaper to draw: one surface per material for the whole man,
# about a dozen draw calls, where the merged pivots cost nearly fifty. Bodies
# are built once per look (variant, headgear, mask, kit) and shared; each
# soldier only brings his own skeleton and his own materials (the tint is how
# he flashes when hit, burns and greys out as a corpse).
#
# Shapes are lofted tubes with superellipse sections (trousers, sleeves, the
# torso, the vest, the head) and superquadrics (pouches, plates, boots, the
# rifle's parts): rounded where the old ones were boxes. Texture coordinates
# are baked at rest so the weave rides with the limb as it bends.

const Garrison = preload("res://scripts/garrison.gd")
const Line = preload("res://scripts/line_kit.gd")
const FieldGear = preload("res://scripts/field_gear.gd")

enum { PELVIS, SPINE, CHEST, NECK, HEAD, GUN, MAG, UARM_R, FARM_R, HAND_R, UARM_L, FARM_L, HAND_L,
	THIGH_R, SHIN_R, FOOT_R, THIGH_L, SHIN_L, FOOT_L }
const BONES := 19
# Separate the torso, helmet, arms and legs in the damage mask. Weapons
# move independently and never inherit a puncture through the uniform.
const REGION := [1, 1, 1, 2, 2, 0, 0, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6]
const NAMES := ["pelvis", "spine", "chest", "neck", "head", "gun", "mag", "uarm_r", "farm_r", "hand_r",
	"uarm_l", "farm_l", "hand_l", "thigh_r", "shin_r", "foot_r", "thigh_l", "shin_l", "foot_l"]
const PARENT := [-1, PELVIS, SPINE, CHEST, NECK, CHEST, GUN, CHEST, UARM_R, FARM_R, CHEST, UARM_L, FARM_L,
	PELVIS, THIGH_R, SHIN_R, PELVIS, THIGH_L, SHIN_L]
# each bone's rest position in its parent (rests carry no rotation: every
# bone's frame lines up with the body's at rest, limbs hanging down -Y)
const OFFSET := [Vector3(0.0, 0.96, 0.0), Vector3(0.0, 0.12, 0.0), Vector3(0.0, 0.22, 0.0),
	Vector3(0.0, 0.20, -0.01), Vector3(0.0, 0.085, 0.0), Vector3.ZERO, Vector3.ZERO,
	Vector3(0.195, 0.15, 0.0), Vector3(0.0, -0.29, 0.0), Vector3(0.0, -0.255, 0.0),
	Vector3(-0.195, 0.15, 0.0), Vector3(0.0, -0.29, 0.0), Vector3(0.0, -0.255, 0.0),
	Vector3(0.095, -0.03, 0.0), Vector3(0.0, -0.42, 0.0), Vector3(0.0, -0.42, 0.0),
	Vector3(-0.095, -0.03, 0.0), Vector3(0.0, -0.42, 0.0), Vector3(0.0, -0.42, 0.0)]
const UPPER := 0.29          # shoulder to elbow
const FORE := 0.255          # elbow to wrist
const THIGH := 0.42
const SHIN := 0.42
const ANKLE := 0.09          # the ankle's height over the sole
# The rifleman's rifle, butt first: at rest its butt sits in the right shoulder
# pocket (chest space) and its magazine in the well (rifle space).
const RIFLE_REST := Vector3(0.12, 0.14, -0.10)
const RIFLE_MAG := Vector3(0.0, -0.03, -0.415)
const RIFLE_MUZZLE := Vector3(0.0, 0.06, -0.955)
# A hand's grip, as [the bar through the fist, the way out of the fist on the
# index side, from the bar toward the palm]. A hanging hand's own grip (hand
# space, right hand; x mirrors for the left), and the rifle's two grips (rifle
# space): the firing hand round the pistol grip, the support hand under the
# handguard.
const BAR := Vector3(-0.026, -0.088, 0.0)
const GRIP_R := [Vector3(0.0, -0.045, -0.298), Vector3(0.0, 0.951, -0.309), Vector3(0.7, 0.0, 0.7)]
const GRIP_L := [Vector3(0.0, 0.058, -0.60), Vector3(0.0, 0.0, -1.0), Vector3(-0.55, -0.83, 0.0)]
const MAG_GRIP := [Vector3(0.0, -0.075, -0.012), Vector3(0.0, 0.0, -1.0), Vector3(-1.0, -0.15, 0.0)]

# The brute's frame: shoulders set out past a broad iron chest, hips set wide
# under heavy thighs, longer arms to reach round the Maul. His spine, neck,
# head and leg lengths stay a man's, so bot.gd's spine chain, pelvis height and
# gait are untouched; only its arm and leg roots read his offsets (_off).
const BRUTE_SHOULDER := 0.24
const BRUTE_HIP := 0.12
const BRUTE_UPPER := 0.30
const BRUTE_FORE := 0.28

# The bone rests for a kind of man ("brute", or anyone else's).
static func offsets(kind: String) -> Array:
	var o: Array = OFFSET.duplicate()
	if kind == "brute":
		for s in [1.0, -1.0]:
			var ua: int = UARM_R if s > 0.0 else UARM_L
			o[ua] = Vector3(BRUTE_SHOULDER * s, 0.15, 0.0)
			o[ua + 1] = Vector3(0.0, -BRUTE_UPPER, 0.0)
			o[ua + 2] = Vector3(0.0, -BRUTE_FORE, 0.0)
			o[THIGH_R if s > 0.0 else THIGH_L] = Vector3(BRUTE_HIP * s, -0.03, 0.0)
	return o

var off: Array = OFFSET.duplicate()
var rest: Array = []                 # each bone's rest position in body space
var bone := PELVIS                   # what the next parts are skinned to
var frame := Transform3D.IDENTITY    # what space the next parts are written in
var res := 1.0                       # facets per curve over the shapes' own counts (mesh_for: RES for the garrison)
var _acc := {}                       # slot -> its arrays
var _order: Array = []               # slots in the order they first appear

static var _cache := {}

func _init(gun_rest := Vector3.ZERO, mag_rest := Vector3.ZERO, kind := "") -> void:
	off = offsets(kind)
	off[GUN] = gun_rest
	off[MAG] = mag_rest
	for i in BONES:
		var p: int = PARENT[i]
		rest.append((off[i] as Vector3) + (rest[p] as Vector3 if p >= 0 else Vector3.ZERO))

# Parts written in a bone's own space from here on.
func on(b: int) -> void:
	bone = b
	frame = Transform3D(Basis.IDENTITY, rest[b])

# Parts written in body space, skinned to `b`.
func body(b: int) -> void:
	bone = b
	frame = Transform3D.IDENTITY

# ---------------------------------------------------------------- arrays ----

func _arr(slot: String) -> Dictionary:
	if not _acc.has(slot):
		_acc[slot] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(),
			"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
		_order.append(slot)
	return _acc[slot]

static func _spow(x: float, p: float) -> float:
	return signf(x) * pow(absf(x), p)

# A texture coordinate baked from a point and its normal: the face it looks
# out of picks the plane, so the weave keeps a steady size on every part.
static func _uv(p: Vector3, n: Vector3) -> Vector2:
	var a := n.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector2(p.z, p.y)
	if a.y >= a.z:
		return Vector2(p.x, p.z)
	return Vector2(p.x, p.y)

# Weights as {bone: weight} -> the four-slot arrays.
static func _bw(w: Dictionary) -> Array:
	var bs := PackedInt32Array([0, 0, 0, 0])
	var ws := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var keys := w.keys()
	keys.sort_custom(func(a, b): return float(w[a]) > float(w[b]))
	var tot := 0.0
	for k in mini(keys.size(), 4):
		tot += float(w[keys[k]])
	for k in mini(keys.size(), 4):
		bs[k] = int(keys[k])
		ws[k] = float(w[keys[k]]) / maxf(tot, 0.0001)
	return [bs, ws]

# Emit a finished piece: local vertices and normals through `xf`, one weight
# set for all of them (or one per vertex).
func _emit(slot: String, xf: Transform3D, v: PackedVector3Array, n: PackedVector3Array,
		uv: PackedVector2Array, idx: PackedInt32Array, w = null, per: Array = []) -> void:
	# packed arrays are values: take them out, grow them, put them back
	var a := _arr(slot)
	var av: PackedVector3Array = a["v"]
	var an: PackedVector3Array = a["n"]
	var auv: PackedVector2Array = a["uv"]
	var ab: PackedInt32Array = a["b"]
	var aw: PackedFloat32Array = a["w"]
	var ai: PackedInt32Array = a["i"]
	var base := av.size()
	var nb := xf.basis.inverse().transposed()
	var one: Array = _bw(w if w is Dictionary else {bone: 1.0})
	for k in v.size():
		av.append(xf * v[k])
		an.append((nb * n[k]).normalized())
		auv.append(uv[k])
		var bw: Array = per[k] if not per.is_empty() else one
		ab.append_array(bw[0])
		aw.append_array(bw[1])
	for k in idx:
		ai.append(base + k)
	a["v"] = av
	a["n"] = an
	a["uv"] = auv
	a["b"] = ab
	a["w"] = aw
	a["i"] = ai

# --------------------------------------------------------------- shapes -----

# A superquadric: a box with its edges rounded off by `n` (2 is an ellipsoid,
# 4 a soft pillow, 8 a crisp rounded box), `size` across, centred on `pos`.
func rbox(slot: String, size: Vector3, pos: Vector3, rot := Vector3.ZERO, n := 4.0, w = null,
		hemi := false, seg := 0, rings := 0) -> void:
	if seg <= 0:
		# small parts get fewer facets: a buckle needs a handful, a plate a dozen
		var big := maxf(size.x, maxf(size.y, size.z))
		seg = 6 if big < 0.05 else (8 if big < 0.13 else 12)
		rings = 4 if big < 0.05 else (6 if big < 0.13 else 8)
	if res > 1.0 and maxf(size.x, maxf(size.y, size.z)) >= 0.13:
		seg = int(round(float(seg) * res))      # (the big shapes are the silhouette; a buckle keeps its handful)
		rings = int(round(float(rings) * res))
	var h := size * 0.5
	var e := 2.0 / n
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rings + 1:
		var phi := lerpf(0.0 if hemi else -PI * 0.5, PI * 0.5, float(r) / float(rings))
		var cp := cos(phi)
		var sp := sin(phi)
		for s in seg + 1:
			var th := TAU * float(s) / float(seg)
			var ct := cos(th)
			var st := sin(th)
			var p := Vector3(h.x * _spow(cp, e) * _spow(ct, e), h.y * _spow(sp, e), h.z * _spow(cp, e) * _spow(st, e))
			var q := Vector3(_spow(cp, 2.0 - e) * _spow(ct, 2.0 - e) / h.x, _spow(sp, 2.0 - e) / h.y,
				_spow(cp, 2.0 - e) * _spow(st, 2.0 - e) / h.z)
			if q.length() < 0.0001:
				q = Vector3(0.0, signf(sp) if sp != 0.0 else 1.0, 0.0)
			q = q.normalized()
			v.append(p)
			nm.append(q)
			uv.append(_uv(p, q))
	for r in rings:
		for s in seg:
			var a := r * (seg + 1) + s
			var b := a + seg + 1
			idx.append_array([a, a + 1, b, a + 1, b + 1, b])
	var xf := frame * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	_emit(slot, xf, v, nm, uv, idx, w)

func ball(slot: String, r: float, pos: Vector3, w = null) -> void:
	rbox(slot, Vector3.ONE * r * 2.0, pos, Vector3.ZERO, 2.0, w)

# A cylinder with flat ends, along its own Y.
func cyl(slot: String, r0: float, r1: float, h: float, pos: Vector3, rot := Vector3.ZERO, w = null, seg := 12) -> void:
	if res > 1.0 and maxf(r0, r1) >= 0.03:
		seg = int(round(float(seg) * res))
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var slope := (r0 - r1) / h
	for s in seg + 1:
		var th := TAU * float(s) / float(seg)
		var d := Vector3(cos(th), 0.0, sin(th))
		var nn := (d + Vector3(0.0, slope, 0.0)).normalized()
		for e in 2:
			var r := r0 if e == 0 else r1
			var p := d * r + Vector3(0.0, -h * 0.5 if e == 0 else h * 0.5, 0.0)
			v.append(p)
			nm.append(nn)
			uv.append(Vector2(th * (r0 + r1) * 0.5, p.y))
	for s in seg:
		var a := s * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	for e in 2:
		var c := v.size()
		var y := -h * 0.5 if e == 0 else h * 0.5
		var r := r0 if e == 0 else r1
		var nn := Vector3(0.0, -1.0 if e == 0 else 1.0, 0.0)
		v.append(Vector3(0.0, y, 0.0))
		nm.append(nn)
		uv.append(Vector2.ZERO)
		for s in seg + 1:
			var th := TAU * float(s) / float(seg)
			var p := Vector3(cos(th) * r, y, sin(th) * r)
			v.append(p)
			nm.append(nn)
			uv.append(Vector2(p.x, p.z))
		for s in seg:
			if e == 0:
				idx.append_array([c, c + 2 + s, c + 1 + s])
			else:
				idx.append_array([c, c + 1 + s, c + 2 + s])
	var xf := frame * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	_emit(slot, xf, v, nm, uv, idx, w)

# A lofted tube through `pts` (Catmull-Rom), its section a superellipse with
# half-widths `rads[i]` = (across, along `fwd`). `wts[i]` is each point's
# {bone: weight}; the weights blend along the tube, which is what lets a
# trouser leg bend at the knee instead of breaking there.
func tube(slot: String, pts: Array, rads: Array, fwd: Vector3, wts: Array, n := 2.0,
		cap0 := true, cap1 := true, sides := 12, sub := 2, gathered := false) -> void:
	if gathered:
		sub += 2
	if res > 1.0:
		# (a limb, the torso, a helmet's rim: more sides round it, and a ring more
		# between its points, so a knee or an elbow bends round, not in facets.
		# Straps and cords keep theirs)
		var big := 0.0
		for r: Vector2 in rads:
			big = maxf(big, maxf(r.x, r.y))
		if big >= 0.03:
			sides = int(round(float(sides) * res))
			if pts.size() >= 3:
				sub += 1
	var m0 := pts.size()
	var cs: Array = []
	var rs: Array = []
	var ws: Array = []
	for i in m0 - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var pa: Vector3 = pts[maxi(i - 1, 0)]
		var pb: Vector3 = pts[mini(i + 2, m0 - 1)]
		for s in sub:
			var t := float(s) / float(sub)
			cs.append(a.cubic_interpolate(b, pa, pb, t))
			rs.append((rads[i] as Vector2).lerp(rads[i + 1], smoothstep(0.0, 1.0, t)))
			ws.append(_wlerp(wts[i], wts[i + 1], t))
	cs.append(pts[m0 - 1])
	rs.append(rads[m0 - 1])
	ws.append(wts[m0 - 1])
	var m := cs.size()
	var ts: Array = []
	var us: Array = []
	var u := fwd.normalized()
	for k in m:
		var t: Vector3 = ((cs[mini(k + 1, m - 1)] as Vector3) - (cs[maxi(k - 1, 0)] as Vector3)).normalized()
		var vv := u - t * u.dot(t)
		if vv.length() < 0.001:
			vv = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.UP)
		u = vv.normalized()
		ts.append(t)
		us.append(u)
	# rings: [centre, frame index, radii, tilt]; caps shrink as domes
	var spec: Array = []
	const CAP := 3
	var r0: Vector2 = rs[0]
	var r1: Vector2 = rs[m - 1]
	if cap0:
		for c in range(CAP, 0, -1):
			var ang := float(c) / float(CAP) * PI * 0.5
			spec.append([(cs[0] as Vector3) - (ts[0] as Vector3) * minf(r0.x, r0.y) * sin(ang) * 0.8, 0, r0 * maxf(cos(ang), 0.02), -tan(minf(ang, 1.4))])
	var arc := 0.0
	for k in m:
		var k0 := maxi(k - 1, 0)
		var k1 := mini(k + 1, m - 1)
		var ds := (cs[k0] as Vector3).distance_to(cs[k1])
		var dr := 0.0
		if ds > 0.0:
			dr = (((rs[k1] as Vector2).x + (rs[k1] as Vector2).y) - ((rs[k0] as Vector2).x + (rs[k0] as Vector2).y)) * 0.5 / ds
		spec.append([cs[k], k, rs[k], -dr])
	if cap1:
		for c in range(1, CAP + 1):
			var ang := float(c) / float(CAP) * PI * 0.5
			spec.append([(cs[m - 1] as Vector3) + (ts[m - 1] as Vector3) * minf(r1.x, r1.y) * sin(ang) * 0.8, m - 1, r1 * maxf(cos(ang), 0.02), tan(minf(ang, 1.4))])
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var per: Array = []
	var e := 2.0 / n
	var prev := Vector3.ZERO
	for si in spec.size():
		var sp: Array = spec[si]
		var k: int = sp[1]
		var t: Vector3 = ts[k]
		var up_k: Vector3 = us[k]
		var ac := t.cross(up_k)
		var c: Vector3 = sp[0]
		var r: Vector2 = sp[2]
		var tilt: float = sp[3]
		if si > 0:
			arc += prev.distance_to(c)
		prev = c
		var bw: Array = _bw(ws[k])
		var per_round := PI * (r.x + r.y)
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var ca := cos(a)
			var sa := sin(a)
			v.append(c + ac * (_spow(ca, e) * r.x) + up_k * (_spow(sa, e) * r.y))
			var rn := (ac * (_spow(ca, 2.0 - e) / maxf(r.x, 0.0001)) + up_k * (_spow(sa, 2.0 - e) / maxf(r.y, 0.0001))).normalized()
			nm.append((rn + t * tilt).normalized())
			# A fixed cut of cloth even where a sleeve narrows. Varying U with
			# the radius pulled the pattern diagonally at the inside seam.
			if gathered:
				var arm := bone == UARM_R or bone == UARM_L
				var side := signf(c.x)
				uv.append(Vector2(float(s) / sides * (0.39 if arm else 0.51) + side * 0.12, arc + side * 0.21))
				var joint := 1.16 if arm else 0.51
				var cuff := 0.962 if arm else 0.246
				var dy := c.y - joint
				var dc := c.y - cuff
				var bunch := 1.0 - smoothstep(0.035, 0.157, absf(dy))
				var hem := smoothstep(0.0, 0.038, dc) * (1.0 - smoothstep(0.04, 0.11, dc))
				var bias := side * ca * 0.019 + sa * 0.014
				var fold := sin(83.0 * (dy + bias)) + 0.47 * sin(119.0 * (dy - bias))
				var bag := 0.003 + 0.002 * sin(4.0 * a + c.y * 17.0)
				bag += bunch * (0.004 + 0.005 * fold) + hem * (0.006 + 0.006 * sin(92.0 * (dc - bias)))
				# Webbing pins the fabric down. Gather the excess on the free side.
				var dist := minf(absf(c.y - 1.03), absf(c.y - 0.976)) if arm else minf(absf(c.y - 0.567), absf(c.y - 0.465))
				if not arm:
					var harness := minf(absf(c.y - 0.76), absf(c.y - 0.66)) if side > 0 else absf(c.y - 0.70)
					dist = minf(dist, harness)
					bag *= 1.0 - smoothstep(0.885, 0.957, c.y)
				var slack := smoothstep(0.011, 0.049, dist)
				bag += (0.002 + 0.0025 * sin(2.0 * a + 15.0 * c.y)) * (1.0 - bunch)
				bag = lerpf(-0.001, bag, 0.16 + 0.84 * slack)
				v[v.size() - 1] += rn * bag * smoothstep(0.0, 0.043, r.x)
			else:
				uv.append(Vector2(float(s) / float(sides) * per_round, arc))
			per.append(bw)
	if gathered:
		_closed_rows(slot, v, uv, sides, per)
		return
	var rows := spec.size()
	for ri in rows - 1:
		for s in sides:
			var a := ri * (sides + 1) + s
			var b := a + sides + 1
			idx.append_array([a, a + 1, b, a + 1, b + 1, b])
	_emit(slot, frame, v, nm, uv, idx, null, per)

static func _wlerp(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k in a:
		out[k] = float(a[k]) * (1.0 - t)
	for k in b:
		out[k] = float(out.get(k, 0.0)) + float(b[k]) * t
	return out

# A thin flat strap along a path (a tube squashed flat).
func strap(slot: String, pts: Array, wide: float, thick: float, flat: Vector3, w: Dictionary) -> void:
	var rads: Array = []
	var wts: Array = []
	for p in pts:
		rads.append(Vector2(wide, thick))
		wts.append(w)
	tube(slot, pts, rads, flat, wts, 4.0, false, false, 8, 3)

# A ring round a limb: a short open tube.
func band(slot: String, c: Vector3, axis: Vector3, r: Vector2, h: float, fwd: Vector3, w: Dictionary, n := 2.2) -> void:
	var a := axis.normalized() * h * 0.5
	tube(slot, [c - a, c + a], [r, r], fwd, [w, w], n, false, false, 14, 1)

# ------------------------------------------------------------- finishing ----

# Describe flexible pieces by their range in a material batch. This keeps
# the story rig, bullet hitboxes and ragdoll on their original skeleton.
var _flex := {}
func flex_start(slot: String) -> int:
	return _arr(slot)["v"].size()

func flex_end(slot: String, start: int, mode: int, top: float, span: float) -> void:
	_flex.get_or_add(slot, []).append([start, flex_start(slot), mode, top, span])

func _gear_uv(slot: String, a: Dictionary) -> PackedVector2Array:
	var v: PackedVector3Array = a["v"]
	var joints: PackedInt32Array = a["b"]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	for i in v.size():
		var p := v[i]
		var w := 0.0
		# The back plate and harness stay attached to the chest, with more
		# play towards the outer pockets. Include their buckles and tools.
		if joints[i * 4] in [CHEST, SPINE] and p.z > 0.161:
			w = smoothstep(0.161, 0.24, p.z)
		# The gun, hands and moving sleeves shake most snow off. Encode
		# that in the sign of the rest height so bending never slides it.
		var joint := joints[i * 4]
		var shed := joint in [GUN, MAG, HAND_L, HAND_R, FARM_L, FARM_R] or (joint in [UARM_L, UARM_R] and p.y < 1.42)
		uv[i] = Vector2(-p.y if shed else p.y, w)
	for band_data: Array in _flex.get(slot, []):
		for i in range(band_data[0], band_data[1]):
			var mode: int = band_data[2]
			var t: float = ((v[i].z if mode == -1 else v[i].y) - band_data[3]) / band_data[4]
			t = clampf(t, 0, 1)
			# Negative for the sling, fixed at both swivels. Other pieces
			# have just one anchor and bend more towards the loose end.
			var weight := -sin(PI * t) if mode == -1 else mode + t * t
			uv[i] = Vector2(uv[i].x, weight)
	return uv

# Every slot's finished arrays, with tangents for the normal maps: {slot: arrays}.
func finish(field_kit := false) -> Dictionary:
	var out := {}
	for slot in _order:
		var a: Dictionary = _acc[slot]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = a["v"]
		arrays[Mesh.ARRAY_NORMAL] = a["n"]
		arrays[Mesh.ARRAY_TEX_UV] = a["uv"]
		if slot == "cuirass":
			# Project in the rest pose, on the front alone, clear of the keel.
			var stamp := PackedVector2Array()
			for p: Vector3 in a["v"]:
				stamp.append(Vector2(0.5, 0.5) + Vector2(p.x - 0.086, 1.378 - p.y) / 0.075 if p.z < 0.0 else Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2] = stamp
		elif field_kit and FieldGear.wears(slot):
			arrays[Mesh.ARRAY_TEX_UV2] = _gear_uv(slot, a)
		arrays[Mesh.ARRAY_BONES] = a["b"]
		arrays[Mesh.ARRAY_WEIGHTS] = a["w"]
		arrays[Mesh.ARRAY_INDEX] = a["i"]
		var st := SurfaceTool.new()
		st.create_from_arrays(arrays)
		st.generate_tangents()
		out[slot] = st.commit_to_arrays()
		if field_kit and FieldGear.wears(slot):
			# Height is already in UV2. Keep the other two coordinates
			# through skinning, along with the part that owns this surface.
			var verts: PackedVector3Array = out[slot][Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = out[slot][Mesh.ARRAY_BONES]
			var anchors := PackedByteArray()
			anchors.resize(verts.size() * 4)
			for i in verts.size():
				var p := verts[i]
				anchors[i * 4] = clampi(roundi(p.x * 255.0) + 128, 0, 255)
				anchors[i * 4 + 1] = clampi(roundi(p.z * 255.0) + 128, 0, 255)
				anchors[i * 4 + 2] = REGION[bones[i * 4]]
			out[slot][Mesh.ARRAY_CUSTOM0] = anchors
	return out

# Two pieces' arrays for one slot, end to end.
static func _join(a: Array, b: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		out[k] = a[k] + b[k]
	if a[Mesh.ARRAY_TEX_UV2] != null and b[Mesh.ARRAY_TEX_UV2] != null:
		out[Mesh.ARRAY_TEX_UV2] = a[Mesh.ARRAY_TEX_UV2] + b[Mesh.ARRAY_TEX_UV2]
		out[Mesh.ARRAY_CUSTOM0] = a[Mesh.ARRAY_CUSTOM0] + b[Mesh.ARRAY_CUSTOM0]
	if a[Mesh.ARRAY_COLOR] != null and b[Mesh.ARRAY_COLOR] != null:
		out[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR] + b[Mesh.ARRAY_COLOR]
	var base := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var ib: PackedInt32Array = (b[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	for i in ib.size():
		ib[i] += base
	out[Mesh.ARRAY_INDEX] = (a[Mesh.ARRAY_INDEX] as PackedInt32Array) + ib
	return out

# The skeleton for a body built by this builder: rests only.
func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in BONES:
		sk.add_bone(NAMES[i])
	for i in BONES:
		if int(PARENT[i]) >= 0:
			sk.set_bone_parent(i, PARENT[i])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, off[i]))
		sk.set_bone_pose_position(i, off[i])
	return sk

# Each soldier keeps the same mesh and LODs. Scale the bind transforms around
# the joints so a broad chest doesn't also stretch his gun, head or fingers.
# Fit the sockets in the pose and the IK solver, leaving bone lengths intact.
func fit_uniform(sk: Skeleton3D, roll: int, variation: float) -> Skin:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var frame_width := rng.randf_range(-1.0, 1.0) * variation
	var bulk := rng.randf_range(-1.0, 1.0) * variation
	var shoulders := 1.0 + 0.115 * frame_width + 0.04 * bulk
	var waist := 1.0 + 0.04 * frame_width + 0.115 * bulk
	var hips := 1.0 + 0.042 * frame_width + 0.068 * bulk
	var depth := 1.0 + 0.035 * frame_width + 0.10 * bulk
	var arm := 1.0 + 0.07 * frame_width + 0.085 * bulk
	var leg := 1.0 + 0.025 * frame_width + 0.09 * bulk
	var skin := sk.create_skin_from_rest_transforms()
	for i in BONES:
		var size := Vector3.ONE
		match i:
			PELVIS: size = Vector3(hips, 1, depth)
			SPINE: size = Vector3(waist, 1, depth)
			CHEST: size = Vector3(shoulders, 1, lerpf(depth, shoulders, 0.36))
			UARM_R, UARM_L: size = Vector3(arm, 1, arm)
			FARM_R, FARM_L: size = Vector3(arm, 1, arm).lerp(Vector3.ONE, 0.38)
			THIGH_R, THIGH_L: size = Vector3(leg, 1, leg)
			SHIN_R, SHIN_L: size = Vector3(leg, 1, leg).lerp(Vector3.ONE, 0.46)
			_: continue
		skin.set_bind_pose(i, skin.get_bind_pose(i).scaled(size))
	for i in [UARM_R, UARM_L, THIGH_R, THIGH_L]:
		off[i].x *= shoulders if i in [UARM_R, UARM_L] else hips
		sk.set_bone_pose_position(i, off[i])
	return skin

# A shot reports the outside of a single broad capsule. Follow the line
# through the posed uniform, using one ellipsoid per section. For a grazing
# hit outside the silhouette, use the nearest edge. Never change damage or IK.
# [bone, centre relative to joint, half extents] in the original suit.
const SECTIONS := [
	[HEAD, Vector3(0, 0.119, -0.012), Vector3(0.119, 0.146, 0.14)],
	[CHEST, Vector3(0, 0.024, -0.006), Vector3(0.203, 0.218, 0.19)],
	[SPINE, Vector3(0, 0.018, 0), Vector3(0.181, 0.155, 0.158)],
	[PELVIS, Vector3(0, -0.018, 0), Vector3(0.185, 0.127, 0.132)],
	[UARM_R, Vector3(0, -0.119, 0), Vector3(0.081, 0.182, 0.086)],
	[UARM_L, Vector3(0, -0.119, 0), Vector3(0.081, 0.182, 0.086)],
	[FARM_R, Vector3(0, -0.142, 0), Vector3(0.057, 0.17, 0.058)],
	[FARM_L, Vector3(0, -0.142, 0), Vector3(0.057, 0.17, 0.058)],
	[THIGH_R, Vector3(0, -0.2, 0), Vector3(0.093, 0.252, 0.104)],
	[THIGH_L, Vector3(0, -0.2, 0), Vector3(0.093, 0.252, 0.104)],
	[SHIN_R, Vector3(0, -0.212, 0), Vector3(0.073, 0.258, 0.081)],
	[SHIN_L, Vector3(0, -0.212, 0), Vector3(0.073, 0.258, 0.081)],
	[FOOT_R, Vector3(0, -0.025, -0.048), Vector3(0.071, 0.069, 0.14)],
	[FOOT_L, Vector3(0, -0.025, -0.048), Vector3(0.071, 0.069, 0.14)],
]

static func mark_hit(kit: FieldGear, sk: Skeleton3D, point: Vector3, dir: Vector3, head: bool, heavy: bool, amount: float, blast: bool) -> void:
	var best := INF
	var at := Vector3.ZERO
	var axis := Vector3.ZERO
	var region := 0
	for section in SECTIONS:
		var joint: int = section[0]
		if head and joint != HEAD:
			continue
		var inv := (sk.get_bone_global_pose(joint) * kit.mesh.skin.get_bind_pose(joint)).affine_inverse()
		var center: Vector3 = sk.get_bone_global_rest(joint).origin + section[1]
		var size: Vector3 = section[2]
		if heavy:
			size *= Vector3(1.19, 1.04, 1.16)
		var p := (inv * point - center) / size
		var d := (inv.basis * dir) / size
		var t := -p.dot(d) / d.length_squared()
		var near := p + d * t
		var disc := 1.0 - near.length_squared()
		var score := t - sqrt(maxf(disc, 0.0) / d.length_squared())
		var edge := p + d * score
		if disc < 0.0:
			score = 2.0 + ((near - near.normalized()) * size).length()
			edge = near.normalized()
		if score < best:
			best = score
			at = center + edge * size
			# Follow the round through protruding kit. Only turn towards
			# the surface normal for grazing shots and near misses.
			var ray := -(inv.basis * dir).normalized()
			axis = (edge / size).normalized().lerp(ray, smoothstep(-0.05, 0.24, disc)).normalized()
			region = REGION[joint]
	kit.strike(at, axis, region, amount, blast)

# A look's mesh, from the cache or put together: `look` is the key and the kit
# list, `weapon` adds the variant's own weapon (a Callable taking a builder).
# A man is two pieces built separately and kept: his body with its weapon (one
# per variant) and his head with its kit (one per headgear look), joined end to
# end into one mesh per combination. Joining is cheap; building is not, so a
# fresh face in the crowd never costs a rebuild of the whole man.
static var _pieces := {}

# The garrison's resolution (2026-11-22, asked for: "a visual/detail/resolution
# upgrade for the mainline soldier"): every big curve of a body or a head built
# here gets RES times its facets (`res`: rbox, cyl, tube). The meshes carry
# LODs (ImporterMesh.generate_lods, about 12 ms a mesh, once a look a
# session): the renderer draws a man across a map from a halved and halved
# again copy, so the extra is spent only up close. Before the LODs a rifleman
# was 17,000 triangles at any range.
const RES := 1.5

static func mesh_for(look: Dictionary, weapon: Callable) -> Dictionary:
	var key := str(look)
	if _cache.has(key):
		return _cache[key]
	var out := _put_together(look, weapon)
	if not OS.get_environment("NOLOD") == "1":
		var im := _importer(out["mesh"])
		im.generate_lods(25.0, 60.0, [])
		out["mesh"] = im.get_mesh()
	_cache[key] = out
	return out

# Behind the title's LOADING card (main.gd `_warm_up`, 2026-12-09): every look
# put together on the main thread (warm_look, the pieces and the join), then
# their LODs, most of the cost, made on the worker pool all at once (warm_lods),
# and each into the cache as mesh_for would have left it (warm_done).
static var _lod_jobs: Array = []     # [key, ImporterMesh, slots]
static var _lod_keys := {}

static func warm_look(look: Dictionary, weapon: Callable) -> void:
	var key := str(look)
	if _cache.has(key) or _lod_keys.has(key):
		return
	var out := _put_together(look, weapon)
	if OS.get_environment("NOLOD") == "1":
		_cache[key] = out
		return
	_lod_keys[key] = true
	_lod_jobs.append([key, _importer(out["mesh"]), out["slots"]])

static func warm_lods() -> int:
	if _lod_jobs.is_empty():
		return -1
	return WorkerThreadPool.add_group_task(_lod_one, _lod_jobs.size(), maxi(1, OS.get_processor_count() - 4), true, "soldier lods")   # (four threads left for the physics)

static func _lod_one(i: int) -> void:
	(_lod_jobs[i][1] as ImporterMesh).generate_lods(25.0, 60.0, [])

# True once warm_lods' task is done (or there was none), its looks then cached.
static func warm_done(task: int) -> bool:
	if task >= 0:
		if not WorkerThreadPool.is_group_task_completed(task):
			return false
		WorkerThreadPool.wait_for_group_task_completion(task)
	for j: Array in _lod_jobs:
		_cache[j[0]] = {"mesh": (j[1] as ImporterMesh).get_mesh(), "slots": j[2]}
	_lod_jobs.clear()
	_lod_keys.clear()
	return true

static func _importer(mesh: ArrayMesh) -> ImporterMesh:
	var im := ImporterMesh.new()
	for i in mesh.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
	return im

# A look's body and head, built or from _pieces, joined into one mesh (no LODs).
static func _put_together(look: Dictionary, weapon: Callable) -> Dictionary:
	var bkey := "body|%s|%s|%s|%s|%s|%s" % [look.get("kind", ""), look.get("gun_rest", Vector3.ZERO), look.get("mag_rest", Vector3.ZERO), look.get("holster", true),
		look.get("elite", false), look.get("kit", 0)]
	var hkey := "head|%s|%s|%s|%s|%s|%s" % [look.get("headgear", 0), look.get("masked", false), look.get("cap", 0),
		look.get("goggles", false), look.get("ears", false), look.get("scarf", false)]
	var S: GDScript = load("res://scripts/soldier.gd")
	if look.get("subop", false):
		bkey += "|subop"  # Daybreak's portrait has the same suit.
	if not _pieces.has(bkey):
		var b = S.new(look.get("gun_rest", Vector3.ZERO), look.get("mag_rest", Vector3.ZERO), look.get("kind", ""))
		b.res = RES
		b.build_body(look)
		Garrison.dress(b, look)
		if weapon.is_valid():
			weapon.call(b)
		_pieces[bkey] = b.finish(true)
		if look.get("kind") in ["rifle", "runner"] and not look.get("elite", false):
			Line.shade(_pieces[bkey])
	if not _pieces.has(hkey):
		var h = S.new()
		h.res = RES
		h._head(look)
		Garrison.head(h, look.get("headgear", 0))
		_pieces[hkey] = h.finish(true)
		if look.get("headgear", 0) in [0, 1, 2, 10, 14, 15]:
			Line.shade(_pieces[hkey])
	var body: Dictionary = _pieces[bkey]
	var head: Dictionary = _pieces[hkey]
	var mesh := ArrayMesh.new()
	var slots: Array = []
	for slot in body:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join(body[slot], head[slot]) if head.has(slot) else body[slot])
		slots.append(slot)
	for slot in head:
		if not body.has(slot):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, head[slot])
			slots.append(slot)
	return {"mesh": mesh, "slots": slots}

# ------------------------------------------------------------------ body ----

# Everything below the neck (the head is its own piece: see mesh_for).
func build_body(look: Dictionary) -> void:
	if look.get("kind", "") == "daybreak":
		_daybreak_body(look.get("subop", false))
		return
	if look.get("kind", "") == "brute":
		_brute_legs()
		_brute_torso(look.get("elite", false), look.get("kit", 0) == 2)
		_brute_arms(look.get("elite", false))
		return
	_legs(look)
	_torso(look)
	_arms(look)
	if look.get("kind") == "rifle" and not look.get("elite", false):
		Line.limbs(self, look.get("kit", 0))
	if look.get("elite", false):
		_elite_plate()
	if look.get("kind", "") == "artillery":
		_gunner_kit()
	if look.get("kind", "") == "sniper":
		_marksman_kit()
	if look.get("kind", "") == "runner":
		_runner_kit()

func _legs(look: Dictionary) -> void:
	var infantry: bool = look.get("kind") == "rifle" and not look.get("elite", false)
	var hem := Vector2(0.045, 0.047) if infantry else Vector2(0.058, 0.062)
	for s in [1.0, -1.0]:
		var th: int = THIGH_R if s > 0.0 else THIGH_L
		var sh: int = SHIN_R if s > 0.0 else SHIN_L
		var ft: int = FOOT_R if s > 0.0 else FOOT_L
		var x: float = 0.095 * s
		var T := {th: 1.0}
		var S := {sh: 1.0}
		body(th)
		# the trouser leg, hip to boot top, bending through three rings at the knee
		tube("cloth", [Vector3(x * 0.9, 1.01, 0.0), Vector3(x * 1.05, 0.91, 0.006), Vector3(x * 1.06, 0.78, 0.0),
				Vector3(x, 0.65, -0.006), Vector3(x, 0.565, -0.006), Vector3(x, 0.51, -0.01),
				Vector3(x, 0.455, 0.0), Vector3(x, 0.37, 0.014), Vector3(x, 0.28, 0.01), Vector3(x, 0.19, 0.0)],
			[Vector2(0.09, 0.095), Vector2(0.098, 0.104), Vector2(0.091, 0.097), Vector2(0.079, 0.085),
				Vector2(0.069, 0.075), Vector2(0.067, 0.073), Vector2(0.065, 0.071), Vector2(0.066, 0.073),
				Vector2(0.061, 0.066), hem],
			Vector3.FORWARD, [T, T, T, T, {th: 0.8, sh: 0.2}, {th: 0.5, sh: 0.5}, {th: 0.2, sh: 0.8}, S, S, S],
			2.2, true, false, 14, 2, true)
		# cargo pocket on the outside of the thigh, its flap and a button (not the
		# runner's: his thighs are taped, _runner_kit)
		var taped: bool = look.get("kind", "") == "runner"
		if not taped:
			rbox("web", Vector3(0.03, 0.13, 0.105), Vector3(x + s * 0.092, 0.74, 0.0), Vector3(0, 0, s * 2.0), 5.0, T)
			rbox("web", Vector3(0.034, 0.03, 0.11), Vector3(x + s * 0.096, 0.81, 0.0), Vector3(0, 0, s * 2.0), 6.0, T)
			ball("metal", 0.007, Vector3(x + s * 0.113, 0.80, -0.0), T)
		if taped:
			pass
		elif s > 0.0 and look.get("holster", true):
			# drop-leg holster on the right thigh, on two leg straps
			rbox("glove", Vector3(0.05, 0.17, 0.10), Vector3(x + 0.1, 0.70, 0.02), Vector3(0, 0, 4), 6.0, T)
			rbox("gun", Vector3(0.034, 0.05, 0.075), Vector3(x + 0.1, 0.80, 0.03), Vector3(-10, 0, 4), 6.0, T)
			band("strap", Vector3(x * 1.05, 0.76, -0.001), Vector3.UP, Vector2(0.096, 0.101), 0.026, Vector3.FORWARD, T)
			band("strap", Vector3(x, 0.66, -0.005), Vector3.UP, Vector2(0.085, 0.091), 0.024, Vector3.FORWARD, T)
		elif s < 0.0:
			rbox("web", Vector3(0.045, 0.12, 0.085), Vector3(x - 0.098, 0.70, 0.01), Vector3(0, 0, -4), 5.0, T)
			band("strap", Vector3(x * 1.025, 0.70, -0.004), Vector3.UP, Vector2(0.091, 0.097), 0.024, Vector3.FORWARD, T)
		# the kneepad on the shin's top, and its straps
		body(sh)
		_line_boot(x, sh, ft, {th: 0.8, sh: 0.2})

# Narrow binding, laces and stitched marks. These paths are already sampled.
func _binding(slot: String, path: Array, width: float, normal: Vector3, w: Dictionary, depth := 0.002) -> void:
	var radii := []
	var weights := []
	for p in path:
		radii.append(Vector2(width * 0.5, depth))
		weights.append(w)
	tube(slot, path, radii, normal, weights, 3.2, false, false, 6, 1)

func _line_boot(x: float, sh: int, ft: int, top: Dictionary) -> void:
	var S := {sh: 1.0}
	var F := {ft: 1.0}
	# A shaped knee cup with a fabric surround and two flex ribs.
	rbox("web", Vector3(0.133, 0.153, 0.059), Vector3(x, 0.514, -0.067), Vector3(-6, 0, 0), 2.6, S, false, 12, 8)
	rbox("helm", Vector3(0.11, 0.123, 0.042), Vector3(x, 0.514, -0.088), Vector3(-6, 0, 0), 2.9, S, false, 14, 8)
	for h: float in [-0.023, 0.018]:
		_binding("gear", [Vector3(x - 0.044, 0.52 + h, -0.1), Vector3(x, 0.51 + h, -0.11),
			Vector3(x + 0.044, 0.52 + h, -0.1)], 0.011, Vector3.FORWARD, S, 0.004)
	# Let the straps turn under at both edges and follow the back of the knee.
	for upper: bool in [false, true]:
		var at := Vector3(x, 0.567, -0.006) if upper else Vector3(x, 0.465, -0.001)
		var r := Vector2(0.075, 0.081) if upper else Vector2(0.071, 0.078)
		var lip := r - Vector2(0.011, 0.011)
		var w := top if upper else S
		tube("strap", [at + Vector3.UP * 0.013, at + Vector3.UP * 0.01, at - Vector3.UP * 0.01, at - Vector3.UP * 0.013],
			[lip, r, r, lip], Vector3.FORWARD, [w, w, w, w], 2.25, false, false, 10, 1)
	# A bloused hem turns into the boot. The tongue and crosses move together.
	var ankle := {sh: 0.8, ft: 0.2}
	var lace := {sh: 0.46, ft: 0.54}
	tube("glove", [Vector3(x, 0.247, 0.006), Vector3(x, 0.224, 0.006), Vector3(x, 0.166, 0.004),
			Vector3(x, 0.113, 0.006), Vector3(x, 0.068, 0.008), Vector3(x, 0.036, 0.01)],
		[Vector2(0.063, 0.071), Vector2(0.073, 0.078), Vector2(0.061, 0.068),
			Vector2(0.059, 0.072), Vector2(0.06, 0.085), Vector2(0.056, 0.075)],
		Vector3.FORWARD, [S, ankle, lace, F, F, F], 2.4, false, false, 10)
	band("strap", Vector3(x, 0.224, 0.006), Vector3.UP, Vector2(0.075, 0.08), 0.024, Vector3.FORWARD, ankle)
	body(ft)
	rbox("rubber", Vector3(0.063, 0.129, 0.025), Vector3(x, 0.148, -0.066), Vector3(5, 0, 0), 4.0, lace, false, 6, 4)
	for i in 5:
		var y := 0.098 + i * 0.022
		var z := -0.089 + i * 0.002
		for s: float in [-1.0, 1.0]:
			_binding("web", [Vector3(x + s * 0.032, y, z + 0.018), Vector3(x, y + 0.01, z + s * 0.002),
				Vector3(x - s * 0.032, y + 0.02, z + 0.018)], 0.005, Vector3.FORWARD, lace)
	Line.boot(self, x, ft)
	for z: float in [-0.165, -0.12, -0.075, 0.014, 0.058]:
		rbox("rubber", Vector3(0.123, 0.019, 0.036), Vector3(x, 0.01, z), Vector3.ZERO, 6.0, F, false, 8, 4)

func _torso(look: Dictionary) -> void:
	var P := {PELVIS: 1.0}
	var SP := {SPINE: 1.0}
	var C := {CHEST: 1.0}
	body(PELVIS)
	# the body under the kit: pelvis, waist and chest in one piece that bends
	# and twists through the waist
	tube("cloth", [Vector3(0.0, 0.865, 0.01), Vector3(0.0, 0.92, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.08, 0.0),
			Vector3(0.0, 1.16, -0.004), Vector3(0.0, 1.24, -0.008), Vector3(0.0, 1.32, -0.01), Vector3(0.0, 1.40, -0.004),
			Vector3(0.0, 1.46, 0.0), Vector3(0.0, 1.505, 0.004)],
		[Vector2(0.085, 0.07), Vector2(0.172, 0.106), Vector2(0.177, 0.11), Vector2(0.163, 0.105), Vector2(0.168, 0.11),
			Vector2(0.186, 0.12), Vector2(0.2, 0.125), Vector2(0.205, 0.12), Vector2(0.18, 0.105), Vector2(0.11, 0.08)],
		Vector3.FORWARD, [P, P, P, {PELVIS: 0.5, SPINE: 0.5}, SP, {SPINE: 0.5, CHEST: 0.5}, C, C, C, C], 2.3, true, true, 16)
	# belt, buckle, and the pouches riding on it
	band("strap", Vector3(0.0, 0.975, 0.0), Vector3.UP, Vector2(0.184, 0.118), 0.045, Vector3.FORWARD, P, 2.4)
	rbox("metal", Vector3(0.05, 0.036, 0.014), Vector3(0.0, 0.975, -0.12), Vector3.ZERO, 6.0, P)
	rbox("web", Vector3(0.09, 0.1, 0.06), Vector3(0.115, 0.95, 0.105), Vector3(0, 30, 0), 4.0, P)
	rbox("web", Vector3(0.11, 0.09, 0.07), Vector3(-0.11, 0.95, 0.11), Vector3(0, -30, 0), 4.0, P)
	rbox("web", Vector3(0.06, 0.09, 0.05), Vector3(-0.18, 0.955, 0.0), Vector3(0, 90, 0), 4.0, P)
	if look.get("kind", "") == "runner":
		body(CHEST)
		return            # (no rifleman's carrier, pouches or pack: his own slick carrier is _runner_kit)
	# the plate carrier: a vest wrapped round the chest, its plate, its straps
	body(CHEST)
	tube("gear", [Vector3(0.0, 1.05, -0.006), Vector3(0.0, 1.12, -0.006), Vector3(0.0, 1.22, -0.013),
			Vector3(0.0, 1.32, -0.015), Vector3(0.0, 1.42, -0.008), Vector3(0.0, 1.465, -0.004)],
		[Vector2(0.183, 0.124), Vector2(0.185, 0.129), Vector2(0.2, 0.138), Vector2(0.213, 0.143), Vector2(0.211, 0.137), Vector2(0.193, 0.124)],
		Vector3.FORWARD, [{PELVIS: 0.3, SPINE: 0.7}, SP, {SPINE: 0.5, CHEST: 0.5}, C, C, C], 3.6, false, false, 18)
	var line: bool = look.get("kind") == "rifle" and not look.get("elite", false)
	if not line:
		rbox("gear", Vector3(0.3, 0.27, 0.03), Vector3(0.0, 1.33, -0.152), Vector3(-2, 0, 0), 7.0, C)      # front plate
	rbox("gear", Vector3(0.3, 0.27, 0.03), Vector3(0.0, 1.33, 0.152), Vector3(2, 0, 0), 7.0, C)        # back plate
	for sx in [1.0, -1.0]:
		rbox("gear", Vector3(0.075, 0.03, 0.27), Vector3(sx * 0.12, 1.475, -0.004), Vector3(0, 0, -sx * 8), 5.0, C)   # shoulder straps
		rbox("metal", Vector3(0.03, 0.02, 0.012), Vector3(sx * 0.12, 1.45, -0.135), Vector3.ZERO, 6.0, C)
	if not line:
		for i in 3:
			var y := 1.29 + float(i) * 0.045
			rbox("web", Vector3(0.31, 0.012, 0.012), Vector3(0.0, y, -0.168), Vector3.ZERO, 6.0, C)          # webbing rows
	# the kangaroo pouch: three rifle magazines under flaps
	for px in [-0.088, 0.0, 0.088]:
		if line:
			Line.pouch(self, px)
			continue
		rbox("web", Vector3(0.078, 0.12, 0.05), Vector3(px, 1.15, -0.152), Vector3(4, 0, 0), 5.0, {SPINE: 0.4, CHEST: 0.6})
		rbox("strap", Vector3(0.08, 0.035, 0.054), Vector3(px, 1.205, -0.155), Vector3(4, 0, 0), 6.0, {SPINE: 0.3, CHEST: 0.7})
		rbox("metal", Vector3(0.016, 0.01, 0.008), Vector3(px, 1.192, -0.183), Vector3.ZERO, 6.0, C)
	if not line:
		rbox("web", Vector3(0.15, 0.075, 0.035), Vector3(0.0, 1.425, -0.155), Vector3(-4, 0, 0), 5.0, C)   # admin pouch
	rbox("web", Vector3(0.06, 0.14, 0.075), Vector3(-0.218, 1.24, 0.02), Vector3(0, 0, 4), 5.0, C)     # radio
	var aerial := flex_start("rubber")
	tube("rubber", [Vector3(-0.215, 1.293, 0.039), Vector3(-0.218, 1.401, 0.033),
			Vector3(-0.225, 1.533, 0.024), Vector3(-0.236, 1.661, 0.01)],
		[Vector2.ONE * 0.006, Vector2.ONE * 0.005, Vector2.ONE * 0.0045, Vector2.ONE * 0.004],
		Vector3.FORWARD, [C, C, C, C], 2.0, false, true, 6, 2)
	flex_end("rubber", aerial, 6, 1.305, 0.35)
	rbox("web", Vector3(0.06, 0.12, 0.07), Vector3(0.218, 1.24, 0.02), Vector3(0, 0, -4), 5.0, C)       # dump pouch
	# a small pack on the back, its straps and its lid (the plain rifleman's other
	# kits carry something else there: _rifle_kit)
	var kit: int = look.get("kit", 0) if line else 0
	if kit == 0:
		rbox("gear", Vector3(0.27, 0.3, 0.09), Vector3(0.0, 1.26, 0.205), Vector3(4, 0, 0), 4.0, C)
		rbox("gear", Vector3(0.25, 0.06, 0.1), Vector3(0.0, 1.41, 0.2), Vector3(4, 0, 0), 5.0, C)
		for sx in [1.0, -1.0]:
			rbox("strap", Vector3(0.03, 0.26, 0.012), Vector3(sx * 0.08, 1.26, 0.255), Vector3(4, 0, 0), 6.0, C)
	# collar: a scarf or the vest's neck guard
	band("web", Vector3(0.0, 1.505, 0.005), Vector3.UP, Vector2(0.075, 0.072), 0.04, Vector3.FORWARD, {CHEST: 0.6, NECK: 0.4}, 2.0)
	if line:
		_rifle_kit(kit)

func _line_webbing(kit: int) -> void:
	var C := {CHEST: 1.0}
	Line.carrier(self, kit)
	Line.pack(self, kit)
	if kit == 1:
		for s: float in [-1.0, 1.0]:
			_binding("web", [Vector3(0.079 * s, 1.413, 0.203), Vector3(0.079 * s, 1.37, 0.22),
				Vector3(0.079 * s, 1.22, 0.215), Vector3(0.079 * s, 1.185, 0.201)], 0.02, Vector3.BACK, C)
		return
	# A soft bellows pocket between the lid straps, stitched fold and buckles.
	var large := kit == 2
	var pack := Vector3(0, 1.336, 0.393) if large else Vector3(0, 1.25, 0.249)
	var tilt := Vector3(5, 0, 0)
	rbox("web", Vector3(0.13, 0.178 if large else 0.125, 0.05), pack, tilt, 4.0, C)
	var lid := pack + Vector3(0, 0.049 if large else 0.027, 0.025)
	rbox("gear", Vector3(0.135, 0.048, 0.02), lid, tilt, 5.0, C, false, 8, 4)
	for s: float in [-1.0, 1.0]:
		var clasp := pack + Vector3(0.079 * s, -0.029, 0.006)
		rbox("helm", Vector3(0.042, 0.048, 0.019), clasp, tilt, 4.0, C)
		rbox("web", Vector3(0.027, 0.021, 0.01), clasp + Vector3(0, 0, 0.008), tilt, 5.0, C)
		var r := 0.06 if large else 0.05
		var end := Vector3(s * 0.201, 1.63, 0.3) if large else Vector3(s * 0.151, 1.47, 0.205)
		var spiral := []
		for j in 28:
			var a := j * 0.53
			spiral.append(end + Vector3(0, sin(a), cos(a)) * r * (0.07 + 0.032 * j))
		_binding("web", spiral, 0.007, Vector3.RIGHT * s, C)

# The plain rifleman's kit (2026-11-22, asked for: a visual and detail upgrade
# for the mainline soldier): what a line infantryman carries, over the carrier
# and pack _torso gives every rifleman. Only his (look kind "rifle", not the
# elite): the elite's plate, the marksman's ghillie and the gunner's apron go
# over the same places.
func _rifle_kit(kit := 0) -> void:
	var C := {CHEST: 1.0}
	var P := {PELVIS: 1.0}
	body(CHEST)
	_line_webbing(kit)
	# the drinking tube off the pack, over the right shoulder, its bite valve at the plate
	if kit != 2:
		tube("rubber", [Vector3(0.09, 1.43, 0.2), Vector3(0.112, 1.505, 0.1), Vector3(0.116, 1.512, -0.02),
				Vector3(0.11, 1.482, -0.13), Vector3(0.1, 1.42, -0.178)],
			[Vector2(0.008, 0.008), Vector2(0.008, 0.008), Vector2(0.008, 0.008), Vector2(0.008, 0.008), Vector2(0.009, 0.009)],
			Vector3.RIGHT, [C, C, C, C, C], 2.0, true, true, 6, 3)
	# a double magazine pouch on the left side, open-topped, the two mags showing
	rbox("web", Vector3(0.05, 0.11, 0.078), Vector3(-0.236, 1.2, -0.09), Vector3(0, 0, 4), 5.0, C)
	for mz in [-0.108, -0.072]:
		rbox("gun", Vector3(0.024, 0.05, 0.033), Vector3(-0.238, 1.268, mz), Vector3(0, 0, 4), 6.0, C)
		rbox("rubber", Vector3(0.026, 0.012, 0.035), Vector3(-0.238, 1.292, mz), Vector3(0, 0, 4), 6.0, C)   # its pull tab
	if kit != 0:
		_rifle_kit_b(kit)
		return
	# the pack: compression straps across it, a pocket each side, a bedroll strapped on top
	for y in [1.17, 1.31]:
		rbox("strap", Vector3(0.276, 0.016, 0.008), Vector3(0.0, y, 0.252), Vector3(4, 0, 0), 6.0, C)
		ball("metal", 0.007, Vector3(0.06, y, 0.258), C)
	for sx in [1.0, -1.0]:
		rbox("web", Vector3(0.042, 0.16, 0.076), Vector3(sx * 0.155, 1.22, 0.205), Vector3(4, 0, 0), 5.0, C)
		rbox("web", Vector3(0.046, 0.03, 0.08), Vector3(sx * 0.155, 1.3, 0.205), Vector3(4, 0, 0), 6.0, C)    # its flap
	cyl("cover", 0.05, 0.05, 0.3, Vector3(0.0, 1.47, 0.205), Vector3(0, 0, 90), C, 12)
	for sx in [1.0, -1.0]:
		band("strap", Vector3(sx * 0.09, 1.47, 0.205), Vector3.RIGHT, Vector2(0.053, 0.053), 0.018, Vector3.UP, C)
	# a canteen in its cover on the right hip
	body(PELVIS)
	cyl("web", 0.045, 0.045, 0.13, Vector3(0.19, 0.935, 0.03), Vector3.ZERO, P, 12)
	cyl("gun", 0.016, 0.016, 0.022, Vector3(0.19, 1.01, 0.03), Vector3.ZERO, P, 8)        # its cap
	rbox("strap", Vector3(0.05, 0.02, 0.06), Vector3(0.19, 0.99, 0.03), Vector3.ZERO, 6.0, P)
	body(CHEST)

# The plain rifleman's other kits (2026-12-08, asked for: "some model variants
# for the base soldiers"), rolled per man in bot.gd (look key "kit"): 0 the
# line's (the small pack, its bedroll and canteen: _rifle_kit), 1 the
# assaulter's, 2 the porter's. Each changes what stands off his back and
# shoulders, so they read apart at range.
func _rifle_kit_b(kit: int) -> void:
	var C := {CHEST: 1.0}
	var P := {PELVIS: 1.0}
	body(CHEST)
	if kit == 1:
		# the assaulter: no pack, a flat water carrier on the back plate and a
		# breaching bar slung across it, a collar of armour round the neck, a
		# guard hung off the belt (and plates on his upper arms: _arms)
		rbox("gear", Vector3(0.22, 0.25, 0.045), Vector3(0.0, 1.3, 0.19), Vector3(3, 0, 0), 5.0, C)
		rbox("strap", Vector3(0.232, 0.016, 0.05), Vector3(0.0, 1.37, 0.19), Vector3(3, 0, 0), 6.0, C)
		rbox("strap", Vector3(0.232, 0.016, 0.05), Vector3(0.0, 1.22, 0.192), Vector3(3, 0, 0), 6.0, C)
		cyl("gun", 0.014, 0.014, 0.66, Vector3(0.0, 1.29, 0.236), Vector3(0, 0, 38), C, 8)          # the bar
		rbox("gun", Vector3(0.024, 0.07, 0.045), Vector3(-0.21, 1.56, 0.236), Vector3(0, 0, 38), 6.0, C)    # its claw over the left shoulder
		rbox("gun", Vector3(0.05, 0.026, 0.03), Vector3(0.212, 1.03, 0.236), Vector3(0, 0, -52), 6.0, C)    # its adze at the right hip
		band("gear", Vector3(0.0, 1.505, 0.008), Vector3.UP, Vector2(0.104, 0.098), 0.075, Vector3.FORWARD, {CHEST: 0.7, NECK: 0.3}, 2.4)   # the collar
		body(PELVIS)
		var G := {PELVIS: 0.6, THIGH_R: 0.2, THIGH_L: 0.2}
		rbox("gear", Vector3(0.15, 0.14, 0.028), Vector3(0.0, 0.88, -0.135), Vector3(10, 0, 0), 4.0, G)   # the groin guard
		rbox("strap", Vector3(0.155, 0.014, 0.03), Vector3(0.0, 0.945, -0.128), Vector3(10, 0, 0), 6.0, G)
		body(CHEST)
		return
	# the porter: a framed rucksack standing up past his shoulders, its lid
	# strapped down, a bedroll across its top, a pocket each side and an
	# entrenching tool down the right, padded straps over the carrier, and his
	# canteen on the hip as the line's
	rbox("gear", Vector3(0.32, 0.44, 0.19), Vector3(0.0, 1.31, 0.29), Vector3(5, 0, 0), 4.5, C)         # the sack
	rbox("gear", Vector3(0.3, 0.075, 0.21), Vector3(0.0, 1.535, 0.305), Vector3(5, 0, 0), 4.0, C)       # its lid
	for sx in [1.0, -1.0]:
		rbox("strap", Vector3(0.024, 0.36, 0.012), Vector3(sx * 0.075, 1.36, 0.392), Vector3(5, 0, 0), 6.0, C)   # the lid's straps down its back
		ball("metal", 0.008, Vector3(sx * 0.075, 1.2, 0.384), C)
		rbox("web", Vector3(0.06, 0.2, 0.13), Vector3(sx * 0.19, 1.22, 0.285), Vector3(5, 0, 0), 5.0, C)        # a side pocket
		rbox("web", Vector3(0.064, 0.035, 0.134), Vector3(sx * 0.19, 1.315, 0.287), Vector3(5, 0, 0), 6.0, C)   # its flap
		cyl("metal", 0.009, 0.009, 0.5, Vector3(sx * 0.158, 1.32, 0.19), Vector3(5, 0, 0), C, 6)                # the frame
		rbox("web", Vector3(0.066, 0.024, 0.3), Vector3(sx * 0.108, 1.5, 0.0), Vector3(0, 0, -sx * 8), 5.0, C)  # a padded strap over the shoulder...
		rbox("web", Vector3(0.05, 0.2, 0.022), Vector3(sx * 0.115, 1.37, -0.18), Vector3(-4, 0, 0), 5.0, C)     # ...and down the front
	cyl("cover", 0.06, 0.06, 0.4, Vector3(0.0, 1.63, 0.3), Vector3(0, 0, 90), C, 12)                      # the bedroll
	for sx in [1.0, -1.0]:
		band("strap", Vector3(sx * 0.13, 1.63, 0.3), Vector3.RIGHT, Vector2(0.063, 0.063), 0.018, Vector3.UP, C)
	cyl("strap", 0.012, 0.012, 0.3, Vector3(0.232, 1.26, 0.33), Vector3(5, 0, 0), C, 6)                   # the tool's haft
	rbox("gun", Vector3(0.012, 0.15, 0.12), Vector3(0.236, 1.47, 0.338), Vector3(5, 0, 0), 6.0, C)       # its blade, up
	body(PELVIS)
	cyl("web", 0.045, 0.045, 0.13, Vector3(0.19, 0.935, 0.03), Vector3.ZERO, P, 12)
	cyl("gun", 0.016, 0.016, 0.022, Vector3(0.19, 1.01, 0.03), Vector3.ZERO, P, 8)
	rbox("strap", Vector3(0.05, 0.02, 0.06), Vector3(0.19, 0.99, 0.03), Vector3.ZERO, 6.0, P)
	body(CHEST)

func _arms(look: Dictionary) -> void:
	var infantry: bool = look.get("kind") == "rifle" and not look.get("elite", false)
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		var fa: int = FARM_R if s > 0.0 else FARM_L
		var hd: int = HAND_R if s > 0.0 else HAND_L
		var x: float = 0.195 * s
		var U := {ua: 1.0}
		var F := {fa: 1.0}
		body(ua)
		# the sleeve, shoulder to cuff, bending inside at the elbow
		tube("cloth", [Vector3(x, 1.455 if infantry else 1.505, 0.0), Vector3(x * 1.01, 1.44, 0.0), Vector3(x * 1.01, 1.33, 0.004),
				Vector3(x, 1.225, 0.008), Vector3(x, 1.16, 0.012), Vector3(x, 1.10, 0.01), Vector3(x, 1.03, 0.004), Vector3(x, 0.955, 0.0)],
			[Vector2(0.058, 0.06), Vector2(0.07, 0.068), Vector2(0.06, 0.058), Vector2(0.053, 0.052),
				Vector2(0.052, 0.051), Vector2(0.054, 0.052), Vector2(0.05, 0.047), Vector2(0.043, 0.04)],
			Vector3.FORWARD, [U, U, U, {ua: 0.85, fa: 0.15}, {ua: 0.5, fa: 0.5}, {ua: 0.15, fa: 0.85}, F, F], 2.1, true, false, 14, 2, true)
		# a shoulder plate (not the runner's: he runs light, _runner_kit) and an elbow pad
		if infantry:
			Line.shoulder(self, s, x, U)
		elif look.get("kind", "") != "runner":
			rbox("gear", Vector3(0.15, 0.1, 0.16), Vector3(x + s * 0.012, 1.465, 0.0), Vector3(0, 0, -s * 18), 2.6, U, true)
			rbox("strap", Vector3(0.12, 0.016, 0.14), Vector3(x + s * 0.006, 1.452, 0.0), Vector3(0, 0, -s * 18), 6.0, U)
		var assault: bool = infantry and look.get("kit", 0) == 1
		if assault:
			# the assaulter's arm armour: a plate round the upper arm under the shoulder's, on its strap
			rbox("gear", Vector3(0.145, 0.12, 0.155), Vector3(x + s * 0.026, 1.365, 0.0), Vector3(0, 0, -s * 8), 3.0, U)
			band("strap", Vector3(x + s * 0.019, 1.317, 0.0), Vector3(s * 0.14, 1, 0), Vector2(0.063, 0.069), 0.017, Vector3.FORWARD, U, 2.7)
		elif infantry:
			# a pocket on the outside of the sleeve under the shoulder plate, its flap
			rbox("cloth", Vector3(0.02, 0.085, 0.072), Vector3(x + s * 0.06, 1.345, 0.002), Vector3(0, 0, -s * 3), 5.0, U)
			rbox("cloth", Vector3(0.024, 0.026, 0.076), Vector3(x + s * 0.062, 1.392, 0.002), Vector3(0, 0, -s * 3), 6.0, U)
		band("web", Vector3(x, 0.976, 0), Vector3.UP, Vector2(0.054, 0.052), 0.042, Vector3.FORWARD, F)
		band("strap", Vector3(x, 0.964, 0), Vector3.UP, Vector2(0.055, 0.053), 0.013, Vector3.FORWARD, F)
		# Close the sleeve into the glove even when the wrist turns hard.
		tube("glove", [Vector3(x, 0.976, 0), Vector3(x, 0.949, 0), Vector3(x, 0.916, 0),
				Vector3(x, 0.894, 0), Vector3(x, 0.869, 0)],
			[Vector2(0.041, 0.04), Vector2(0.05, 0.048), Vector2(0.044, 0.043),
				Vector2(0.041, 0.039), Vector2(0.026, 0.04)], Vector3.FORWARD,
			[F, F, {fa: 0.65, hd: 0.35}, {fa: 0.15, hd: 0.85}, {hd: 1.0}], 2.2, false, true, 8, 1)
		rbox("gear", Vector3(0.07, 0.075, 0.04), Vector3(x, 1.165, 0.052), Vector3.ZERO, 3.0, {ua: 0.5, fa: 0.5})
		band("strap", Vector3(x, 1.03, 0.004), Vector3.UP, Vector2(0.052, 0.049), 0.014, Vector3.FORWARD, F)
		_glove(s, x, 0.905, 1.0, infantry)

# The gloved fist closed round its bar, its wrist at height `wy`, `k` times a
# man's: cuff, back of the hand, curled fingers, knuckle guard, thumb. It is
# scaled about the bar itself, so a bigger fist still closes on the same grip.
func _glove(s: float, x: float, wy: float, k := 1.0, line := false) -> void:
	var hd: int = HAND_R if s > 0.0 else HAND_L
	var fa: int = hd - 1
	var H := {hd: 1.0}
	body(hd)
	var bar := Vector3(x + BAR.x * s, wy + BAR.y, 0.0)
	frame = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), bar * (1.0 - k)) * Transform3D(Basis.IDENTITY, Vector3(0.0, wy - 0.905, 0.0))
	tube("glove", [Vector3(x, 0.965, 0.0), Vector3(x, 0.93, 0.0), Vector3(x, 0.895, 0.0)],
		[Vector2(0.046, 0.043), Vector2(0.045, 0.042), Vector2(0.04, 0.038)],
		Vector3.FORWARD, [{fa: 0.6, hd: 0.4}, {fa: 0.2, hd: 0.8}, H], 2.2, false, false, 12)
	rbox("glove", Vector3(0.034, 0.085, 0.088), Vector3(x + s * 0.008, 0.855, 0.0), Vector3(0, 0, -s * 6), 3.0, H)
	if line:
		Line.fingers(self, s, x, H)
	else:
		rbox("glove", Vector3(0.05, 0.042, 0.086), Vector3(x - s * 0.016, 0.808, 0.0), Vector3(0, 0, s * 12), 3.0, H)
		rbox("gear", Vector3(0.016, 0.026, 0.07), Vector3(x + s * 0.025, 0.818, 0.0), Vector3.ZERO, 4.0, H)   # knuckle guard
	tube("glove", [Vector3(x - s * 0.01, 0.875, -0.036), Vector3(x - s * 0.022, 0.84, -0.05), Vector3(x - s * 0.03, 0.81, -0.048)],
		[Vector2(0.013, 0.013), Vector2(0.012, 0.012), Vector2(0.011, 0.011)], Vector3.RIGHT, [H, H, H], 2.0, true, true, 8, 2)
	body(hd)

# ---------------------------------------------------------------- elite ----
# The elite's plate, laid over a rifleman's kit (look "elite"; bot.gd is_elite):
# a breastplate and a back plate with side plates under the arms, a gorget
# standing round the neck, three lames over each shoulder, elbow cops and
# vambraces, a fauld off the belt, a tasset down the front of each thigh, knee
# cops and greaves. All of it slot "armour". The first rank's mark, slot
# "mark", is a double chevron on the breast (and a stripe over the helm's
# crown: _head, headgear 7).
func _elite_plate() -> void:
	var P := {PELVIS: 1.0}
	var C := {CHEST: 1.0}
	body(CHEST)
	rbox("armour", Vector3(0.37, 0.31, 0.084), Vector3(0.0, 1.335, -0.152), Vector3(-3, 0, 0), 3.2, C, false, 14, 8)    # the breastplate
	rbox("armour", Vector3(0.37, 0.33, 0.06), Vector3(0.0, 1.33, 0.148), Vector3(3, 0, 0), 3.2, C, false, 14, 8)        # the back plate (the pack rides on it)
	for sx in [1.0, -1.0]:
		rbox("armour", Vector3(0.05, 0.25, 0.23), Vector3(sx * 0.202, 1.29, 0.0), Vector3(0, 0, sx * 3), 3.4, C)        # a side plate under the arm
		for row in 2:
			rbox("mark", Vector3(0.108, 0.024, 0.012), Vector3(sx * 0.054, 1.392 - 0.046 * float(row), -0.193), Vector3(-3, 0, sx * 28), 6.0, C)   # a bar of the chevron
			rbox("mark", Vector3(0.108, 0.024, 0.012), Vector3(sx * 0.054, 1.3 - 0.046 * float(row), 0.251), Vector3(4, 0, sx * 28), 6.0, C)      # ...and of the one on his pack, for whoever is behind him
	tube("armour", [Vector3(0.0, 1.488, 0.006), Vector3(0.0, 1.578, 0.006)], [Vector2(0.094, 0.098), Vector2(0.104, 0.108)],
		Vector3.FORWARD, [{CHEST: 0.7, NECK: 0.3}, {CHEST: 0.5, NECK: 0.5}], 2.4, true, true, 16, 1)                        # the gorget
	body(PELVIS)
	for sx in [1.0, -1.0]:
		rbox("armour", Vector3(0.15, 0.12, 0.035), Vector3(sx * 0.098, 0.925, -0.112), Vector3(8, 0, sx * -5), 3.2, P)  # the fauld's front plates
		rbox("armour", Vector3(0.15, 0.12, 0.035), Vector3(sx * 0.098, 0.925, 0.108), Vector3(-8, 0, sx * -5), 3.2, P)  # ...and its back
	rbox("armour", Vector3(0.085, 0.13, 0.045), Vector3(0.0, 0.9, -0.108), Vector3(10, 0, 0), 2.8, P)
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		var fa: int = FARM_R if s > 0.0 else FARM_L
		var th: int = THIGH_R if s > 0.0 else THIGH_L
		var sh: int = SHIN_R if s > 0.0 else SHIN_L
		var x: float = 0.195 * s
		var xl: float = 0.095 * s
		var U := {ua: 1.0}
		var F := {fa: 1.0}
		var T := {th: 1.0}
		var S := {sh: 1.0}
		# the shoulder: a domed cap and two lames under it, each further out and down
		body(ua)
		rbox("armour", Vector3(0.21, 0.13, 0.24), Vector3(x + s * 0.028, 1.478, 0.0), Vector3(0, 0, -s * 20), 2.5, U, true, 14, 6)
		rbox("armour", Vector3(0.2, 0.07, 0.23), Vector3(x + s * 0.064, 1.438, 0.0), Vector3(0, 0, -s * 32), 3.2, U)
		rbox("armour", Vector3(0.17, 0.065, 0.21), Vector3(x + s * 0.082, 1.384, 0.0), Vector3(0, 0, -s * 40), 3.2, U)
		rbox("armour", Vector3(0.09, 0.09, 0.06), Vector3(x, 1.165, 0.05), Vector3.ZERO, 2.6, {ua: 0.5, fa: 0.5})             # the elbow cop
		body(fa)
		tube("armour", [Vector3(x, 1.125, 0.008), Vector3(x, 0.995, 0.004)], [Vector2(0.061, 0.059), Vector2(0.053, 0.051)],
			Vector3.FORWARD, [F, F], 3.0, true, true, 12, 1)                                                                   # the vambrace
		# the leg: a tasset down the front of the thigh, a knee cop, a greave
		body(th)
		rbox("armour", Vector3(0.135, 0.25, 0.05), Vector3(xl, 0.78, -0.078), Vector3(4, 0, 0), 3.2, T)
		body(sh)
		rbox("armour", Vector3(0.125, 0.135, 0.06), Vector3(xl, 0.52, -0.076), Vector3(-6, 0, 0), 2.6, S)
		tube("armour", [Vector3(xl, 0.445, -0.01), Vector3(xl, 0.26, -0.002)], [Vector2(0.075, 0.081), Vector2(0.067, 0.073)],
			Vector3.FORWARD, [S, S], 3.0, true, true, 12, 1)
	body(CHEST)

# What an elite's carbine has that the line's has not: a second magazine clamped
# beside the first, and the white band round the handguard.
func elite_rifle() -> void:
	on(GUN)
	var G := {GUN: 1.0}
	rbox("mark", Vector3(0.058, 0.064, 0.022), Vector3(0.0, 0.058, -0.745), Vector3.ZERO, 5.0, G)
	on(MAG)
	var M := {MAG: 1.0}
	rbox("gun", Vector3(0.03, 0.1, 0.064), Vector3(0.037, -0.064, -0.004), Vector3(8, 0, 0), 6.0, M)
	rbox("gun", Vector3(0.03, 0.085, 0.062), Vector3(0.037, -0.142, -0.022), Vector3(18, 0, 0), 6.0, M)
	rbox("rubber", Vector3(0.036, 0.016, 0.07), Vector3(0.037, -0.186, -0.037), Vector3(18, 0, 0), 5.0, M)
	rbox("metal", Vector3(0.078, 0.028, 0.05), Vector3(0.018, -0.105, -0.014), Vector3(13, 0, 0), 6.0, M)                # the clamp

# A SubOperative's carbine (bot.gd is_subop): the line's, with a bayonet fixed
# under the muzzle, for whoever gets close enough to meet it (slot "blade", its
# ground edge "edge").
func subop_rifle() -> void:
	on(GUN)
	var G := {GUN: 1.0}
	cyl("metal", 0.016, 0.016, 0.022, Vector3(0.0, 0.058, -0.86), Vector3(90, 0, 0), G, 12)                   # the muzzle ring
	rbox("gun", Vector3(0.022, 0.026, 0.1), Vector3(0.0, 0.024, -0.815), Vector3.ZERO, 5.0, G)                # the hilt, under the barrel
	rbox("metal", Vector3(0.014, 0.06, 0.012), Vector3(0.0, 0.04, -0.868), Vector3.ZERO, 5.0, G)              # the crossguard
	rbox("blade", Vector3(0.006, 0.03, 0.22), Vector3(0.0, 0.026, -0.982), Vector3.ZERO, 6.0, G)              # the blade
	rbox("edge", Vector3(0.004, 0.007, 0.2), Vector3(0.0, 0.009, -0.976), Vector3.ZERO, 6.0, G)               # its edge
	rbox("blade", Vector3(0.006, 0.022, 0.022), Vector3(0.0, 0.019, -1.094), Vector3(45, 0, 0), 6.0, G)       # the point

# --------------------------------------------------------------- gunner ----
# The artillery man's own kit (2026-11-16, asked for: his own, more distinctive
# model; he was a rifleman in a different colour holding a mortar). Over the
# rifleman's body: a gunner's blast apron of scorched leather from the chest to
# the thighs (slot "apron"), a binocular case on it, and on his back a rack of
# mortar bombs hung nose down, banded in ochre (slot "mark"), the top two
# with their finned tails up over his shoulders. His head is headgear 8 (_head):
# a broad-brimmed steel helmet, ear defenders, round goggles, a wrap.
func _gunner_kit() -> void:
	var P := {PELVIS: 1.0}
	var C := {CHEST: 1.0}
	body(CHEST)
	# the apron: a stiff leather panel standing off the kit, its foot following
	# the legs a little so a stride does not come through it
	tube("apron", [Vector3(0.0, 1.44, -0.188), Vector3(0.0, 1.3, -0.212), Vector3(0.0, 1.12, -0.206), Vector3(0.0, 0.97, -0.178),
			Vector3(0.0, 0.86, -0.178), Vector3(0.0, 0.75, -0.184)],
		[Vector2(0.15, 0.014), Vector2(0.19, 0.016), Vector2(0.2, 0.016), Vector2(0.212, 0.016), Vector2(0.222, 0.016), Vector2(0.228, 0.014)],
		Vector3.FORWARD, [C, {CHEST: 0.6, SPINE: 0.4}, {SPINE: 0.5, PELVIS: 0.5}, P, {PELVIS: 0.7, THIGH_R: 0.15, THIGH_L: 0.15},
			{PELVIS: 0.5, THIGH_R: 0.25, THIGH_L: 0.25}], 3.0, true, true, 12)
	strap("strap", [Vector3(-0.13, 1.43, -0.19), Vector3(-0.1, 1.51, -0.1), Vector3(0.0, 1.54, -0.02), Vector3(0.1, 1.51, -0.1),
		Vector3(0.13, 1.43, -0.19)], 0.014, 0.003, Vector3.UP, C)                                   # its neck strap
	for sx in [1.0, -1.0]:
		ball("metal", 0.011, Vector3(sx * 0.13, 1.43, -0.196), C)                                   # its rivets
	rbox("strap", Vector3(0.12, 0.08, 0.06), Vector3(-0.075, 1.25, -0.246), Vector3(0, 0, 4), 5.0, C)   # the binocular case
	rbox("metal", Vector3(0.03, 0.012, 0.014), Vector3(-0.075, 1.27, -0.278), Vector3.ZERO, 6.0, C)    # its catch
	# the rack on his back: two rails and two crossbars, the bombs in it nose
	# down, each a fat dark body with its ochre band, a fuse at the foot and a
	# finned tail at the top
	for sx in [1.0, -1.0]:
		cyl("metal", 0.012, 0.012, 0.7, Vector3(sx * 0.2, 1.33, 0.33), Vector3.ZERO, C, 8)
	for y in [1.06, 1.46]:
		rbox("metal", Vector3(0.42, 0.022, 0.03), Vector3(0.0, y, 0.33), Vector3.ZERO, 6.0, C)
	for bp: Vector3 in [Vector3(-0.1, 1.28, 0.33), Vector3(0.0, 1.28, 0.33), Vector3(0.1, 1.28, 0.33),
			Vector3(-0.14, 1.53, 0.41), Vector3(0.14, 1.53, 0.41)]:
		rbox("gun", Vector3(0.08, 0.21, 0.08), bp, Vector3.ZERO, 2.3, C)
		band("mark", bp + Vector3(0.0, 0.035, 0.0), Vector3.UP, Vector2(0.041, 0.041), 0.02, Vector3.FORWARD, C, 2.0)
		cyl("metal", 0.012, 0.02, 0.05, bp - Vector3(0.0, 0.12, 0.0), Vector3.ZERO, C, 8)
		cyl("gun", 0.017, 0.017, 0.13, bp + Vector3(0.0, 0.165, 0.0), Vector3.ZERO, C, 8)
		for k in 4:
			var a := PI * 0.25 + PI * 0.5 * float(k)
			rbox("gun", Vector3(0.056, 0.075, 0.006), bp + Vector3(cos(a) * 0.028, 0.2, sin(a) * 0.028), Vector3(0, -rad_to_deg(a), 0), 6.0, C)
	body(CHEST)

# ------------------------------------------------------------- marksman ----
# The marksman's own kit (2026-11-17, asked for: "make the sniper distinctive";
# he was a rifleman with no helmet, tinted green, holding a long rifle). Over
# the rifleman's body: a ghillie mantle (slot "ghillie"), a cowl over the
# shoulders and a shag of burlap strips hanging from it, down his back to the
# backs of his knees and over his upper arms, in two shades (the second is
# "cover"). His head is headgear 9 (_head): a deep hood, a dark hollow for a
# face, and one lens over his shooting eye, lit. Read from across a map: a
# shapeless, hooded thing, one eye burning, the long rifle.
const MANTLE_SEED := 4127
# The mantle's shape round him at a height, for the strips to lie on: its
# half-width across (clear of the arms hanging at his sides), how far out it
# stands behind (over the pack and the seat) and in front (over the pouches).
const MANTLE_X := [[1.46, 0.3], [1.2, 0.315], [0.95, 0.305], [0.45, 0.26]]
const MANTLE_BACK := [[1.46, 0.235], [1.32, 0.305], [1.12, 0.3], [0.98, 0.22], [0.8, 0.18], [0.45, 0.165]]
const MANTLE_FRONT := [[1.46, 0.215], [1.3, 0.205], [1.1, 0.205], [0.95, 0.16], [0.8, 0.15]]
# The rows of strips, as [from angle, to angle round him (0 straight behind,
# positive to his right), how many, their top, the shortest and longest foot]:
# the long ones down his back and sides to the knees, a shorter row laid over
# them, and down his front on both sides of the vest (shorter on the
# right, where the rifle's butt sits).
const MANTLE_ROWS := [[-1.6, 1.6, 26, 1.44, 0.44, 0.7], [-1.25, 1.25, 15, 1.27, 0.84, 1.0],
	[1.8, 2.5, 4, 1.44, 1.04, 1.18], [-2.5, -1.8, 5, 1.44, 0.88, 1.06]]

func _marksman_kit() -> void:
	var C := {CHEST: 1.0}
	var rng := RandomNumberGenerator.new()
	rng.seed = MANTLE_SEED
	body(CHEST)
	# the cowl: a cone of the cloth from the neck out over the shoulder plates
	tube("ghillie", [Vector3(0.0, 1.6, 0.012), Vector3(0.0, 1.54, 0.016), Vector3(0.0, 1.48, 0.02), Vector3(0.0, 1.43, 0.022)],
		[Vector2(0.088, 0.084), Vector2(0.17, 0.14), Vector2(0.27, 0.2), Vector2(0.305, 0.235)],
		Vector3.FORWARD, [{CHEST: 0.5, NECK: 0.5}, C, C, C], 2.4, false, false, 18)
	for row: Array in MANTLE_ROWS:
		var count: int = row[2]
		for i in count:
			var a := lerpf(float(row[0]), float(row[1]), (float(i) + rng.randf_range(-0.3, 0.3)) / float(count - 1))
			_ghillie_strip("ghillie" if rng.randf() < 0.6 else "cover", a, float(row[3]), rng.randf_range(float(row[4]), float(row[5])), rng)
	# over each upper arm, hanging from the cowl's side to the elbow, on the arm
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		for k in 5:
			var z := lerpf(-0.09, 0.1, float(k) / 4.0) + rng.randf_range(-0.012, 0.012)
			var len := rng.randf_range(0.18, 0.3)
			var x0: float = s * (0.31 - absf(z) * 0.25)
			body(ua)
			tube("ghillie" if k % 2 == 0 else "cover",
				[Vector3(x0, 1.45, z), Vector3(s * 0.3, 1.4 - len * 0.35, z * 1.05), Vector3(s * (0.295 + rng.randf_range(0.0, 0.03)), 1.45 - len, z * 1.1)],
				[Vector2(0.03, 0.005), Vector2(0.028, 0.005), Vector2(0.021, 0.004)], Vector3(s, 0.0, 0.0),
				[{CHEST: 0.4, ua: 0.6}, {ua: 1.0}, {ua: 1.0}], 4.0, false, false, 6, 2)
	body(CHEST)

static func _prof(tab: Array, y: float) -> float:
	for i in tab.size() - 1:
		var a: Array = tab[i]
		var b: Array = tab[i + 1]
		if y >= float(b[0]):
			return lerpf(float(b[1]), float(a[1]), (y - float(b[0])) / (float(a[0]) - float(b[0])))
	return float((tab[tab.size() - 1] as Array)[1])

# One strip of the mantle at angle `a` round him, from height `top` to `foot`,
# laid on the mantle's shape (squared off a little, so the diagonals stand out)
# and splaying at its foot; weighted down the spine and, below the hip, out
# onto the thigh on its side, so a stride carries it.
func _ghillie_strip(slot: String, a: float, top: float, foot: float, rng: RandomNumberGenerator) -> void:
	var sa := sin(a)
	var ca := cos(a)
	var qs := signf(sa) * pow(absf(sa), 0.8)
	var qc := signf(ca) * pow(absf(ca), 0.8)
	var th: int = THIGH_R if sa >= 0.0 else THIGH_L
	var side := clampf(absf(sa) * 2.2, 0.0, 1.0)
	var pts: Array = []
	var rads: Array = []
	var wts: Array = []
	var n := 5
	var splay := rng.randf_range(0.02, 0.06)
	var drift := rng.randf_range(-0.035, 0.035)
	var wide := rng.randf_range(0.026, 0.04)
	for k in n:
		var t := float(k) / float(n - 1)
		var y := lerpf(top, foot, t)
		var out := 0.012 + splay * t * t
		var zr := _prof(MANTLE_BACK if ca >= 0.0 else MANTLE_FRONT, y)
		var p := Vector3(qs * (_prof(MANTLE_X, y) + out) + drift * t * t * absf(ca), y, qc * (zr + out) + drift * t * t * sa)
		pts.append(p)
		rads.append(Vector2(wide * lerpf(1.0, 0.7, t), 0.005))
		var w := {}
		if y > 1.22:
			w = {CHEST: 1.0}
		elif y > 1.05:
			w = {CHEST: 0.55, SPINE: 0.45}
		elif y > 0.9:
			w = {SPINE: 0.35, PELVIS: 0.65}
		else:
			var g := clampf((0.9 - y) / 0.35, 0.0, 1.0) * side
			w = {PELVIS: 1.0 - g * 0.6, th: g * 0.6} if g > 0.0 else {PELVIS: 1.0}
		wts.append(w)
	body(CHEST)
	tube(slot, pts, rads, Vector3(qs, 0.0, qc).normalized(), wts, 4.0, false, false, 6, 2)

# --------------------------------------------------------------- runner ----
# The runner's own kit: a breacher's (2026-11-21, asked for: the runners looked
# "way too medieval and not modern enough"; make them "fit the soldiers in
# tactical gear look that the others do, even with distinctiveness within that
# subset". The day before they had been given a leather harness crossed over
# the chest, a scabbard, an orange sash, linen wraps, a pauldron, a hood with
# the face wound in cloth, and a machete). He runs light: no pack, no
# magazines, no shoulder plates (_torso and _arms leave them off). A slick
# plate carrier cut short over his ribs, black like his helmet and pads, over grey fatigues
# (bot.gd); on it two flashbangs, an empty knife sheath across his chest, and
# his radio. The runners' orange (slot "sash": what flashes and greys with
# him, and glows a little like reflective tape, bot.gd _plate_mat) is his ID:
# a strip across his chest with the Redoubt wolf, a panel on his
# back, tape round both arms, both thighs and his helmet. His head is
# headgear 10 (_head), a high-cut helmet with a raised night sight and jaw guard.
func _runner_kit() -> void:
	var C := {CHEST: 1.0}
	body(CHEST)
	# the carrier: short, close, its cummerbund round the ribs
	tube("gear", [Vector3(0.0, 1.16, -0.008), Vector3(0.0, 1.22, -0.012), Vector3(0.0, 1.32, -0.015), Vector3(0.0, 1.42, -0.008),
			Vector3(0.0, 1.465, -0.004)],
		[Vector2(0.19, 0.132), Vector2(0.2, 0.138), Vector2(0.213, 0.143), Vector2(0.211, 0.137), Vector2(0.193, 0.124)],
		Vector3.FORWARD, [{SPINE: 0.5, CHEST: 0.5}, {SPINE: 0.3, CHEST: 0.7}, C, C, C], 3.6, false, false, 18)
	rbox("gear", Vector3(0.27, 0.24, 0.026), Vector3(0.0, 1.335, -0.151), Vector3(-2, 0, 0), 7.0, C)        # front plate
	rbox("gear", Vector3(0.27, 0.25, 0.026), Vector3(0.0, 1.335, 0.151), Vector3(2, 0, 0), 7.0, C)          # back plate
	for sx in [1.0, -1.0]:
		rbox("gear", Vector3(0.07, 0.028, 0.27), Vector3(sx * 0.12, 1.475, -0.004), Vector3(0, 0, -sx * 8), 5.0, C)   # shoulder straps
		rbox("metal", Vector3(0.03, 0.02, 0.012), Vector3(sx * 0.12, 1.45, -0.137), Vector3.ZERO, 6.0, C)            # their buckles
	rbox("sash", Vector3(0.24, 0.06, 0.008), Vector3(0.0, 1.42, -0.17), Vector3(-2, 0, 0), 6.0, C)
	Line.stamp(self, Vector3(0, 1.42, -0.176), Vector3.FORWARD, 0.042, C)
	rbox("sash", Vector3(0.19, 0.11, 0.008), Vector3(0.0, 1.38, 0.168), Vector3(2, 0, 0), 6.0, C)
	rbox("web", Vector3(0.2, 0.075, 0.04), Vector3(0.0, 1.265, 0.182), Vector3(2, 0, 0), 5.0, C)          # a flat pouch under it
	# his radio, low on the back plate's left edge (the headset's), a stub of an antenna
	rbox("web", Vector3(0.05, 0.11, 0.06), Vector3(-0.15, 1.31, 0.18), Vector3(2, 0, 0), 5.0, C)
	cyl("rubber", 0.006, 0.004, 0.16, Vector3(-0.15, 1.445, 0.188), Vector3(-6, 0, 0), C, 6)
	# two flashbangs low on the plate, each standing in its open pouch, spoon and ring
	for fx in [0.03, 0.088]:
		rbox("web", Vector3(0.05, 0.07, 0.036), Vector3(fx, 1.255, -0.18), Vector3(-2, 0, 0), 5.0, C)
		cyl("gun", 0.019, 0.019, 0.1, Vector3(fx, 1.285, -0.186), Vector3(-2, 0, 0), C, 14)
		_binding("web", [Vector3(fx - 0.024, 1.266, -0.176), Vector3(fx - 0.022, 1.266, -0.2),
			Vector3(fx, 1.266, -0.21), Vector3(fx + 0.022, 1.266, -0.2), Vector3(fx + 0.024, 1.266, -0.176)],
			0.033, Vector3.FORWARD, C, 0.003)
		cyl("metal", 0.0195, 0.0195, 0.016, Vector3(fx, 1.341, -0.186), Vector3(-2, 0, 0), C, 10)
		rbox("metal", Vector3(0.008, 0.07, 0.006), Vector3(fx + 0.019, 1.31, -0.198), Vector3(-2, 0, -4), 6.0, C)
		band("metal", Vector3(fx - 0.012, 1.358, -0.194), Vector3(1, 0, 0), Vector2(0.01, 0.01), 0.003, Vector3.UP, C)
	# the knife's sheath across his chest, mouth down, empty: the knife is in his hand
	rbox("gun", Vector3(0.046, 0.21, 0.02), Vector3(-0.075, 1.31, -0.176), Vector3(-2, 0, -14), 5.0, C)
	rbox("gun", Vector3(0.056, 0.04, 0.028), Vector3(-0.1, 1.215, -0.178), Vector3(-2, 0, -14), 4.0, C)   # its mouth
	for k in 2:
		ball("metal", 0.006, Vector3(-0.06 - 0.02 * float(k), 1.37 - 0.08 * float(k), -0.188), C)          # its rivets
	# the tape: one band round each upper arm over the sleeve and one round the
	# middle of each thigh over the trouser (how a side is marked in a training
	# fight; two of each, wide and glowing, until 2026-11-21: asked for, they read
	# as goofy). (_legs leaves his cargo pockets and leg pouch off: the tape went
	# through them.)
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		var th: int = THIGH_R if s > 0.0 else THIGH_L
		var x: float = 0.195 * s
		body(ua)
		band("sash", Vector3(x * 1.008, 1.375, 0.001), Vector3.UP, Vector2(0.069, 0.067), 0.04, Vector3.FORWARD, {ua: 1.0})
		body(th)
		band("sash", Vector3(0.095 * s * 1.052, 0.775, 0.002), Vector3.UP, Vector2(0.098, 0.104), 0.04, Vector3.FORWARD, {th: 1.0})
	body(CHEST)

# ---------------------------------------------------------------- brute ----
# A man built out to carry the Maul, on his own frame (offsets("brute")): an
# iron cuirass over a chest a fifth broader and deeper, hooped lames over the
# belly, a yoke across the shoulders and a collar he sinks his head into;
# domed pauldrons sat down on the yoke, vambraces and a bigger fist; heavy
# thighs under tassets, greaves and slab boots. A bandolier of shells across
# the plate and a rack of them on his back, their noses burning: the heavy who
# shells you, read at thirty metres even with the Maul across his chest.

# `elite`: the elite brute (bot.gd EBRUTE_*), the first rank's heavy: his
# bandolier gives way to the rank's double chevron on the breastplate in bone
# white (slot "mark"), another on the shell case on his back, and a plackart
# over the belly lames.
func _brute_torso(elite := false, drum := false) -> void:
	var P := {PELVIS: 1.0}
	var SP := {SPINE: 1.0}
	var C := {CHEST: 1.0}
	body(PELVIS)
	tube("cloth", [Vector3(0.0, 0.865, 0.012), Vector3(0.0, 0.92, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.08, 0.0),
			Vector3(0.0, 1.16, -0.004), Vector3(0.0, 1.24, -0.008), Vector3(0.0, 1.32, -0.012), Vector3(0.0, 1.40, -0.006),
			Vector3(0.0, 1.46, 0.0), Vector3(0.0, 1.515, 0.006)],
		[Vector2(0.1, 0.08), Vector2(0.205, 0.13), Vector2(0.205, 0.135), Vector2(0.195, 0.135), Vector2(0.205, 0.14),
			Vector2(0.222, 0.148), Vector2(0.235, 0.155), Vector2(0.24, 0.15), Vector2(0.225, 0.135), Vector2(0.14, 0.1)],
		Vector3.FORWARD, [P, P, P, {PELVIS: 0.5, SPINE: 0.5}, SP, {SPINE: 0.5, CHEST: 0.5}, C, C, C, C], 2.3, true, true, 16)
	band("strap", Vector3(0.0, 0.975, 0.0), Vector3.UP, Vector2(0.214, 0.146), 0.06, Vector3.FORWARD, P, 2.4)   # belt
	rbox("metal", Vector3(0.09, 0.055, 0.018), Vector3(0.0, 0.975, -0.15), Vector3.ZERO, 6.0, P)                 # buckle
	# three hooped lames over the belly, each lapping the one below
	for i in 3:
		band("gear", Vector3(0.0, 1.035 + 0.05 * i, -0.004), Vector3.UP, Vector2(0.21 + 0.005 * i, 0.146 + 0.0045 * i), 0.056,
			Vector3.FORWARD, [{PELVIS: 0.4, SPINE: 0.6}, SP, SP][i], 3.0)
	body(CHEST)
	# the cuirass (its lip laps the top lame), the breast and back plates
	tube("gear", [Vector3(0.0, 1.16, -0.01), Vector3(0.0, 1.24, -0.016), Vector3(0.0, 1.32, -0.02), Vector3(0.0, 1.42, -0.012), Vector3(0.0, 1.475, -0.004)],
		[Vector2(0.226, 0.16), Vector2(0.24, 0.168), Vector2(0.252, 0.178), Vector2(0.248, 0.17), Vector2(0.225, 0.152)],
		Vector3.FORWARD, [SP, {SPINE: 0.5, CHEST: 0.5}, C, C, C], 3.8, false, false, 20)
	rbox("gear", Vector3(0.38, 0.30, 0.04), Vector3(0.0, 1.33, -0.19), Vector3(-3, 0, 0), 7.0, C)     # breastplate (face at z -0.21)
	rbox("gear", Vector3(0.40, 0.32, 0.05), Vector3(0.0, 1.32, 0.168), Vector3(3, 0, 0), 7.0, C)      # backplate
	rbox("gear", Vector3(0.44, 0.07, 0.30), Vector3(0.0, 1.48, -0.002), Vector3.ZERO, 3.2, C)         # the yoke over his traps
	# the collar: high at the nape and the sides, low in front of the chin
	rbox("gear", Vector3(0.26, 0.13, 0.06), Vector3(0.0, 1.55, 0.09), Vector3(-14, 0, 0), 5.0, C)
	for s in [1.0, -1.0]:
		rbox("gear", Vector3(0.06, 0.11, 0.17), Vector3(s * 0.118, 1.52, 0.025), Vector3(0, 0, s * 12), 5.0, C)
	rbox("gear", Vector3(0.2, 0.06, 0.05), Vector3(0.0, 1.495, -0.1), Vector3(14, 0, 0), 5.0, C)
	if elite:
		rbox("gear", Vector3(0.3, 0.17, 0.035), Vector3(0.0, 1.09, -0.172), Vector3(-6, 0, 0), 4.0, SP)           # the plackart
		for row in 2:
			for sx in [1.0, -1.0]:
				rbox("mark", Vector3(0.14, 0.03, 0.012), Vector3(sx * 0.068, 1.372 - 0.056 * float(row), -0.214), Vector3(-3, 0, sx * 28), 6.0, C)   # a bar of the chevron
				rbox("mark", Vector3(0.12, 0.026, 0.012), Vector3(sx * 0.058, 1.33 - 0.05 * float(row), 0.322), Vector3(5, 0, sx * 28), 6.0, C)     # ...and of the one on his back
	# a bandolier, left shoulder to right hip, four shells on it noses-up and burning
	if not elite:
		strap("strap", [Vector3(-0.17, 1.52, -0.05), Vector3(-0.12, 1.44, -0.222), Vector3(0.02, 1.27, -0.224), Vector3(0.15, 1.12, -0.172)],
			0.03, 0.006, Vector3.FORWARD, C)
		for i in 4:
			var p := Vector3(-0.09, 1.40, -0.236).lerp(Vector3(0.10, 1.18, -0.232), float(i) / 3.0)
			cyl("metal", 0.02, 0.02, 0.075, p, Vector3(0, 0, -49), C, 8)
			ball("ember", 0.018, p + Vector3(0.755, 0.656, 0.0) * 0.045, C)
	if drum:
		_brute_drum()
		return
	# the shell case on his back, four more standing in it
	rbox("gear", Vector3(0.34, 0.30, 0.15), Vector3(0.0, 1.28, 0.245), Vector3(5, 0, 0), 5.0, C)
	for i in 4:
		var sx := -0.12 + 0.08 * float(i)
		cyl("metal", 0.026, 0.026, 0.12, Vector3(sx, 1.46, 0.25), Vector3(5, 0, 0), C, 8)
		ball("ember", 0.024, Vector3(sx, 1.525, 0.255), C)

# `elite`: a second plate over each pauldron, flared, its outer edge in bone,
# and a guard standing up off it beside his neck.
func _brute_arms(elite := false) -> void:
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		var fa := ua + 1
		var x: float = BRUTE_SHOULDER * s
		var ey: float = (rest[fa] as Vector3).y          # the elbow, 1.15
		var wy: float = (rest[ua + 2] as Vector3).y      # the wrist, 0.87
		var U := {ua: 1.0}
		var F := {fa: 1.0}
		body(ua)
		tube("cloth", [Vector3(x, 1.466, 0.0), Vector3(x * 1.02, 1.438, 0.0), Vector3(x * 1.02, 1.36, 0.004), Vector3(x, 1.24, 0.008),
				Vector3(x, ey + 0.03, 0.012), Vector3(x, ey, 0.012), Vector3(x, ey - 0.03, 0.01), Vector3(x, 1.03, 0.004), Vector3(x, wy + 0.055, 0.0)],
			[Vector2(0.053, 0.052), Vector2(0.093, 0.09), Vector2(0.088, 0.085), Vector2(0.08, 0.077), Vector2(0.074, 0.072),
				Vector2(0.073, 0.071), Vector2(0.074, 0.071), Vector2(0.07, 0.066), Vector2(0.06, 0.056)],
			Vector3.FORWARD, [U, U, U, U, {ua: 0.85, fa: 0.15}, {ua: 0.5, fa: 0.5}, {ua: 0.15, fa: 0.85}, F, F], 2.1, true, false)
		# the pauldron, part-held by the chest so it stays on the shoulder as the arm comes up
		var PW := {ua: 0.85, CHEST: 0.15}
		rbox("gear", Vector3(0.27, 0.207, 0.292), Vector3(s * 0.258, 1.471, 0.0), Vector3(0, 0, -s * 16), 2.6, PW, true)   # the dome
		rbox("metal", Vector3(0.24, 0.018, 0.27), Vector3(s * 0.262, 1.471, 0.0), Vector3(0, 0, -s * 16), 6.0, PW)       # its brass lip
		if elite:
			rbox("gear", Vector3(0.3, 0.05, 0.32), Vector3(s * 0.29, 1.578, 0.0), Vector3(0, 0, -s * 20), 3.0, PW)        # the spaulder
			rbox("mark", Vector3(0.024, 0.032, 0.31), Vector3(s * 0.428, 1.528, 0.0), Vector3(0, 0, -s * 20), 6.0, PW)   # its edge, in bone
			rbox("gear", Vector3(0.026, 0.1, 0.25), Vector3(s * 0.172, 1.62, 0.0), Vector3(0, 0, -s * 8), 4.0, PW)        # the guard by his neck
		band("gear", Vector3(x * 1.04, 1.40, 0.0), Vector3(s * 0.25, 1.0, 0.0), Vector2(0.112, 0.118), 0.055, Vector3.FORWARD, U, 2.6)   # its lames
		band("gear", Vector3(x * 1.03, 1.345, 0.002), Vector3(s * 0.15, 1.0, 0.0), Vector2(0.104, 0.11), 0.05, Vector3.FORWARD, U, 2.6)
		rbox("gear", Vector3(0.11, 0.11, 0.08), Vector3(x, ey, 0.062), Vector3.ZERO, 2.6, {ua: 0.5, fa: 0.5})            # elbow cop
		tube("gear", [Vector3(x, ey - 0.05, 0.008), Vector3(x, 1.02, 0.004), Vector3(x, wy + 0.05, 0.0)],
			[Vector2(0.088, 0.085), Vector2(0.084, 0.081), Vector2(0.072, 0.069)], Vector3.FORWARD, [F, F, F], 3.0, true, true, 14, 1)   # vambrace
		_glove(s, x, wy, 1.2)

func _brute_legs() -> void:
	for s in [1.0, -1.0]:
		var th: int = THIGH_R if s > 0.0 else THIGH_L
		var sh := th + 1
		var ft := th + 2
		var x: float = BRUTE_HIP * s
		var T := {th: 1.0}
		var S := {sh: 1.0}
		var F := {ft: 1.0}
		body(th)
		# the trouser leg as a man's, a third thicker
		tube("cloth", [Vector3(x * 0.85, 1.01, 0.0), Vector3(x * 1.05, 0.91, 0.006), Vector3(x * 1.06, 0.78, 0.0),
				Vector3(x, 0.65, -0.006), Vector3(x, 0.565, -0.006), Vector3(x, 0.51, -0.01),
				Vector3(x, 0.455, 0.0), Vector3(x, 0.37, 0.014), Vector3(x, 0.28, 0.01), Vector3(x, 0.19, 0.0)],
			[Vector2(0.115, 0.12), Vector2(0.128, 0.134), Vector2(0.12, 0.126), Vector2(0.104, 0.11),
				Vector2(0.09, 0.097), Vector2(0.087, 0.095), Vector2(0.085, 0.092), Vector2(0.086, 0.095),
				Vector2(0.08, 0.086), Vector2(0.076, 0.081)],
			Vector3.FORWARD, [T, T, T, T, {th: 0.8, sh: 0.2}, {th: 0.5, sh: 0.5}, {th: 0.2, sh: 0.8}, S, S, S], 2.2, true, false)
		# a tasset hung off the belt (all on the thigh: a blend would shear the plate as he falls), a plate down the thigh
		rbox("gear", Vector3(0.17, 0.18, 0.035), Vector3(s * 0.118, 0.88, -0.155), Vector3(10, -s * 25, 0), 5.0, T)
		rbox("gear", Vector3(0.15, 0.20, 0.045), Vector3(x + s * 0.01, 0.72, -0.12), Vector3(-3, -s * 12, 0), 4.0, T)
		body(sh)
		# knee cop, greave, its strap
		rbox("gear", Vector3(0.13, 0.14, 0.07), Vector3(x, 0.515, -0.095), Vector3(-6, 0, 0), 2.8, S)
		ball("metal", 0.012, Vector3(x, 0.515, -0.132), S)
		rbox("gear", Vector3(0.12, 0.27, 0.05), Vector3(x, 0.36, -0.082), Vector3(-4, 0, 0), 3.4, S)
		band("strap", Vector3(x, 0.30, 0.004), Vector3.UP, Vector2(0.084, 0.09), 0.02, Vector3.FORWARD, S)
		# the boot: a thick shaft, a broad foot under an iron toe cap, a slab sole
		tube("glove", [Vector3(x, 0.255, 0.002), Vector3(x, 0.17, 0.004), Vector3(x, 0.10, 0.006), Vector3(x, 0.06, 0.012)],
			[Vector2(0.088, 0.094), Vector2(0.086, 0.092), Vector2(0.085, 0.1), Vector2(0.088, 0.106)],
			Vector3.FORWARD, [{sh: 0.85, ft: 0.15}, {sh: 0.4, ft: 0.6}, F, F], 2.4, false, false)
		body(ft)
		rbox("glove", Vector3(0.15, 0.11, 0.33), Vector3(x, 0.07, -0.06), Vector3.ZERO, 3.2, F)
		rbox("gear", Vector3(0.14, 0.085, 0.11), Vector3(x, 0.07, -0.185), Vector3(-8, 0, 0), 3.0, F)      # toe cap
		rbox("rubber", Vector3(0.162, 0.045, 0.35), Vector3(x, 0.0225, -0.06), Vector3.ZERO, 6.0, F)     # slab sole

# The brute's head (headgear 4): a bull neck, and an iron helm set low and
# forward into his collar, its faceplate showing nothing of him but one
# burning slit (it reads at thirty metres where two eye dots did not).
# `elite` (headgear 12, the elite brute's): the slit is a chevron, lit, under a
# heavier brow, and a stripe of bone runs over the crown for the crest.
func _brute_head(elite := false) -> void:
	var HD := {HEAD: 1.0}
	body(NECK)
	tube("skin", [Vector3(0.0, 1.46, 0.012), Vector3(0.0, 1.52, 0.01), Vector3(0.0, 1.565, 0.0), Vector3(0.0, 1.60, -0.012)],
		[Vector2(0.095, 0.088), Vector2(0.088, 0.084), Vector2(0.082, 0.08), Vector2(0.075, 0.075)],
		Vector3.FORWARD, [{CHEST: 0.5, NECK: 0.5}, {NECK: 1.0}, {NECK: 0.5, HEAD: 0.5}, HD], 2.0, false, false, 12)
	body(HEAD)
	frame = Transform3D(Basis.from_euler(Vector3(0.06, 0.0, 0.0)), Vector3(0.0, 1.665, -0.022))
	rbox("helm", Vector3(0.27, 0.27, 0.30), Vector3.ZERO, Vector3.ZERO, 2.4, HD, true, 16, 7)                 # the dome
	tube("helm", [Vector3(0.0, -0.095, 0.012), Vector3(0.0, 0.004, 0.0)], [Vector2(0.13, 0.142), Vector2(0.135, 0.15)],
		Vector3.FORWARD, [HD, HD], 2.4, false, false, 20, 1)                                                 # skirt: ears, nape
	rbox("dark", Vector3(0.24, 0.02, 0.26), Vector3(0.0, -0.09, 0.006), Vector3.ZERO, 3.0, HD)               # the shadow inside it
	rbox("helm", Vector3(0.2, 0.16, 0.045), Vector3(0.0, -0.045, -0.15), Vector3(-8, 0, 0), 6.0, HD)         # faceplate
	if elite:
		rbox("helm", Vector3(0.26, 0.045, 0.08), Vector3(0.0, 0.004, -0.152), Vector3(-6, 0, 0), 5.0, HD)       # the heavier brow
		for ex in [1.0, -1.0]:
			rbox("dark", Vector3(0.088, 0.026, 0.02), Vector3(ex * 0.043, -0.032, -0.172), Vector3(-8, 0, ex * 20), 6.0, HD)    # a slit of the chevron...
			rbox("ember", Vector3(0.08, 0.016, 0.012), Vector3(ex * 0.043, -0.032, -0.18), Vector3(-8, 0, ex * 20), 6.0, HD)    # ...his eyes burning in it
		rbox("mark", Vector3(0.03, 0.03, 0.29), Vector3(0.0, 0.13, 0.0), Vector3.ZERO, 6.0, HD)                 # the stripe over the crown
	else:
		rbox("helm", Vector3(0.25, 0.035, 0.07), Vector3(0.0, 0.006, -0.15), Vector3(-6, 0, 0), 5.0, HD)         # the brow over the slit
		rbox("dark", Vector3(0.15, 0.024, 0.02), Vector3(0.0, -0.022, -0.172), Vector3(-8, 0, 0), 6.0, HD)       # the slit...
		rbox("ember", Vector3(0.14, 0.016, 0.012), Vector3(0.0, -0.022, -0.18), Vector3(-8, 0, 0), 6.0, HD)      # ...his eyes burning in it
		rbox("metal", Vector3(0.026, 0.03, 0.16), Vector3(0.0, 0.128, 0.0), Vector3.ZERO, 6.0, HD)               # crest ridge
	for ex in [1.0, -1.0]:
		ball("metal", 0.011, Vector3(ex * 0.07, -0.095, -0.165), HD)                                          # rivets
	body(HEAD)

# The brute's second head (headgear 13, 2026-12-08, asked for: model variants
# for the brutes): his bull neck under a rubber gas hood, two round eyepieces
# with his embers burning in them, a filter can on the snout and a steel pot
# on top with a deep brim. Two lit eyes read where the iron helm's one slit does.
func _brute_gas_head() -> void:
	var HD := {HEAD: 1.0}
	body(NECK)
	tube("rubber", [Vector3(0.0, 1.46, 0.012), Vector3(0.0, 1.52, 0.01), Vector3(0.0, 1.565, 0.0), Vector3(0.0, 1.60, -0.012)],
		[Vector2(0.097, 0.09), Vector2(0.09, 0.086), Vector2(0.085, 0.083), Vector2(0.08, 0.08)],
		Vector3.FORWARD, [{CHEST: 0.5, NECK: 0.5}, {NECK: 1.0}, {NECK: 0.5, HEAD: 0.5}, HD], 2.0, false, false, 12)
	body(HEAD)
	frame = Transform3D(Basis.from_euler(Vector3(0.06, 0.0, 0.0)), Vector3(0.0, 1.665, -0.022))
	rbox("rubber", Vector3(0.23, 0.26, 0.26), Vector3(0.0, -0.01, 0.0), Vector3.ZERO, 2.4, HD, false, 16, 10)   # the hood
	rbox("rubber", Vector3(0.18, 0.15, 0.08), Vector3(0.0, -0.04, -0.11), Vector3(-6, 0, 0), 3.0, HD)          # the face piece
	for ex in [1.0, -1.0]:
		var at := Vector3(ex * 0.05, 0.0, -0.148)
		var rot := Vector3(90, ex * -14, 0)
		cyl("metal", 0.036, 0.036, 0.026, at, rot, HD, 16)
		cyl("lens", 0.029, 0.029, 0.03, at, rot, HD, 16)
		rbox("ember", Vector3(0.036, 0.008, 0.004), at + Vector3(ex * 0.004, 0.006, -0.016), Vector3(0, ex * -14, 0), 2.4, HD)
	cyl("gun", 0.05, 0.055, 0.1, Vector3(0.0, -0.1, -0.17), Vector3(62, 0, 0), HD, 14)                         # the filter can
	cyl("metal", 0.052, 0.052, 0.014, Vector3(0.0, -0.125, -0.214), Vector3(62, 0, 0), HD, 14)                 # its ring
	cyl("dark", 0.036, 0.036, 0.004, Vector3(0.0, -0.13, -0.223), Vector3(62, 0, 0), HD, 12)                   # its mouth
	rbox("helm", Vector3(0.262, 0.19, 0.282), Vector3(0.0, 0.035, 0.006), Vector3.ZERO, 2.3, HD, true, 16, 7)    # the pot, down on the hood
	tube("helm", [Vector3(0.0, 0.022, 0.006), Vector3(0.0, 0.04, 0.006)], [Vector2(0.172, 0.186), Vector2(0.14, 0.153)],
		Vector3.FORWARD, [HD, HD], 2.3, false, false, 22, 1)                                                   # its brim
	rbox("dark", Vector3(0.33, 0.012, 0.36), Vector3(0.0, 0.026, 0.006), Vector3.ZERO, 2.3, HD)            # the shadow under it
	tube("strap", [Vector3(0.0, 0.04, 0.006), Vector3(0.0, 0.06, 0.006)], [Vector2(0.134, 0.147), Vector2(0.131, 0.144)],
		Vector3.FORWARD, [HD, HD], 2.3, false, false, 22, 1)                                                   # its band
	for ex in [1.0, -1.0]:
		strap("strap", [Vector3(ex * 0.12, 0.06, 0.0), Vector3(ex * 0.118, -0.05, -0.02), Vector3(ex * 0.08, -0.13, -0.08)], 0.012, 0.003, Vector3.RIGHT * ex, HD)
	body(HEAD)

# His third kit's load (look "kit" 2): the shell case gives way to an ammunition
# drum on a frame across his back, banded in brass, its window lit by what
# burns inside, two straps over his shoulders.
func _brute_drum() -> void:
	var C := {CHEST: 1.0}
	cyl("gear", 0.2, 0.2, 0.34, Vector3(0.0, 1.3, 0.39), Vector3(0, 0, 90), C, 22)                        # the drum
	for sx in [1.0, -1.0]:
		cyl("metal", 0.205, 0.205, 0.025, Vector3(sx * 0.15, 1.3, 0.39), Vector3(0, 0, 90), C, 22)          # its bands
		cyl("gear", 0.05, 0.05, 0.03, Vector3(sx * 0.18, 1.3, 0.39), Vector3(0, 0, 90), C, 12)              # the hub
		rbox("metal", Vector3(0.03, 0.34, 0.03), Vector3(sx * 0.13, 1.3, 0.2), Vector3(4, 0, 0), 6.0, C)     # the frame's upright
		rbox("strap", Vector3(0.05, 0.03, 0.3), Vector3(sx * 0.15, 1.52, 0.02), Vector3(0, 0, -sx * 10), 5.0, C)   # a strap over the shoulder
	rbox("gear", Vector3(0.3, 0.05, 0.12), Vector3(0.0, 1.08, 0.33), Vector3.ZERO, 4.0, C)                # the shelf it sits on
	rbox("dark", Vector3(0.12, 0.05, 0.02), Vector3(0.0, 1.47, 0.53), Vector3(-30, 0, 0), 6.0, C)          # the window...
	rbox("ember", Vector3(0.1, 0.03, 0.012), Vector3(0.0, 1.472, 0.536), Vector3(-30, 0, 0), 6.0, C)       # ...lit
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.3
		ball("metal", 0.011, Vector3(0.0, 1.3 + sin(a) * 0.2, 0.39 + cos(a) * 0.2), C)                       # rivets round its middle

# -------------------------------------------------------------- daybreak ----
# DAYBREAK, you (2026-11-21, asked for: "all grey-black armor, covering him
# head to toe, the only distinction being a single line break that goes around
# the front and sides of his helmet at the eyeline and has bright, white light
# glowing from within"; the helmet "should cover any and all distinguishing
# facial features"). Built for the story's scenes and whatever else wants him
# (scripts/daybreak.gd puts him together), on a man's frame and rig, at a man's
# height (the garrison is built the same and scaled up a fifth: you are not).
# A black undersuit (slot "suit") with grey-black plate over every part of it
# (slot "plate"): sabatons, greaves, knee cops, thigh plates, faulds and tassets
# off the belt, three lames over the belly, a cuirass with a keel down its front,
# a gorget, pauldrons with a lame each, rerebraces, elbow cops, vambraces,
# gauntlets ("glove", their knuckle guards "gear"). Only Daybreak's own
# cuirass bears Jubilee's stamp. His head is _daybreak_head.

func _daybreak_body(subop: bool) -> void:
	daybreak_legs()
	_daybreak_torso(subop)

# Shared with the first-person body. Stop at the hips so the camera
# never sees the inside of a helmet, shoulders or a second set of arms.
func daybreak_legs() -> void:
	for s in [1.0, -1.0]:
		var th: int = THIGH_R if s > 0.0 else THIGH_L
		var sh: int = SHIN_R if s > 0.0 else SHIN_L
		var ft: int = FOOT_R if s > 0.0 else FOOT_L
		var x: float = 0.095 * s
		var T := {th: 1.0}
		var S := {sh: 1.0}
		var F := {ft: 1.0}
		body(th)
		# the undersuit's leg, hip to boot, bending at the knee
		tube("suit", [Vector3(x * 0.9, 1.01, 0.0), Vector3(x * 1.05, 0.91, 0.006), Vector3(x * 1.06, 0.78, 0.0),
				Vector3(x, 0.65, -0.006), Vector3(x, 0.565, -0.006), Vector3(x, 0.51, -0.01),
				Vector3(x, 0.455, 0.0), Vector3(x, 0.37, 0.014), Vector3(x, 0.28, 0.01), Vector3(x, 0.19, 0.0)],
			[Vector2(0.084, 0.088), Vector2(0.091, 0.097), Vector2(0.085, 0.09), Vector2(0.073, 0.079),
				Vector2(0.064, 0.07), Vector2(0.062, 0.068), Vector2(0.06, 0.066), Vector2(0.061, 0.068),
				Vector2(0.057, 0.061), Vector2(0.054, 0.058)],
			Vector3.FORWARD, [T, T, T, T, {th: 0.8, sh: 0.2}, {th: 0.5, sh: 0.5}, {th: 0.2, sh: 0.8}, S, S, S],
			2.2, true, false)
		# the thigh's plate, round it, and a raised plate down its front
		tube("plate", [Vector3(x * 1.05, 0.895, 0.004), Vector3(x * 1.06, 0.78, 0.0), Vector3(x * 1.01, 0.66, -0.006),
				Vector3(x, 0.6, -0.007)],
			[Vector2(0.098, 0.104), Vector2(0.092, 0.097), Vector2(0.08, 0.086), Vector2(0.074, 0.08)],
			Vector3.FORWARD, [T, T, T, T], 2.5, false, false, 16)
		rbox("plate", Vector3(0.1, 0.22, 0.03), Vector3(x * 1.03, 0.77, -0.086), Vector3(-4, 0, 0), 4.0, T)
		# the knee cop, its wings, the greave down the shin
		body(sh)
		rbox("plate", Vector3(0.11, 0.12, 0.05), Vector3(x, 0.517, -0.074), Vector3(-6, 0, 0), 2.8, S)
		for w in [1.0, -1.0]:
			rbox("plate", Vector3(0.022, 0.08, 0.07), Vector3(x + w * 0.062, 0.515, -0.03), Vector3(0, 0, w * 6), 3.0, S)
		tube("plate", [Vector3(x, 0.47, 0.0), Vector3(x, 0.37, 0.012), Vector3(x, 0.26, 0.008)],
			[Vector2(0.07, 0.077), Vector2(0.072, 0.08), Vector2(0.064, 0.07)],
			Vector3.FORWARD, [S, S, S], 2.6, false, false, 16)
		rbox("plate", Vector3(0.05, 0.2, 0.02), Vector3(x, 0.37, -0.082), Vector3(-4, 0, 0), 4.0, S)        # its ridge
		# the sabaton: an armoured shaft over the ankle, a plated foot, the sole
		tube("boot", [Vector3(x, 0.255, 0.002), Vector3(x, 0.17, 0.004), Vector3(x, 0.10, 0.006), Vector3(x, 0.06, 0.012)],
			[Vector2(0.068, 0.073), Vector2(0.065, 0.07), Vector2(0.064, 0.076), Vector2(0.066, 0.082)],
			Vector3.FORWARD, [{sh: 0.85, ft: 0.15}, {sh: 0.4, ft: 0.6}, F, F], 2.4, false, false)
		body(ft)
		rbox("boot", Vector3(0.108, 0.085, 0.272), Vector3(x, 0.058, -0.052), Vector3.ZERO, 3.2, F)
		rbox("plate", Vector3(0.112, 0.05, 0.16), Vector3(x, 0.095, -0.09), Vector3(-12, 0, 0), 3.0, F)     # the instep's plate
		rbox("plate", Vector3(0.104, 0.07, 0.09), Vector3(x, 0.05, -0.155), Vector3(-6, 0, 0), 2.6, F)    # the toe cap
		rbox("rubber", Vector3(0.116, 0.03, 0.292), Vector3(x, 0.015, -0.055), Vector3.ZERO, 6.0, F)       # the sole

func _daybreak_torso(subop: bool) -> void:
	var P := {PELVIS: 1.0}
	var SP := {SPINE: 1.0}
	var C := {CHEST: 1.0}
	# the undersuit's body, pelvis to collar
	body(PELVIS)
	tube("suit", [Vector3(0.0, 0.865, 0.01), Vector3(0.0, 0.92, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.08, 0.0),
			Vector3(0.0, 1.16, -0.004), Vector3(0.0, 1.24, -0.008), Vector3(0.0, 1.32, -0.01), Vector3(0.0, 1.40, -0.004),
			Vector3(0.0, 1.46, 0.0), Vector3(0.0, 1.505, 0.004)],
		[Vector2(0.085, 0.07), Vector2(0.172, 0.106), Vector2(0.177, 0.11), Vector2(0.163, 0.105), Vector2(0.168, 0.11),
			Vector2(0.186, 0.12), Vector2(0.2, 0.125), Vector2(0.205, 0.12), Vector2(0.18, 0.105), Vector2(0.11, 0.08)],
		Vector3.FORWARD, [P, P, P, {PELVIS: 0.5, SPINE: 0.5}, SP, {SPINE: 0.5, CHEST: 0.5}, C, C, C, C], 2.3, true, true, 16)
	# the belt (the suit's own), a skirt of two lames under it, a tasset each side
	band("suit", Vector3(0.0, 0.975, 0.0), Vector3.UP, Vector2(0.186, 0.12), 0.05, Vector3.FORWARD, P, 2.4)
	band("plate", Vector3(0.0, 0.94, 0.0), Vector3.UP, Vector2(0.194, 0.128), 0.05, Vector3.FORWARD, P, 2.6)
	band("plate", Vector3(0.0, 0.898, 0.0), Vector3.UP, Vector2(0.2, 0.133), 0.044, Vector3.FORWARD, P, 2.6)
	for sx in [1.0, -1.0]:
		rbox("plate", Vector3(0.04, 0.14, 0.15), Vector3(sx * 0.186, 0.93, 0.0), Vector3(0, 0, sx * 6), 3.2, P)
	# three lames over the belly, each lapping the one under it
	for i in 3:
		band("plate", Vector3(0.0, 1.03 + 0.048 * float(i), -0.002), Vector3.UP, Vector2(0.176 + 0.004 * float(i), 0.116 + 0.003 * float(i)),
			0.052, Vector3.FORWARD, [{PELVIS: 0.4, SPINE: 0.6}, SP, SP][i], 3.0)
	# the cuirass round the chest, smooth, a keel down its front (plates laid on it
	# read as a face on his chest, or a pack on his back)
	body(CHEST)
	tube("plate" if subop else "cuirass", [Vector3(0.0, 1.16, -0.008), Vector3(0.0, 1.22, -0.012), Vector3(0.0, 1.32, -0.015), Vector3(0.0, 1.42, -0.008),
			Vector3(0.0, 1.468, -0.004)],
		[Vector2(0.19, 0.132), Vector2(0.2, 0.138), Vector2(0.213, 0.143), Vector2(0.211, 0.137), Vector2(0.193, 0.124)],
		Vector3.FORWARD, [{SPINE: 0.5, CHEST: 0.5}, {SPINE: 0.3, CHEST: 0.7}, C, C, C], 3.4, false, false, 18)
	rbox("plate", Vector3(0.024, 0.24, 0.026), Vector3(0.0, 1.33, -0.146), Vector3(-3, 0, 0), 3.0, C)       # the keel
	# the gorget, round the neck into the helmet
	tube("plate", [Vector3(0.0, 1.462, 0.004), Vector3(0.0, 1.512, 0.004), Vector3(0.0, 1.556, 0.006)],
		[Vector2(0.11, 0.104), Vector2(0.088, 0.086), Vector2(0.076, 0.076)],
		Vector3.FORWARD, [C, {CHEST: 0.7, NECK: 0.3}, {CHEST: 0.4, NECK: 0.6}], 2.3, false, false, 16)
	for s in [1.0, -1.0]:
		var ua: int = UARM_R if s > 0.0 else UARM_L
		var fa: int = FARM_R if s > 0.0 else FARM_L
		var x: float = 0.195 * s
		var U := {ua: 1.0}
		var Fa := {fa: 1.0}
		body(ua)
		tube("suit", [Vector3(x, 1.505, 0.0), Vector3(x * 1.01, 1.44, 0.0), Vector3(x * 1.01, 1.33, 0.004),
				Vector3(x, 1.225, 0.008), Vector3(x, 1.16, 0.012), Vector3(x, 1.10, 0.01), Vector3(x, 1.03, 0.004), Vector3(x, 0.955, 0.0)],
			[Vector2(0.056, 0.058), Vector2(0.066, 0.064), Vector2(0.057, 0.055), Vector2(0.05, 0.049),
				Vector2(0.049, 0.048), Vector2(0.051, 0.049), Vector2(0.047, 0.044), Vector2(0.041, 0.038)],
			Vector3.FORWARD, [U, U, U, {ua: 0.85, fa: 0.15}, {ua: 0.5, fa: 0.5}, {ua: 0.15, fa: 0.85}, Fa, Fa], 2.1, true, false)
		# the pauldron, part held by the chest so it rides the shoulder
		var PW := {ua: 0.7, CHEST: 0.3}
		rbox("plate", Vector3(0.17, 0.11, 0.19), Vector3(x + s * 0.016, 1.468, 0.0), Vector3(0, 0, -s * 18), 2.6, PW, true, 14, 6)
		# the rerebrace, the elbow cop, the vambrace
		tube("plate", [Vector3(x, 1.385, 0.002), Vector3(x, 1.3, 0.005), Vector3(x, 1.235, 0.008)],
			[Vector2(0.064, 0.062), Vector2(0.061, 0.059), Vector2(0.056, 0.055)], Vector3.FORWARD, [U, U, U], 2.5, false, false, 14)
		rbox("plate", Vector3(0.075, 0.085, 0.048), Vector3(x, 1.165, 0.055), Vector3.ZERO, 3.0, {ua: 0.5, fa: 0.5})
		body(fa)
		tube("plate", [Vector3(x, 1.105, 0.01), Vector3(x, 1.03, 0.004), Vector3(x, 0.968, 0.0)],
			[Vector2(0.058, 0.056), Vector2(0.054, 0.051), Vector2(0.048, 0.045)], Vector3.FORWARD, [Fa, Fa, Fa], 2.6, false, false, 14)
		_glove(s, x, 0.905)
	body(CHEST)

# His helmet (headgear 11): closed, smooth, no face to it at all; an egg of
# grey-black plate down to the jaw, and round its front and sides, at the
# eyes, a single break in it: a dark groove with white light in it.
const DB_EYE := 1.69                 # the line's height (his eyes')
const DB_HELM := [
	# [height, half width, half depth, the centre's z]: chin to crown
	[1.556, 0.072, 0.088, -0.02], [1.6, 0.098, 0.116, -0.012], [1.65, 0.11, 0.128, -0.004], [1.70, 0.114, 0.132, 0.002],
	[1.745, 0.111, 0.128, 0.004], [1.778, 0.099, 0.115, 0.005], [1.8, 0.077, 0.09, 0.006], [1.813, 0.046, 0.054, 0.006],
	[1.818, 0.012, 0.014, 0.006],
]
const DB_ROUND := 2.2                # (its section: rounder than a box, squarer than an ellipse)

func _daybreak_head() -> void:
	var HD := {HEAD: 1.0}
	body(NECK)
	tube("suit", [Vector3(0.0, 1.47, 0.008), Vector3(0.0, 1.53, 0.004), Vector3(0.0, 1.585, 0.008), Vector3(0.0, 1.625, 0.014)],
		[Vector2(0.064, 0.062), Vector2(0.058, 0.058), Vector2(0.054, 0.054), Vector2(0.05, 0.05)],
		Vector3.FORWARD, [{CHEST: 0.5, NECK: 0.5}, {NECK: 1.0}, {NECK: 0.5, HEAD: 0.5}, HD], 2.0, false, false, 12)
	body(HEAD)
	var pts := []
	var rads := []
	var wts := []
	for r: Array in DB_HELM:
		pts.append(Vector3(0.0, float(r[0]), float(r[3])))
		rads.append(Vector2(float(r[1]), float(r[2])))
		wts.append(HD)
	tube("plate", pts, rads, Vector3.FORWARD, wts, DB_ROUND, true, true, 24)
	# the line: round the front and sides on the helmet's own curve at the eyes,
	# a groove, and the light in it standing a little out of it
	var e := _db_helm_at(DB_EYE)
	var lip_hi := []
	var lip_lo := []
	var groove := []
	var light := []
	var gr := []
	var lr := []
	var lw := []
	for i in 27:
		var th := lerpf(-1.98, 1.98, float(i) / 26.0)      # (front 0; a little past each temple)
		var sx := signf(sin(th)) * pow(absf(sin(th)), 2.0 / DB_ROUND)
		var sz := signf(cos(th)) * pow(absf(cos(th)), 2.0 / DB_ROUND)
		var p := Vector3(sx * e.x, DB_EYE, e.w - sz * e.y)
		var out := Vector3(sx * e.x, 0.0, -sz * e.y).normalized()
		var e_hi := _db_helm_at(DB_EYE + 0.018)
		var e_lo := _db_helm_at(DB_EYE - 0.018)
		lip_hi.append(Vector3(sx * e_hi.x, DB_EYE + 0.018, e_hi.w - sz * e_hi.y) + out * 0.004)
		lip_lo.append(Vector3(sx * e_lo.x, DB_EYE - 0.018, e_lo.w - sz * e_lo.y) + out * 0.004)
		groove.append(p + out * 0.002)
		light.append(p + out * 0.006)
		gr.append(Vector2(0.006, 0.016))
		lr.append(Vector2(0.004, 0.0078))
		lw.append(HD)
	tube("dark", groove, gr, Vector3.UP, lw, 2.0, true, true, 8)
	tube("visor", light, lr, Vector3.UP, lw, 2.0, true, true, 8)
	# the shells' two edges either side of it, standing a little out over it, so it
	# reads as a break between them and the light as being in it
	var lipr := []
	for i in light.size():
		lipr.append(Vector2(0.005, 0.0045))
	tube("plate", lip_hi, lipr, Vector3.UP, lw, 2.0, true, true, 8)
	tube("plate", lip_lo, lipr, Vector3.UP, lw, 2.0, true, true, 8)

# The helmet's section at a height: (half width, half depth, -, centre z) in x, y, w.
func _db_helm_at(y: float) -> Vector4:
	for i in DB_HELM.size() - 1:
		var a: Array = DB_HELM[i]
		var b: Array = DB_HELM[i + 1]
		if y >= float(a[0]) and y <= float(b[0]):
			var k := (y - float(a[0])) / (float(b[0]) - float(a[0]))
			return Vector4(lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), 0.0, lerpf(a[3], b[3], k))
	return Vector4(0.118, 0.137, 0.0, 0.0)

# The line soldier. Skull and face are one surface. Each horizontal section
# gives height and half-width in mm, then depths from nose to nape. The dense
# centre lines carry the bridge, alae, philtrum, lip roll and chin break.
func _line_face(look: Dictionary) -> void:
	const X := [0, 7, 13, 19, 31, 45, 58, 70, 78, 80, 74, 60, 38, 0]
	const SECTIONS := [
		[1795, 28,  25, 25, 24, 23, 22, 19, 16, 12,  7, -5, -17, -26, -34, -39],
		[1752, 76,  88, 88, 87, 86, 83, 77, 67, 50, 25, -3, -39, -69, -88, -99],
		[1722, 83,  99, 99, 98, 97, 94, 88, 77, 56, 30,  0, -44, -76, -98, -108],
		[1707, 83, 105, 105, 104, 104, 103, 97, 81, 55, 31,  3, -43, -76, -98, -109],
		[1698, 82, 105, 102, 100, 100, 98, 92, 77, 52, 29,  1, -41, -74, -97, -106],
		[1688, 80, 108, 104, 95, 89, 86, 83, 73, 53, 29,  1, -40, -70, -91, -101],
		[1677, 80, 115, 109, 98, 95, 93, 88, 80, 61, 33,  0, -40, -69, -89, -97],
		[1667, 80, 122, 113, 101, 99, 98, 94, 85, 63, 35,  2, -38, -66, -83, -92],
		[1654, 78, 128, 123, 109, 102, 97, 91, 78, 57, 32,  4, -34, -60, -77, -85],
		[1648, 76, 125, 119, 116, 104, 96, 87, 72, 53, 31,  6, -30, -53, -69, -78],
		[1643, 75, 112, 110, 108, 103, 96, 84, 68, 51, 31,  7, -27, -47, -61, -71],
		[1632, 73, 106, 107, 105, 101, 94, 81, 65, 49, 31,  9, -18, -36, -48, -53],
		[1624, 72, 110, 110, 107, 102, 93, 80, 66, 49, 32, 11, -8, -21, -29, -35],
		[1619, 71, 107, 106, 104, 101, 94, 80, 66, 51, 34, 16, -2, -11, -20, -24],
		[1613, 70, 109, 109, 106, 102, 94, 81, 67, 52, 36, 21,  7, -4, -12, -16],
		[1605, 68, 102, 102, 101, 99, 94, 83, 69, 56, 40, 28, 14,  5, -2, -6],
		[1592, 60, 105, 105, 104, 102, 98, 88, 76, 65, 53, 39, 23, 14,  8,  5],
		[1578, 43, 102, 102, 101, 100, 97, 92, 85, 76, 66, 55, 43, 33, 27, 24],
		[1570, 30,  92, 92, 91, 90, 87, 84, 78, 72, 65, 58, 51, 45, 42, 40],
		[1569,  2,  68, 68, 68, 68, 68, 67, 67, 66, 66, 65, 65, 64, 64, 64]]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var half := X.size() - 1
	for row: Array in SECTIONS:
		for i in range(-half, half + 1):
			var k := absi(i)
			v.append(Vector3(-signi(i) * X[k] * row[1] / 80.0, row[0], -row[k + 2]) * 0.001)
			uv.append(Vector2(i * 0.021, (row[0] - 1600) * 0.001))
	_closed_rows("skin", v, uv, half * 2)
	var H := {HEAD: 1.0}
	var masked: bool = look.get("masked", false)
	var hg: int = look.get("headgear", 0)
	var wrapped: bool = look.get("scarf", false)
	for s: float in [-1.0, 1.0]:
		if hg == 6:
			tube("dark", [Vector3(0.012 * s, 1.685, -0.096), Vector3(0.024 * s, 1.687, -0.092),
					Vector3(0.04 * s, 1.689, -0.089), Vector3(0.058 * s, 1.692, -0.074)],
				[Vector2(0.002, 0.004), Vector2(0.010, 0.007), Vector2(0.011, 0.007), Vector2(0.003, 0.003)],
				Vector3.FORWARD, [H, H, H, H], 2.1, true, true, 8)
			rbox("ember", Vector3(0.018, 0.013, 0.009), Vector3(s * 0.033, 1.688, -0.098), Vector3(0, -s * 12, s * 10), 2.1, H, false, 12, 6) # The Mangler has its own wet, unlit eye material.
		elif hg != 8:
			Line.eye(self, s)
		tube("strap", [Vector3(s * 0.012, 1.702, -0.104), Vector3(s * 0.025, 1.705, -0.105),
				Vector3(s * 0.041, 1.707, -0.101), Vector3(s * 0.059, 1.704, -0.087)],
			[Vector2(0.001, 0.001), Vector2(0.0035, 0.002), Vector2(0.003, 0.002), Vector2(0.001, 0.001)],
			Vector3.FORWARD, [H, H, H, H], 2.0, true, true, 8)
		rbox("skin", Vector3(0.022, 0.054, 0.033), Vector3(s * 0.082, 1.667, 0.002), Vector3(10, 0, -s * 9), 2.1, H)
		rbox("strap", Vector3(0.006, 0.032, 0.017), Vector3(s * 0.091, 1.669, 0.003), Vector3(10, 0, -s * 9), 2.2, H)
		rbox("skin", Vector3(0.01, 0.02, 0.009), Vector3(s * 0.09, 1.664, -0.005), Vector3(14, 0, 0), 2.1, H)
		if not masked:
			rbox("dark", Vector3(0.007, 0.003, 0.005), Vector3(s * 0.011, 1.645, -0.114), Vector3(0, 0, 12 * s), 2.0, H)
	if masked or hg == 8:
		_line_mask()
	elif hg == 5 or (hg < 2 and not wrapped and look.get("ears", false)):
		Line.microphone(self, hg == 5)
	elif hg == 10 or (hg < 2 and not wrapped):
		Line.guard(self, hg == 10)
	elif hg in [0, 1, 2, 14]:
		Line.wrap(self, hg == 2 or hg == 14)
	else:
		strap("strap", [Vector3(-0.026, 1.616, -0.096), Vector3(-0.011, 1.62, -0.106),
			Vector3(0, 1.619, -0.108), Vector3(0.011, 1.62, -0.106), Vector3(0.026, 1.616, -0.096)], 0.0015, 0.002, Vector3.FORWARD, H)
	# A folded collar fills the gap when he turns his head.
	if look.get("headgear", 0) == 6:
		return  # The Mangler's long neck is modelled with its torso.
	var N := {NECK: 0.7, HEAD: 0.3}
	tube("web", [Vector3(0, 1.504, 0.004), Vector3(0, 1.53, 0.005), Vector3(0, 1.55, 0.002),
			Vector3(0, 1.565, 0.006), Vector3(0, 1.578, 0.004)],
		[Vector2(0.082, 0.08), Vector2(0.075, 0.074), Vector2(0.069, 0.066), Vector2(0.071, 0.068), Vector2(0.063, 0.06)],
		Vector3.FORWARD, [{CHEST: 0.6, NECK: 0.4}, {NECK: 1.0}, N, N, N], 2.2, false, false, 12)

# A closed loop shares seam normals but retains separate UVs. Open hoods
# and helmet guards use the one-sided tangent at each cut edge.
func _closed_rows(slot: String, v: PackedVector3Array, uv: PackedVector2Array, sides: int, per: Array = [], closed := true) -> void:
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var stride := sides + 1
	for a in v.size():
		var j := a % stride
		var across := v[a + 1 if j < sides else (a + 1 - sides if closed else a)] - v[a - 1 if j > 0 else (a - 1 + sides if closed else a)]
		var down := v[a + stride if a + stride < v.size() else a] - v[a - stride if a >= stride else a]
		normals.append(down.cross(across).normalized())
		if j < sides and a + stride < v.size():
			idx.append_array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride])
	_emit(slot, frame, v, normals, uv, idx, null, per)

func _line_mask() -> void:
	var H := {HEAD: 1.0}
	tube("rubber", [Vector3(0, 1.672, -0.113), Vector3(0, 1.65, -0.103), Vector3(0, 1.621, -0.092),
			Vector3(0, 1.59, -0.084), Vector3(0, 1.572, -0.069)],
		[Vector2(0.021, 0.018), Vector2(0.044, 0.043), Vector2(0.061, 0.052), Vector2(0.048, 0.052), Vector2(0.03, 0.04)],
		Vector3.FORWARD, [H, H, H, H, H], 2.45, true, true, 12)
	for s: float in [-1.0, 1.0]:
		strap("strap", [Vector3(0.03 * s, 1.635, -0.12), Vector3(0.065 * s, 1.65, -0.071),
			Vector3(0.085 * s, 1.661, -0.024), Vector3(0.079 * s, 1.65, 0.03), Vector3(0, 1.646, 0.087)], 0.009, 0.003, Vector3(s, 0, -0.7), H)
		var pos := Vector3(0.056 * s, 1.611, -0.119)
		var rot := Vector3(78, -s * 34, 0)
		var axis := Basis.from_euler(rot * PI/180.0).y
		cyl("helm", 0.031, 0.032, 0.041, pos, rot, H, 12)
		cyl("metal", 0.032, 0.032, 0.004, pos - axis * 0.019, rot, H, 12)
		cyl("rubber", 0.027, 0.027, 0.006, pos - axis * 0.021, rot, H, 16)
		cyl("strap", 0.021, 0.021, 0.005, pos - axis * 0.024, rot, H, 12)
		cyl("dark", 0.016, 0.016, 0.006, pos - axis * 0.025, rot, H, 12)
	for i in 4:
		rbox("helm", Vector3(0.031 - i * 0.003, 0.0035, 0.01), Vector3(0, 1.63 - i * 0.008, -0.144), Vector3.ZERO, 4.0, H)

# The shell turns under into the liner. Raise it over the ears, extend the
# nape, and let the brow project over the eyes. Each row is height, width
# radius, depth radius and the amount of the rim profile used there (mm).
func _line_helmet(look: Dictionary) -> void:
	var H := {HEAD: 1.0}
	var covered: bool = look.get("headgear", 0) == 0
	var shell := "cloth" if covered else "helm"
	const CROWN := [[124, 1, 1, 0], [122, 32, 39, 0], [114, 56, 68, 0], [101, 76, 91, 0.02],
		[83, 93, 108, 0.1], [60, 104, 119, 0.3], [34, 111, 127, 0.65], [18, 112, 131, 0.94], [9, 112, 132, 1]]
	_helmet_rows(shell, CROWN)
	_helmet_rows("strap", [[9, 113, 133, 1], [4, 115, 135, 1], [-2, 114, 135, 1], [-5, 109, 130, 1], [-4, 89, 101, 1], [9, 77, 89, 1]])
	_helmet_rows("web" if covered else "rubber", [[48, 110, 126, 0.36], [29, 114, 131, 0.63]])
	frame = Transform3D(Basis.IDENTITY, Vector3(0, 1.712, 0.001))
	for s: float in [-1.0, 1.0]:
		# A tape seam over each gore and a bound rail at the temples.
		if covered:
			strap("web", [Vector3(s * 0.048, 0.031, -0.123), Vector3(s * 0.044, 0.071, -0.104),
				Vector3(s * 0.033, 0.109, -0.064), Vector3(s * 0.027, 0.124, 0), Vector3(s * 0.032, 0.11, 0.061),
				Vector3(s * 0.045, 0.065, 0.107), Vector3(s * 0.049, 0.011, 0.12)], 0.003, 0.0025, Vector3.FORWARD, H)
		strap("helm", [Vector3(0.096 * s, 0.038, -0.073), Vector3(0.113 * s, 0.041, -0.034),
			Vector3(0.115 * s, 0.039, 0.016), Vector3(0.102 * s, 0.019, 0.064)], 0.011, 0.004, Vector3.RIGHT * s, H)
		for z: float in [-0.037, 0.035]:
			cyl("metal", 0.005, 0.005, 0.006, Vector3(s * 0.115, 0.039 - maxf(z, 0) * 0.17, z), Vector3(0, 0, 90), H, 8)
		strap("strap", [Vector3(s * 0.095, 0.012, -0.058), Vector3(s * 0.083, -0.04, -0.039),
			Vector3(s * 0.069, -0.094, -0.052), Vector3(s * 0.053, -0.125, -0.071),
			Vector3(s * 0.027, -0.146, -0.076), Vector3(0, -0.15, -0.074)], 0.008, 0.003, Vector3(s, 0, -0.6), H)
		strap("strap", [Vector3(s * 0.09, 0.003, 0.047), Vector3(s * 0.084, -0.059, 0.026),
			Vector3(s * 0.07, -0.093, -0.051)], 0.007, 0.002, Vector3.RIGHT * s, H)
		rbox("helm", Vector3(0.009, 0.024, 0.025), Vector3(s * 0.074, -0.09, -0.047), Vector3(-18, 0, -s * 18), 4.0, H)
		if look.get("ears", false):
			rbox("rubber", Vector3(0.032, 0.076, 0.065), Vector3(s * 0.102, -0.044, 0), Vector3.ZERO, 3.0, H)
			rbox("helm", Vector3(0.018, 0.06, 0.052), Vector3(s * 0.116, -0.044, 0), Vector3(9, 0, 0), 3.2, H)
			strap("metal", [Vector3(s * 0.116, 0.033, 0.014), Vector3(s * 0.125, -0.012, 0.018),
				Vector3(s * 0.125, -0.043, 0.01)], 0.003, 0.002, Vector3.RIGHT * s, H)
		if look.get("goggles", false):
			var rot := Vector3(-19, -s * 20, s * 4)
			rbox("rubber", Vector3(0.092, 0.053, 0.029), Vector3(0.047 * s, 0.064, -0.121), rot, 3.2, H)
			rbox("lens", Vector3(0.078, 0.039, 0.018), Vector3(0.051 * s, 0.068, -0.131), rot, 2.7, H, false, 14, 8)
			if s < 0.0:
				rbox("ember", Vector3(0.016, 0.003, 0.003), Vector3(-0.056, 0.074, -0.14), rot, 2.6, H)
	if look.get("goggles", false):
		rbox("rubber", Vector3(0.034, 0.023, 0.017), Vector3(0, 0.066, -0.132), Vector3.ZERO, 3.0, H)
	rbox("web", Vector3(0.087, 0.041, 0.025), Vector3(0, 0.024, 0.128), Vector3(14, 0, 0), 4.0, H)
	for x: float in [-0.023, 0.023]:
		rbox("strap", Vector3(0.011, 0.045, 0.03), Vector3(x, 0.024, 0.128), Vector3(14, 0, 0), 4.0, H)
	body(HEAD)

func _helmet_rows(slot: String, rows: Array) -> void:
	const SIDES := 32
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var arc := 0.0
	for r in rows.size():
		var row: Array = rows[r]
		if r > 0:
			arc += Vector2(row[0]-rows[r - 1][0], row[1]-rows[r - 1][1]).length() * 0.001
		for j in SIDES+1:
			var theta := (float(j)/SIDES - 0.5) * TAU
			var front := cos(theta)
			var rim := 16.0 * front + 14.0 * pow(absf(sin(theta)), 8.0) - 9.0
			var y: float = row[0] + rim * row[3]
			v.append(Vector3(-row[1]*sin(theta), 1712.0 + y, 1.0 - row[2]*front) * 0.001)
			uv.append(Vector2(theta * minf(0.12, 0.00095 * row[1]), arc))
	_closed_rows(slot, v, uv, SIDES)

func _head(look: Dictionary) -> void:
	var HD := {HEAD: 1.0}
	var N := {NECK: 1.0}
	var hg: int = look.get("headgear", 0)
	if hg == 4 or hg == 12:
		_brute_head(hg == 12)
		return
	if hg == 13:
		_brute_gas_head()
		return
	if hg == 11:
		_daybreak_head()          # (Daybreak: his helmet, no face under it to build)
		return

	# Only the sealed respirator kit has a full hood beneath its helmet.
	var face := "bala" if hg == 15 else "skin"
	body(NECK)
	# a short, thick neck: trapezius sloping into it from the shoulders
	if hg != 6:
		tube(face, [Vector3(0.0, 1.47, 0.008), Vector3(0.0, 1.53, 0.004), Vector3(0.0, 1.585, 0.008), Vector3(0.0, 1.625, 0.014)],
			[Vector2(0.064, 0.062), Vector2(0.058, 0.058), Vector2(0.054, 0.054), Vector2(0.05, 0.05)],
			Vector3.FORWARD, [{CHEST: 0.5, NECK: 0.5}, N, {NECK: 0.5, HEAD: 0.5}, HD], 2.0, false, false, 12)
	body(HEAD)
	if hg in [0, 1, 2]:
		_line_face(look)
		Line.face(self, look)
		if hg != 2:
			_line_helmet(look)
			return
		# no helmet: a knit watch cap, or a cloth tied over cropped hair
		if look.get("cap", 0) == 0:
			_helmet_rows("web", [[117, 1, 1, 0], [115, 36, 38, 0], [98, 65, 75, 0],
				[74, 82, 96, 0], [48, 91, 108, 0.1], [21, 93, 111, 0.28], [7, 92, 110, 0.4]])
			_helmet_rows("web", [[36, 92, 110, 0.3], [33, 97, 114, 0.3], [12, 98, 115, 0.38],
				[3, 96, 114, 0.4], [1, 91, 111, 0.4], [2, 81, 98, 0.4]])
			rbox("strap", Vector3(0.031, 0.023, 0.006), Vector3(-0.048, 1.732, -0.099), Vector3(0, 32, 0), 4.0, HD)
			rbox("tape", Vector3(0.019, 0.005, 0.004), Vector3(-0.05, 1.732, -0.102), Vector3(0, 32, 0), 4.0, HD)
		else:
			_helmet_rows("strap", [[103, 1, 1, 0], [100, 33, 44, 0], [89, 54, 68, 0],
				[68, 73, 88, 0], [38, 84, 102, 0.1], [18, 89, 112, 0.35], [1, 92, 116, 1.15]])
			_helmet_rows("cloth", [[52, 82, 101, 0], [47, 87, 105, 0.15], [42, 89, 107, 0.25],
				[25, 94, 116, 0.52], [21, 93, 116, 0.56], [18, 94, 117, 0.6], [14, 90, 112, 0.65]])
			rbox("cloth", Vector3(0.052, 0.036, 0.023), Vector3(0, 1.73, 0.115), Vector3.ZERO, 3.0, HD)
			for s: float in [-1, 1]:
				_binding("cloth", [Vector3(0, 1.73, 0.12), Vector3(s * 0.018, 1.702, 0.121),
					Vector3(s * 0.026, 1.676 + 0.011 * s, 0.109)], 0.027, Vector3.BACK, HD, 0.004)
		return
	# Closed helmets need no visible eyes beneath their face plates.
	if hg in [5, 6, 8, 10, 14]:
		_line_face(look)
		body(HEAD)
	elif hg == 15:
		Line.balaclava(self)
	else:
		tube(face, [Vector3(0.0, 1.575, -0.054), Vector3(0.0, 1.598, -0.043), Vector3(0.0, 1.636, -0.02),
				Vector3(0.0, 1.682, -0.005), Vector3(0.0, 1.726, 0.0), Vector3(0.0, 1.764, 0.006), Vector3(0.0, 1.784, 0.01)],
			[Vector2(0.03, 0.024), Vector2(0.054, 0.052), Vector2(0.073, 0.082), Vector2(0.082, 0.096),
				Vector2(0.085, 0.1), Vector2(0.069, 0.084), Vector2(0.038, 0.046)],
			Vector3.FORWARD, [HD, HD, HD, HD, HD, HD, HD], 2.6, true, true, 16)
		# The warden, marksman and elite have opaque fronts. Keep only
		# the ear profiles visible at the sides.
		for ex in [1.0, -1.0]:
			rbox(face, Vector3(0.02, 0.05, 0.034), Vector3(ex * 0.085, 1.68, 0.006), Vector3(0, 0, ex * 8), 2.4, HD)
	match hg:
		3:
			# a riot helmet: a full dome down over the ears and nape, a face
			# visor of smoked glass with two marker lights, hinges at
			# the temples and a padded curtain over the neck.
			var hf := Transform3D(Basis.from_euler(Vector3(0.08, 0.0, 0.0)), Vector3(0.0, 1.69, 0.008))
			frame = hf
			rbox("helm", Vector3(0.258, 0.31, 0.292), Vector3.ZERO, Vector3.ZERO, 2.3, HD, true, 16, 7)
			tube("helm", [Vector3(0.0, -0.08, 0.014), Vector3(0.0, 0.004, 0.0)], [Vector2(0.124, 0.138), Vector2(0.129, 0.146)],
				Vector3.FORWARD, [HD, HD], 2.3, false, false, 20, 1)                                  # the skirt
			rbox("lens", Vector3(0.15, 0.2, 0.014), Vector3(0.0, -0.02, -0.158), Vector3(-6, 0, 0), 5.0, HD)   # the visor
			for ex in [1.0, -1.0]:
				rbox("lens", Vector3(0.075, 0.19, 0.014), Vector3(ex * 0.1, -0.02, -0.128), Vector3(-6, ex * 40, 0), 5.0, HD)
				cyl("metal", 0.02, 0.02, 0.014, Vector3(ex * 0.134, 0.055, -0.05), Vector3(0, 0, 90), HD, 10)   # its hinges
				rbox("ember", Vector3(0.026, 0.005, 0.004), Vector3(ex * 0.05, 0.03, -0.171), Vector3(-6, 0, 0), 3.0, HD)
			rbox("rubber", Vector3(0.22, 0.03, 0.035), Vector3(0.0, 0.085, -0.15), Vector3(-10, 0, 0), 5.0, HD)    # the brow seal
			rbox("strap", Vector3(0.21, 0.11, 0.025), Vector3(0.0, -0.13, 0.135), Vector3(16, 0, 0), 4.0, HD)       # the curtain
			body(HEAD)
		5:
			# an officer's peaked cap (the signalman's): a stiff crown wider than
			# the head, raked up at the front, on a black band, a short black peak,
			# the cord over it and the badge
			var hf := Transform3D(Basis.from_euler(Vector3(0.12, 0.0, 0.0)), Vector3(0.0, 1.742, 0.004))
			frame = hf
			tube("strap", [Vector3(0.0, -0.026, 0.0), Vector3(0.0, 0.02, 0.0)], [Vector2(0.094, 0.11), Vector2(0.097, 0.113)],
				Vector3.FORWARD, [HD, HD], 2.25, false, false, 20, 1)                                 # the band
			rbox("cloth", Vector3(0.232, 0.05, 0.258), Vector3(0.0, 0.042, 0.004), Vector3.ZERO, 2.6, HD)      # the crown
			rbox("rubber", Vector3(0.165, 0.007, 0.075), Vector3(0.0, -0.024, -0.124), Vector3(-20, 0, 0), 4.0, HD)   # the peak
			rbox("metal", Vector3(0.13, 0.006, 0.006), Vector3(0.0, -0.008, -0.114), Vector3.ZERO, 6.0, HD)   # the cord
			body(HEAD)
		7:
			# the elite's helm: a closed dome down over the ears, the jaw and the
			# nape, a face plate with no face in it, and for a visor a chevron cut
			# through under a heavy brow (two slanted slits that meet over the nose,
			# his eyes' fire behind them: it reads as a scowl from across a map);
			# cheek guards, and the first rank's white stripe over the crown
			var hf := Transform3D(Basis.from_euler(Vector3(0.08, 0.0, 0.0)), Vector3(0.0, 1.69, 0.006))
			frame = hf
			rbox("armour", Vector3(0.264, 0.31, 0.3), Vector3.ZERO, Vector3.ZERO, 2.3, HD, true, 16, 7)                      # the dome
			tube("armour", [Vector3(0.0, -0.108, 0.012), Vector3(0.0, 0.004, 0.0)], [Vector2(0.123, 0.14), Vector2(0.132, 0.15)],
				Vector3.FORWARD, [HD, HD], 2.3, false, false, 20, 1)                                                           # the skirt
			rbox("dark", Vector3(0.235, 0.02, 0.265), Vector3(0.0, -0.102, 0.008), Vector3.ZERO, 3.0, HD)                    # the shadow inside it
			rbox("armour", Vector3(0.2, 0.2, 0.05), Vector3(0.0, -0.035, -0.14), Vector3(-6, 0, 0), 5.0, HD)                 # the face plate
			rbox("armour", Vector3(0.07, 0.13, 0.05), Vector3(0.0, -0.075, -0.156), Vector3(-16, 0, 0), 2.8, HD)             # its keel down the chin
			rbox("armour", Vector3(0.25, 0.04, 0.075), Vector3(0.0, 0.056, -0.146), Vector3(-10, 0, 0), 4.0, HD)             # the brow
			for ex in [1.0, -1.0]:
				rbox("dark", Vector3(0.088, 0.03, 0.02), Vector3(ex * 0.046, 0.014, -0.162), Vector3(-6, 0, ex * 22), 6.0, HD)     # a slit of the chevron...
				rbox("ember", Vector3(0.078, 0.016, 0.014), Vector3(ex * 0.046, 0.014, -0.169), Vector3(-6, 0, ex * 22), 6.0, HD)  # ...and the fire in it
				rbox("armour", Vector3(0.03, 0.11, 0.12), Vector3(ex * 0.13, -0.065, -0.055), Vector3(0, ex * 8, 0), 4.0, HD)       # a cheek guard
			var crest := [Vector3(0.0, 0.088, -0.135), Vector3(0.0, 0.14, -0.09), Vector3(0.0, 0.163, 0.0), Vector3(0.0, 0.14, 0.09), Vector3(0.0, 0.088, 0.135)]
			var rise := crest.map(func(p: Vector3) -> Vector3: return p + Vector3(0.0, 0.017, 0.0))
			tube("armour", crest, [Vector2(0.02, 0.016), Vector2(0.02, 0.016), Vector2(0.02, 0.016), Vector2(0.02, 0.016), Vector2(0.02, 0.016)],
				Vector3.RIGHT, [HD, HD, HD, HD, HD], 3.0, true, true, 8, 2)                                                    # the keel over the crown
			tube("mark", rise, [Vector2(0.01, 0.025), Vector2(0.01, 0.025), Vector2(0.01, 0.025), Vector2(0.01, 0.025), Vector2(0.01, 0.025)],
				Vector3.RIGHT, [HD, HD, HD, HD, HD], 3.0, true, true, 8, 2)                                                    # ...and the stripe on it
			body(HEAD)
		8:
			# the artillery man's (_gunner_kit): a shallow steel bowl on a broad flat
			# brim, ear defenders clamped under it against the guns, round goggles down
			# over his eyes, a half-face respirator below.
			var hf := Transform3D(Basis.from_euler(Vector3(0.06, 0.0, 0.0)), Vector3(0.0, 1.742, 0.004))
			frame = hf
			rbox("helm", Vector3(0.24, 0.17, 0.27), Vector3(0.0, -0.01, 0.0), Vector3.ZERO, 2.3, HD, true, 16, 7)   # the bowl
			rbox("helm", Vector3(0.46, 0.018, 0.5), Vector3(0.0, -0.006, 0.0), Vector3.ZERO, 2.0, HD, false, 20, 6) # the brim
			rbox("strap", Vector3(0.25, 0.024, 0.28), Vector3(0.0, 0.006, 0.0), Vector3.ZERO, 2.4, HD, false, 18, 4) # its band
			ball("metal", 0.012, Vector3(0.0, 0.075, 0.0), HD)                                                         # the crown rivet
			body(HEAD)
			for ex in [1.0, -1.0]:
				rbox("rubber", Vector3(0.04, 0.085, 0.075), Vector3(ex * 0.1, 1.675, 0.006), Vector3.ZERO, 3.0, HD)       # an ear defender
				rbox("metal", Vector3(0.012, 0.07, 0.016), Vector3(ex * 0.105, 1.73, 0.006), Vector3.ZERO, 6.0, HD)       # its yoke, up under the brim
				cyl("metal", 0.029, 0.029, 0.024, Vector3(ex * 0.035, 1.689, -0.103), Vector3(90, 0, 0), HD, 16)
				cyl("lens", 0.023, 0.023, 0.007, Vector3(ex * 0.035, 1.689, -0.115), Vector3(90, 0, 0), HD, 16)
				rbox("ember", Vector3(0.03, 0.006, 0.003), Vector3(ex * 0.035, 1.694, -0.119), Vector3.ZERO, 2.5, HD)
			rbox("metal", Vector3(0.02, 0.01, 0.012), Vector3(0.0, 1.69, -0.108), Vector3.ZERO, 6.0, HD)                  # the bridge
			band("strap", Vector3(0.0, 1.69, 0.004), Vector3.UP, Vector2(0.089, 0.105), 0.014, Vector3.FORWARD, HD)      # the goggles' strap
		9:
			# the marksman's hood (_marksman_kit): a deep cowl of the mantle's cloth
			# over the whole head, a brow drawn forward over a dark hollow where the
			# face would be, and in the hollow one lens over his shooting eye, lit;
			# strips of burlap off the brow, the crown and the back
			rbox("ghillie", Vector3(0.235, 0.265, 0.265), Vector3(0.0, 1.692, 0.022), Vector3(-4, 0, 0), 2.4, HD, false, 16, 8)   # the hood
			rbox("ghillie", Vector3(0.21, 0.05, 0.085), Vector3(0.0, 1.762, -0.098), Vector3(-16, 0, 0), 2.6, HD)                # its brow, drawn forward
			rbox("dark", Vector3(0.15, 0.155, 0.05), Vector3(0.0, 1.665, -0.098), Vector3(-4, 0, 0), 2.6, HD)                  # the hollow in it
			cyl("metal", 0.024, 0.026, 0.05, Vector3(0.034, 1.69, -0.128), Vector3(90, 0, 0), HD, 12)                        # the eyepiece
			cyl("ember", 0.019, 0.019, 0.006, Vector3(0.034, 1.69, -0.154), Vector3(90, 0, 0), HD, 12)                       # its lens, lit
			band("strap", Vector3(0.0, 1.69, 0.01), Vector3(0, 1, 0.1), Vector2(0.12, 0.135), 0.012, Vector3.FORWARD, HD)     # its strap round the hood
			var hr := RandomNumberGenerator.new()
			hr.seed = 913
			for k in 4:
				# off the brow, over the hollow (clear of the lens)
				var x: float = [-0.08, -0.045, -0.012, 0.09][k]
				var len := hr.randf_range(0.05, 0.09)
				tube("cover" if k % 2 == 0 else "ghillie", [Vector3(x, 1.75, -0.13), Vector3(x * 1.05, 1.75 - len * 0.6, -0.135), Vector3(x * 1.1, 1.75 - len, -0.13)],
					[Vector2(0.016, 0.004), Vector2(0.014, 0.004), Vector2(0.011, 0.003)], Vector3.FORWARD, [HD, HD, HD], 4.0, false, false, 6, 2)
			for k in 9:
				# off the crown and the back, laid down over the cowl
				var a := lerpf(-1.9, 1.9, float(k) / 8.0) + hr.randf_range(-0.12, 0.12)
				var d := Vector3(sin(a), 0.0, cos(a))
				var len := hr.randf_range(0.14, 0.24)
				var r0 := Vector3(d.x * 0.08, 1.79, 0.02 + d.z * 0.09)
				tube("ghillie" if k % 3 != 0 else "cover", [r0, Vector3(d.x * 0.125, 1.74, 0.02 + d.z * 0.135),
						Vector3(d.x * 0.14, 1.79 - len * 0.75, 0.02 + d.z * 0.15), Vector3(d.x * 0.15, 1.79 - len, 0.02 + d.z * 0.155)],
					[Vector2(0.02, 0.004), Vector2(0.02, 0.004), Vector2(0.018, 0.004), Vector2(0.014, 0.003)], d,
					[HD, HD, HD, {HEAD: 0.6, NECK: 0.4}], 4.0, false, false, 6, 2)
		10:
			# The breacher's high-cut helmet, rails at its sides, a
			# headset's cups under it, a battery pack at its back; a two-tube night
			# sight flipped up over the brow; and a guard over his jaw on the rails
			frame = Transform3D(Basis.from_euler(Vector3(0.14, 0.0, 0.0)), Vector3(0.0, 1.722, 0.006))
			rbox("helm", Vector3(0.24, 0.25, 0.27), Vector3.ZERO, Vector3.ZERO, 2.25, HD, true, 16, 7)                         # the shell
			tube("helm", [Vector3(0.0, -0.006, 0.0), Vector3(0.0, 0.012, 0.0)], [Vector2(0.123, 0.138), Vector2(0.121, 0.136)],
				Vector3.FORWARD, [HD, HD], 2.25, false, false, 20, 1)                                                            # its rim
			for ex in [1.0, -1.0]:
				rbox("metal", Vector3(0.012, 0.026, 0.13), Vector3(ex * 0.118, 0.03, 0.0), Vector3(0, 0, ex * -14), 6.0, HD)       # a side rail
			rbox("gun", Vector3(0.055, 0.034, 0.026), Vector3(0.0, 0.058, -0.134), Vector3(-30, 0, 0), 6.0, HD)                # the sight's mount
			rbox("gun", Vector3(0.09, 0.05, 0.045), Vector3(0.0, 0.05, 0.13), Vector3(25, 0, 0), 4.0, HD)                      # the battery pack
			rbox("rubber", Vector3(0.096, 0.018, 0.049), Vector3(0.0, 0.05, 0.132), Vector3(25, 0, 0), 4.0, HD)                 # ...taped round in black
			rbox("rubber", Vector3(0.05, 0.008, 0.05), Vector3(0.0, 0.124, 0.0), Vector3.ZERO, 4.0, HD)                          # a patch on the crown, for the air
			body(HEAD)
			for ex in [1.0, -1.0]:
				rbox("rubber", Vector3(0.034, 0.072, 0.066), Vector3(ex * 0.104, 1.68, 0.01), Vector3.ZERO, 3.0, HD)            # a headset cup
				strap("strap", [Vector3(ex * 0.1, 1.715, 0.01), Vector3(ex * 0.082, 1.66, -0.02), Vector3(ex * 0.04, 1.6, -0.058)],
					0.008, 0.002, Vector3.RIGHT * ex, HD)                                                                        # the chin strap
			# A single status light on the hinged night sight, clear of the eyes.
			rbox("ember", Vector3(0.015, 0.005, 0.004), Vector3(-0.028, 1.799, -0.167), Vector3.ZERO, 3.0, HD)
			rbox("gun", Vector3(0.026, 0.04, 0.022), Vector3(0.0, 1.778, -0.136), Vector3.ZERO, 5.0, HD)          # the arm up off the mount
			rbox("gun", Vector3(0.1, 0.03, 0.036), Vector3(0.0, 1.8, -0.148), Vector3.ZERO, 4.0, HD)              # the bridge
			for tx: float in [-0.032, 0.032]:
				cyl("gun", 0.0165, 0.0175, 0.045, Vector3(tx, 1.811, -0.129), Vector3(60, 0, 0), HD, 12)            # a tube, laid back against the helmet (stood up, the two read as prongs)
				cyl("dark", 0.013, 0.013, 0.004, Vector3(tx, 1.824, -0.108), Vector3(60, 0, 0), HD, 12)              # its lens, unlit
			# Side hinges connect the jaw guard to the helmet rails.
			for ex in [1.0, -1.0]:
				rbox("helm", Vector3(0.012, 0.095, 0.03), Vector3(ex * 0.112, 1.69, -0.023), Vector3.ZERO, 3.6, HD)
		14:
			# the runner's second head (2026-12-08): no helmet, a hood of dark cloth
			# over a tied scarf, with goggles pushed up on the brow.
			Line.cowl(self)
			body(NECK)
			band("web", Vector3(0.0, 1.548, 0.006), Vector3.UP, Vector2(0.082, 0.08), 0.075, Vector3.FORWARD, {NECK: 0.6, CHEST: 0.4}, 2.2)   # the scarf
			rbox("web", Vector3(0.07, 0.13, 0.025), Vector3(0.03, 1.47, -0.08), Vector3(-10, 0, -8), 4.0, {CHEST: 1.0})          # its end, hanging
			body(HEAD)
			tube("rubber", [Vector3(-0.106, 1.764, -0.02), Vector3(-0.066, 1.79, -0.09), Vector3(0.0, 1.8, -0.108),
					Vector3(0.066, 1.79, -0.09), Vector3(0.106, 1.764, -0.02)],
				[Vector2(0.014, 0.02), Vector2(0.015, 0.022), Vector2(0.015, 0.022), Vector2(0.015, 0.022), Vector2(0.014, 0.02)],
				Vector3.UP, [HD, HD, HD, HD, HD], 3.0, false, false, 10, 2)                                              # the goggles' frame
			for ex in [1.0, -1.0]:
				rbox("gun", Vector3(0.065, 0.047, 0.02), Vector3(ex * 0.034, 1.798, -0.119), Vector3(-30, ex * 14, 0), 3.2, HD, false, 14, 8)
				rbox("lens", Vector3(0.05, 0.034, 0.012), Vector3(ex * 0.034, 1.803, -0.128), Vector3(-30, ex * 14, 0), 3.1, HD, false, 12, 8)
			rbox("ember", Vector3(0.013, 0.004, 0.003), Vector3(-0.036, 1.807, -0.138), Vector3(-30, -14, 0), 2.6, HD)
			band("strap", Vector3(0.0, 1.765, 0.01), Vector3(0, 1, 0.3), Vector2(0.11, 0.122), 0.014, Vector3.FORWARD, HD)   # their strap round the hood
		15:
			# the runner's third head (2026-12-08): the breacher's helmet as his first
			# without the night sight or the jaw guard, goggles down over his eyes
			# and a respirator under the goggles.
			frame = Transform3D(Basis.from_euler(Vector3(0.14, 0.0, 0.0)), Vector3(0.0, 1.722, 0.006))
			rbox("helm", Vector3(0.24, 0.25, 0.27), Vector3.ZERO, Vector3.ZERO, 2.25, HD, true, 16, 7)
			tube("helm", [Vector3(0.0, -0.006, 0.0), Vector3(0.0, 0.012, 0.0)], [Vector2(0.123, 0.138), Vector2(0.121, 0.136)],
				Vector3.FORWARD, [HD, HD], 2.25, false, false, 20, 1)
			for ex in [1.0, -1.0]:
				rbox("metal", Vector3(0.012, 0.026, 0.13), Vector3(ex * 0.118, 0.03, 0.0), Vector3(0, 0, ex * -14), 6.0, HD)
			rbox("gun", Vector3(0.05, 0.03, 0.022), Vector3(0.0, 0.058, -0.132), Vector3(-30, 0, 0), 6.0, HD)                  # the mount, bare
			rbox("gun", Vector3(0.09, 0.05, 0.045), Vector3(0.0, 0.05, 0.13), Vector3(25, 0, 0), 4.0, HD)
			rbox("rubber", Vector3(0.096, 0.018, 0.049), Vector3(0.0, 0.05, 0.132), Vector3(25, 0, 0), 4.0, HD)
			body(HEAD)
			for ex in [1.0, -1.0]:
				rbox("rubber", Vector3(0.034, 0.072, 0.066), Vector3(ex * 0.104, 1.68, 0.01), Vector3.ZERO, 3.0, HD)
			tube("rubber", [Vector3(-0.1, 1.69, -0.04), Vector3(-0.064, 1.694, -0.098), Vector3(0.0, 1.698, -0.112),
					Vector3(0.064, 1.694, -0.098), Vector3(0.1, 1.69, -0.04)],
				[Vector2(0.018, 0.026), Vector2(0.019, 0.028), Vector2(0.019, 0.028), Vector2(0.019, 0.028), Vector2(0.018, 0.026)],
				Vector3.UP, [HD, HD, HD, HD, HD], 3.0, false, false, 10, 2)                                              # the goggles' frame
			for ex in [1.0, -1.0]:
				rbox("gun", Vector3(0.066, 0.049, 0.016), Vector3(ex * 0.035, 1.694, -0.122), Vector3(-4, ex * 14, 0), 3.1, HD, false, 14, 8)
				rbox("lens", Vector3(0.052, 0.036, 0.012), Vector3(ex * 0.034, 1.694, -0.13), Vector3(-4, ex * 14, 0), 3.3, HD, false, 14, 8)
				rbox("ember", Vector3(0.024, 0.004, 0.003), Vector3(ex * 0.034, 1.696, -0.137), Vector3(0, ex * 14, 0), 2.5, HD)
		6:
			# bare: hair cropped close to the skull and nothing over it (the
			# Mangler's face, mangler.gd _face)
			rbox("hair", Vector3(0.178, 0.206, 0.214), Vector3(0.0, 1.726, 0.01), Vector3(-6, 0, 0), 2.2, HD, true, 14, 6)

# ------------------------------------------------------------------ rifle ---
# The rifleman's carbine, butt at the origin, muzzle down -Z: a buffer-tube
# stock, a flat-top upper with a tube sight, a slotted handguard, a brake, a
# curved magazine (its own bone, so it can be swapped) and a sling.

func build_rifle() -> void:
	on(GUN)
	var G := {GUN: 1.0}
	rbox("rubber", Vector3(0.042, 0.112, 0.022), Vector3(0.0, -0.004, -0.011), Vector3.ZERO, 5.0, G)        # butt pad
	rbox("gun", Vector3(0.044, 0.088, 0.15), Vector3(0.0, 0.004, -0.09), Vector3(4, 0, 0), 4.0, G)          # stock
	rbox("gun", Vector3(0.04, 0.026, 0.11), Vector3(0.0, 0.052, -0.095), Vector3.ZERO, 5.0, G)              # cheek riser
	cyl("gun", 0.015, 0.015, 0.14, Vector3(0.0, 0.032, -0.2), Vector3(90, 0, 0), G, 10)                     # buffer tube
	rbox("gun", Vector3(0.042, 0.058, 0.2), Vector3(0.0, 0.016, -0.36), Vector3.ZERO, 6.0, G)               # lower
	rbox("gun", Vector3(0.047, 0.05, 0.08), Vector3(0.0, -0.026, -0.41), Vector3.ZERO, 7.0, G)              # mag well
	rbox("gun", Vector3(0.044, 0.05, 0.25), Vector3(0.0, 0.064, -0.385), Vector3.ZERO, 6.0, G)              # upper
	rbox("metal", Vector3(0.024, 0.012, 0.42), Vector3(0.0, 0.095, -0.48), Vector3.ZERO, 8.0, G)            # top rail
	rbox("metal", Vector3(0.006, 0.02, 0.05), Vector3(0.023, 0.066, -0.37), Vector3.ZERO, 6.0, G)           # the port
	rbox("gun", Vector3(0.03, 0.095, 0.042), Vector3(0.0, -0.035, -0.298), Vector3(-18, 0, 0), 4.0, G)      # pistol grip
	rbox("gun", Vector3(0.012, 0.006, 0.075), Vector3(0.0, -0.03, -0.355), Vector3.ZERO, 6.0, G)            # trigger guard
	rbox("metal", Vector3(0.006, 0.022, 0.006), Vector3(0.0, -0.012, -0.345), Vector3(-10, 0, 0), 6.0, G)   # trigger
	# handguard, slots, the rail on it, the gas block and front sight
	tube("gun", [Vector3(0.0, 0.058, -0.5), Vector3(0.0, 0.058, -0.775)], [Vector2(0.026, 0.029), Vector2(0.026, 0.029)],
		Vector3.UP, [G, G], 4.0, true, true, 14, 1)
	for i in 4:
		for sx in [1.0, -1.0]:
			rbox("dark", Vector3(0.006, 0.01, 0.032), Vector3(sx * 0.025, 0.058, -0.55 - float(i) * 0.055), Vector3.ZERO, 6.0, G)
	rbox("metal", Vector3(0.02, 0.03, 0.022), Vector3(0.0, 0.098, -0.76), Vector3.ZERO, 6.0, G)
	# barrel and brake
	cyl("metal", 0.0095, 0.0095, 0.13, Vector3(0.0, 0.058, -0.84), Vector3(90, 0, 0), G, 10)
	cyl("gun", 0.014, 0.014, 0.065, Vector3(0.0, 0.058, -0.922), Vector3(90, 0, 0), G, 10)
	for sx in [1.0, -1.0]:
		rbox("dark", Vector3(0.006, 0.016, 0.012), Vector3(sx * 0.012, 0.058, -0.915), Vector3.ZERO, 6.0, G)
	# the tube sight on its mount, its lens
	rbox("gun", Vector3(0.03, 0.022, 0.06), Vector3(0.0, 0.11, -0.38), Vector3.ZERO, 6.0, G)
	cyl("gun", 0.021, 0.021, 0.095, Vector3(0.0, 0.134, -0.385), Vector3(90, 0, 0), G, 14)
	cyl("gun", 0.024, 0.021, 0.02, Vector3(0.0, 0.134, -0.44), Vector3(90, 0, 0), G, 14)
	cyl("lens", 0.018, 0.018, 0.004, Vector3(0.0, 0.134, -0.451), Vector3(90, 0, 0), G, 14)
	cyl("metal", 0.009, 0.009, 0.016, Vector3(0.0, 0.158, -0.38), Vector3.ZERO, G, 8)                     # turret
	# charging handle, the sling hanging under it
	rbox("metal", Vector3(0.04, 0.01, 0.02), Vector3(0.0, 0.09, -0.27), Vector3.ZERO, 6.0, G)
	var sling := flex_start("strap")
	strap("strap", [Vector3(0.024, 0.0, -0.06), Vector3(0.03, -0.1, -0.2), Vector3(0.032, -0.12, -0.38),
			Vector3(0.03, -0.06, -0.58), Vector3(0.026, 0.032, -0.7)], 0.012, 0.0025, Vector3.RIGHT, G)
	flex_end("strap", sling, -1, (rest[GUN] as Vector3).z - 0.06, -0.64)
	# the magazine, on its own bone: two curved segments and a base plate
	on(MAG)
	var M := {MAG: 1.0}
	rbox("gun", Vector3(0.03, 0.1, 0.064), Vector3(0.0, -0.05, -0.004), Vector3(8, 0, 0), 6.0, M)
	rbox("gun", Vector3(0.03, 0.085, 0.062), Vector3(0.0, -0.128, -0.022), Vector3(18, 0, 0), 6.0, M)
	rbox("rubber", Vector3(0.036, 0.016, 0.07), Vector3(0.0, -0.172, -0.037), Vector3(18, 0, 0), 5.0, M)
