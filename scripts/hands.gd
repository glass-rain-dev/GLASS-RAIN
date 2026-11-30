extends RefCounted
# ---------------------------------------------------------------------------
# Gloved viewmodel hands, shared by every gun that shows them.
#
# Sculpted rather than stacked: every finger is one smooth loft through its
# joints, so it bends at the knuckles and tapers to a rounded tip, and each hand
# is a broad, shallow back with the knuckle line across it, a thumb growing out
# of a proper thenar pad, and a wrist. The gloves are built in panels like the
# real thing: ranger-green stretch knit with gusset seams down every finger,
# reinforced leather fingertips, a moulded rubber knuckle guard, and a black
# neoprene cuff with a hook-and-loop strap, all running into the gathered cuffs
# of a charcoal softshell.
#
# A gun makes one of these per build, names itself, and calls the pieces in the
# same order every time: the meshes are baked on the first build of a session
# and reused after that, so only the first pistol, shotgun or SMG pays for them.
#
# Fingers close round an outline in the XZ plane of whatever node they are
# built under, so a gun builds each hand under a pivot whose Y axis runs along
# the thing being held (a grip, a wrist, a fore-end).
# ---------------------------------------------------------------------------

const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")

static var _cache := {}     # gun name -> its hand meshes in build order
static var _mats := {}      # the glove's materials, the same on every gun
static var _tex := {}

var m: Dictionary           # fabric, tip, rubber, cuff, shell, seam
var forearm: Node3D         # the last jointed hand_body's forearm (cuff and sleeve), pivoted at the wrist
var _meshes: Array
var _i := 0

func _init(gun: String) -> void:
	if not _cache.has(gun):
		_cache[gun] = []
	_meshes = _cache[gun]
	m = _materials()

static func _materials() -> Dictionary:
	if _mats.is_empty():
		_tex = {"knit": Tex.knit(937), "glove": Tex.leather(934), "rubber": Tex.stipple(936, 0.35), "cloth": Tex.cloth(935)}
		_mats = {
			"fabric": _tmat("knit", Color(0.30, 0.32, 0.23), 22.0, 0.86, 0.55),
			"tip": _tmat("glove", Color(0.24, 0.22, 0.17), 40.0, 0.9, 1.0),
			"rubber": _tmat("rubber", Color(0.13, 0.135, 0.125), 40.0, 0.72, 0.6),
			"cuff": _tmat("knit", Color(0.075, 0.078, 0.075), 30.0, 0.7, 0.7),
			"shell": _tmat("cloth", Color(0.17, 0.175, 0.185), 14.0, 0.93, 1.4),
		}
		(_mats["shell"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED   # you can see into the sleeve
		var seam := Build.mat({albedo_color = Color(0.05, 0.052, 0.045), roughness = 0.9})
		_mats["seam"] = seam
	return _mats

# Triplanar in object space so the weave rides with the hand.
static func _tmat(kind: String, tint: Color, uv: float, rough: float, nscale: float) -> StandardMaterial3D:
	var t: Dictionary = _tex[kind]
	var mat := Build.mat({
		albedo_color = tint, albedo_texture = t["albedo"], roughness = rough, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, normal_enabled = true,
		normal_texture = t["normal"], normal_scale = nscale, uv1_triplanar = true,
		uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})
	return mat

# The back of a hand behind its knuckles `mcp` (index first), the moulded guard
# across them, and the wrist, cuff and sleeve running off down `fore`. `dors` is
# the way the back of the hand faces, `aft` roughly where the wrist lies from the
# knuckles, and `lean` tips the wrist off square. Returns the wrist.
# `jointed`, the cuff and sleeve hang from a pivot at the wrist (left in
# `forearm`), so the gun can swing the forearm about it: a hand that leaves
# its grip to work (the LMG's, reloading) needs its arm to come from the elbow.
func hand_body(parent: Node3D, mcp: Array, dors: Vector3, aft: Vector3, lean: Vector3, fore: Vector3, jointed := false) -> Vector3:
	var top: Vector3 = mcp[0]
	var bot: Vector3 = mcp[mcp.size() - 1]
	var k := Vector3.ZERO
	for p in mcp:
		k += p
	k /= float(mcp.size())
	var back := (top - bot).cross(dors).normalized()      # square to the knuckle line, toward the wrist
	if back.dot(aft) < 0.0:
		back = -back
	back = (back + lean).normalized()
	var span := top.distance_to(bot) * 0.5
	var wrist := k + back * 0.084
	loft(parent, m["fabric"], [k - back * 0.004, k.lerp(wrist, 0.45) + dors * 0.003, wrist],
		[Vector2(span + 0.012, 0.012), Vector2(span * 0.95, 0.018), Vector2(0.031, 0.022)], dors)
	# the knuckle guard: one moulded shell over the knuckles, swelling over each
	var gp: Array = []
	var gr: Array = []
	for i in mcp.size():
		var p: Vector3 = mcp[i] + dors * (0.0135 if i == 0 or i == mcp.size() - 1 else 0.0148)
		if i > 0:
			gp.append((gp[gp.size() - 1] + p) * 0.5 - dors * 0.0008)
			gr.append(Vector2(0.0135, 0.0034))
		gp.append(p)
		gr.append(Vector2(0.016, 0.0042))
	loft(parent, m["rubber"], gp, gr, dors)
	# the neoprene cuff, bending from the hand into the forearm
	var fd := fore.normalized()
	var hand := parent                      # (where the hand is built: the wrist is given back in its space)
	var w0 := wrist
	if jointed:
		forearm = Node3D.new()
		forearm.position = wrist
		parent.add_child(forearm)
		parent = forearm                    # the cuff, its strap and the sleeve are built round the pivot
		wrist = Vector3.ZERO
		# a ball of cuff in the joint, with the hand: the wrist stays whole however the forearm swings
		loft(hand, m["cuff"], [w0 - back * 0.02, w0 - back * 0.004, w0 + fd * 0.012],
			[Vector2(0.03, 0.023), Vector2(0.0335, 0.0255), Vector2(0.03, 0.024)], dors)
	loft(parent, m["cuff"], [wrist - back * 0.016, wrist, wrist + fd * 0.03, wrist + fd * 0.062],
		[Vector2(0.034, 0.025), Vector2(0.034, 0.026), Vector2(0.035, 0.028), Vector2(0.036, 0.029)], dors)
	# its hook-and-loop strap round the back of the wrist, with a pull tab
	var cu := (dors - fd * dors.dot(fd)).normalized()
	var ca := fd.cross(cu)
	var cc := wrist + fd * 0.03
	var strap: Array = []
	var srad: Array = []
	for a in [-1.15, -0.6, 0.0, 0.6, 1.15]:
		strap.append(cc + ca * sin(a) * 0.0372 + cu * cos(a) * 0.0302)
		srad.append(Vector2(0.0085, 0.0022))
	loft(parent, m["fabric"], strap, srad, (strap[0] - cc).normalized())
	var tab: Vector3 = strap[strap.size() - 1]
	pad(parent, m["rubber"], tab + (tab - cc).normalized() * 0.002, (tab - strap[strap.size() - 2]), (tab - cc).normalized(), 0.014, 0.0075, 0.003)
	# the softshell sleeve, gathered at the cuff and loosening up the forearm
	var lat := fd.cross(dors).normalized()
	var sp: Array = []
	var sr: Array = []
	for st in [[0.034, 0.039, 0.032, 0.0], [0.05, 0.047, 0.04, 0.002], [0.068, 0.044, 0.037, -0.001],
			[0.09, 0.049, 0.042, 0.002], [0.12, 0.047, 0.041, -0.002], [0.16, 0.051, 0.044, 0.001],
			[0.22, 0.05, 0.044, -0.002], [0.30, 0.054, 0.047, 0.0], [0.40, 0.055, 0.048, 0.0]]:
		sp.append(wrist + fd * float(st[0]) + lat * float(st[3]))
		sr.append(Vector2(st[1], st[2]))
	loft(parent, m["shell"], sp, sr, dors, false, true)
	return w0

# A finger closed round an outline at height `y`: its joints laid round the loop
# at the phalanx lengths `lens` starting `s0` along it, then pushed out wherever
# a straight phalanx would cut into what it holds. Returns the knuckle.
func wrap_finger(parent: Node3D, y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Vector3:
	var j := wrap_joints(y, r, s0, lens, side, c, h, k)
	digit(parent, j, r, Vector3(j[0].x - c.x, 0.0, j[0].z - c.y).normalized())
	return j[0]

# The same finger, jointed: each phalanx its own piece on a pivot at its joint
# (knuckle, middle joint, last joint), so it can be opened and closed after it
# is built. Each pivot turns about the parent's Y, the axis of what the finger
# was closed round. Returns {knuckle, piv: its three pivots from the knuckle
# out, bend: how far the two finger joints are bent as built (radians), sign:
# which way round Y closes it}; a pose is then
#   piv[0].rotation.y = sign * (how much more closed at the knuckle)
#   piv[i].rotation.y = sign * (bend wanted - bend[i - 1])
func jointed_finger(parent: Node3D, y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Dictionary:
	var j := wrap_joints(y, r, s0, lens, side, c, h, k)
	var up := Vector3(j[0].x - c.x, 0.0, j[0].z - c.y).normalized()
	var jr := [1.04, 1.0, 0.94, 0.86]
	var pivs: Array = []
	var at := parent
	var org := Vector3.ZERO
	for i in 3:
		var p := Node3D.new()
		p.position = j[i] - org
		at.add_child(p)
		pivs.append(p)
		at = p
		org = j[i]
		var a := Vector3.ZERO
		var b: Vector3 = j[i + 1] - j[i]
		var pts: Array
		var rads: Array
		if i < 2:
			pts = [a, a.lerp(b, 0.2), a.lerp(b, 0.8), b]
			rads = [sec(r * jr[i]), sec(r * lerpf(jr[i], jr[i + 1], 0.2) * 0.97),
				sec(r * lerpf(jr[i], jr[i + 1], 0.8) * 0.97), sec(r * jr[i + 1])]
		else:
			pts = [a, a.lerp(b, 0.45)]
			rads = [sec(r * jr[2]), sec(r * 0.9)]
		loft(p, m["fabric"], pts, rads, up)
		if i == 2:
			loft(p, m["tip"], [a.lerp(b, 0.3), a.lerp(b, 0.6), b],
				[Vector2(r, r) * 0.99, Vector2(r, r) * 0.95, Vector2(r, r) * 0.9], up, false, true)
		# the gusset seams down both flanks of the piece
		var t := b.normalized()
		var u := (up - t * up.dot(t)).normalized()
		var thread: Array = []
		thread.resize(pts.size())
		thread.fill(Vector2(0.0008, 0.0008))
		for sgn in [1.0, -1.0]:
			var line: Array = []
			for q in pts.size():
				line.append((pts[q] as Vector3) + t.cross(u) * (rads[q] as Vector2).x * 0.985 * sgn)
			loft(p, m["seam"], line, thread, up)
	var bend: Array = []
	var turn := 0.0
	for i in [1, 2]:
		var d0 := Vector2(j[i].x - j[i - 1].x, j[i].z - j[i - 1].z)
		var d1 := Vector2(j[i + 1].x - j[i].x, j[i + 1].z - j[i].z)
		bend.append(absf(d0.angle_to(d1)))
		turn += d0.angle_to(d1)
	# (Vector2 (x, z): a positive angle_to there is a negative turn about Y)
	return {"knuckle": j[0], "piv": pivs, "bend": bend, "sign": -signf(turn)}

# Where a finger's joints lie, closed round an outline (wrap_finger, jointed_finger).
func wrap_joints(y: float, r: float, s0: float, lens: Array,
		side: float, c: Vector2, h: Vector2, k: float) -> Array:
	var g := r + 0.0015
	var hh := h + Vector2(g, g)
	var kk := k + g
	var s := s0
	var j2: Array[Vector2] = [wrap_at(s, side, c, hh, kk)]
	for l in lens:
		s += float(l)
		j2.append(wrap_at(s, side, c, hh, kk))
	for it in 4:
		for i in 3:
			var worst := 0.0
			for q in 9:
				worst = maxf(worst, r * 0.85 - box_sdf(j2[i].lerp(j2[i + 1], float(q) / 8.0), c, h, k))
			if worst > 0.0:
				j2[i] += (j2[i] - c).normalized() * worst * 0.6
				j2[i + 1] += (j2[i + 1] - c).normalized() * worst * 0.6
	var droop := [0.002, 0.0, -0.002, -0.004]   # the fingers spiral down a touch as they close
	var j: Array = []
	for i in 4:
		j.append(Vector3(j2[i].x, y + droop[i], j2[i].y))
	return j

# A point `s` along a rounded rectangle round the held thing's long axis (Y),
# starting at the middle of one flank and running toward -Z round the front:
# `side` 1 starts on the +X flank, -1 on the -X. Centre `c`, half-size `h`,
# corner `k`.
static func wrap_at(s: float, side: float, c: Vector2, h: Vector2, k: float) -> Vector2:
	var l1 := h.y - k
	var arc := k * PI * 0.5
	var fr := 2.0 * (h.x - k)
	var x: float
	var z: float
	if s <= l1:
		x = h.x
		z = -s
	elif s <= l1 + arc:
		var a := (s - l1) / k
		x = h.x - k + k * cos(a)
		z = -(h.y - k) - k * sin(a)
	elif s <= l1 + arc + fr:
		x = h.x - k - (s - l1 - arc)
		z = -h.y
	elif s <= l1 + 2.0 * arc + fr:
		var a := (s - l1 - arc - fr) / k
		x = -(h.x - k) - k * sin(a)
		z = -(h.y - k) - k * cos(a)
	else:
		x = -h.x
		z = -(h.y - k) + (s - l1 - 2.0 * arc - fr)
	return Vector2(c.x + x * side, c.y + z)

# Signed distance from `p` to a rounded rectangle: negative inside.
static func box_sdf(p: Vector2, c: Vector2, h: Vector2, k: float) -> float:
	var q := (p - c).abs() - (h - Vector2(k, k))
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - k

# A gloved finger through joints `j` (knuckle, two more joints, the tip): fabric
# to the last joint and a leather tip sewn over it, with gusset seams down both
# flanks. Knots a fifth of the way in from each joint keep the phalanges
# straight and the bends tight at the joints, so it reads as bone, not hose.
func digit(parent: Node3D, j: Array, r: float, up: Vector3) -> void:
	var jr := [1.04, 1.0, 0.94, 0.86]          # section at each joint, knuckle to tip
	var pts: Array = []
	var rads: Array = []
	for i in 2:
		var a: Vector3 = j[i]
		var b: Vector3 = j[i + 1]
		pts.append_array([a, a.lerp(b, 0.2), a.lerp(b, 0.8)])
		rads.append_array([sec(r * jr[i]), sec(r * lerpf(jr[i], jr[i + 1], 0.2) * 0.97),
			sec(r * lerpf(jr[i], jr[i + 1], 0.8) * 0.97)])
	var d0: Vector3 = j[2]
	var d1: Vector3 = j[3]
	pts.append_array([d0, d0.lerp(d1, 0.45)])
	rads.append_array([sec(r * jr[2]), sec(r * 0.9)])
	loft(parent, m["fabric"], pts, rads, up)
	# the reinforced tip, a shade proud of the fabric so its seam shows
	loft(parent, m["tip"], [d0.lerp(d1, 0.3), d0.lerp(d1, 0.6), d1],
		[Vector2(r, r) * 0.99, Vector2(r, r) * 0.95, Vector2(r, r) * 0.9], up, false, true)
	# the gusset seams down both flanks, where the back panel meets the palm
	var u := up.normalized()
	var sides: Array = [[], []]
	for i in pts.size() - 1:
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		u = (u - t * u.dot(t)).normalized()
		var off := t.cross(u) * (rads[i] as Vector2).x * 0.985
		sides[0].append(pts[i] + off)
		sides[1].append(pts[i] - off)
	var thread: Array = []
	thread.resize(pts.size() - 1)
	thread.fill(Vector2(0.0008, 0.0008))
	for s in sides:
		loft(parent, m["seam"], s, thread, up)

# A thumb from its root in the palm through the thenar pad, the knuckle and the
# last joint to the tip (`j`, five points): thick and flat at the root, a
# leather tip like the fingers.
func thumb(parent: Node3D, j: Array, r: float, up: Vector3) -> void:
	var mc: Vector3 = j[2]
	var ip: Vector3 = j[3]
	var tip: Vector3 = j[4]
	loft(parent, m["fabric"], [j[0], j[1], mc, mc.lerp(ip, 0.2), mc.lerp(ip, 0.8), ip, ip.lerp(tip, 0.45)],
		[Vector2(r * 1.75, r * 1.35), Vector2(r * 1.45, r * 1.2), sec(r * 1.04), sec(r), sec(r * 0.97),
		sec(r * 0.95), sec(r * 0.9)], up)
	loft(parent, m["tip"], [ip.lerp(tip, 0.3), ip.lerp(tip, 0.6), tip],
		[Vector2(r, r) * 0.99, Vector2(r, r) * 0.95, Vector2(r, r) * 0.9], up, false, true)

static func sec(r: float) -> Vector2:
	return Vector2(r * 1.03, r * 0.94)      # a finger is a little wider than it is deep

# A small domed pad lying on a surface: centre `c`, running along `t`, facing `u`.
func pad(parent: Node3D, mat: Material, c: Vector3, t: Vector3, u: Vector3, length: float, wide: float, thick: float) -> void:
	var d := t.normalized() * length * 0.5
	var r := Vector2(wide, thick)
	loft(parent, mat, [c - d, c - d * 0.5, c, c + d * 0.5, c + d], [r * 0.55, r * 0.9, r, r * 0.9, r * 0.55], u)

# A smooth tube through `pts`: Catmull-Rom between the knots, an elliptical
# section at each (`rads[i].x` across, `.y` along `up`) eased between them and
# carried down the curve on a twist-free frame, with domed ends. Fingers,
# thumbs, the backs of the hands, cuffs and sleeves are all lofts.
func loft(parent: Node3D, mat: Material, pts: Array, rads: Array, up: Vector3, cap0 := true, cap1 := true) -> MeshInstance3D:
	if _i >= _meshes.size():
		_meshes.append(_loft_mesh(pts, rads, up, cap0, cap1))
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[_i]
	_i += 1
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _loft_mesh(pts: Array, rads: Array, up: Vector3, cap0: bool, cap1: bool) -> ArrayMesh:
	const SIDES := 16
	const SUB := 5
	const CAP := 4
	var n := pts.size()
	var cs := PackedVector3Array()
	var rs := PackedVector2Array()
	for i in n - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var pa: Vector3 = pts[maxi(i - 1, 0)]
		var pb: Vector3 = pts[mini(i + 2, n - 1)]
		var ra: Vector2 = rads[i]
		var rb: Vector2 = rads[i + 1]
		for s in SUB:
			var t := float(s) / float(SUB)
			cs.append(a.cubic_interpolate(b, pa, pb, t))
			rs.append(ra.lerp(rb, smoothstep(0.0, 1.0, t)))
	cs.append(pts[n - 1])
	rs.append(rads[n - 1])
	var m := cs.size()
	# carry `up` down the curve without letting it twist
	var ts := PackedVector3Array()
	var us := PackedVector3Array()
	var u := up.normalized()
	for k in m:
		var t := (cs[mini(k + 1, m - 1)] - cs[maxi(k - 1, 0)]).normalized()
		var v := u - t * u.dot(t)
		if v.length() < 0.001:
			v = t.cross(Vector3.RIGHT if absf(t.x) < 0.9 else Vector3.UP)
		u = v.normalized()
		ts.append(t)
		us.append(u)
	# rings as [centre, k, radii, tilt]: `tilt` leans the normal along the
	# tube, for the dome of a cap or the taper of the tube
	var spec: Array = []
	var d0 := minf(rs[0].x, rs[0].y)
	var d1 := minf(rs[m - 1].x, rs[m - 1].y)
	if cap0:
		for c in range(CAP - 1, 0, -1):
			var a := float(c) / float(CAP) * PI * 0.5
			spec.append([cs[0] - ts[0] * d0 * sin(a), 0, rs[0] * cos(a), -tan(a)])
	for k in m:
		var k0 := maxi(k - 1, 0)
		var k1 := mini(k + 1, m - 1)
		var ds := cs[k0].distance_to(cs[k1])
		var dr := 0.0
		if ds > 0.0:
			dr = ((rs[k1].x + rs[k1].y) - (rs[k0].x + rs[k0].y)) * 0.5 / ds
		spec.append([cs[k], k, rs[k], -dr])
	if cap1:
		for c in range(1, CAP):
			var a := float(c) / float(CAP) * PI * 0.5
			spec.append([cs[m - 1] + ts[m - 1] * d1 * sin(a), m - 1, rs[m - 1] * cos(a), tan(a)])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for sp in spec:
		var k: int = sp[1]
		var t := ts[k]
		var up_k := us[k]
		var ac := t.cross(up_k)
		var c: Vector3 = sp[0]
		var r: Vector2 = sp[2]
		var tilt: float = sp[3]
		for s in SIDES:
			var a := TAU * float(s) / float(SIDES)
			var ca := cos(a)
			var sa := sin(a)
			verts.append(c + ac * (ca * r.x) + up_k * (sa * r.y))
			var rn := (ac * (ca / maxf(r.x, 0.0001)) + up_k * (sa / maxf(r.y, 0.0001))).normalized()
			norms.append((rn + t * tilt).normalized())
	var rings := spec.size()
	var idx := PackedInt32Array()
	for i in rings - 1:
		for s in SIDES:
			var a := i * SIDES + s
			var b := i * SIDES + (s + 1) % SIDES
			idx.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])
	if cap0:
		var p := verts.size()
		verts.append(cs[0] - ts[0] * d0)
		norms.append(-ts[0])
		for s in SIDES:
			idx.append_array([p, (s + 1) % SIDES, s])
	if cap1:
		var p := verts.size()
		var base := (rings - 1) * SIDES
		verts.append(cs[m - 1] + ts[m - 1] * d1)
		norms.append(ts[m - 1])
		for s in SIDES:
			idx.append_array([p, base + s, base + (s + 1) % SIDES])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

