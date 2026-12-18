extends RefCounted
# THE HOST's body: one skinned mesh over a thirty-one-bone skeleton, built with
# the soldier's own shape vocabulary (soldier.gd: lofted tubes, superquadrics)
# and two shapes of its own (_sheet, a membrane; _fan, rays webbed with one).
#
# Two of them in one body, and neither owns it: nothing here is worn. Mission
# is a winged queen grown through Dr. Racquel from behind, and the two have no
# edge between them. All of his body is one surface ("body"), and every point
# of it knows how far it is hers (_hers): her dark lacquer has his back, his
# flanks, his legs from the knee down and the backs of them, his arms to the
# elbow and all of his head but the front of it, and where it stops it stops in tongues, reaching round his ribs and down
# his forearms and in over his cheeks, her light in the line where they end
# (host.gd BODY_SHADER frays that line). What is still his is the front of
# him: a face gone to a mask - no mouth, the eyes two slanted hollows with her
# light looking out of them - the throat, the breast with her heart in it,
# the forearms and the long hands. Out of that one body she comes to points of
# ivory ("plate"): a crown of blades from his skull, the middle one keeled down
# his brow; thorns at the shoulders and knees; claws; spurs. Her forewings
# stand behind his head as a collar and her hindwings hang from his shoulder
# blades as a mantle ("veil"); her spine runs down his back and out behind as
# the tail, carried like a sceptre. From behind you meet only her, and her six
# eyes in the back of his head.
#
# Body space: feet on y = 0, facing -Z (as the soldiers do). Every bone's frame
# lines up with the body's at rest; limbs hang down -Y and the tail runs out
# behind along +Z.

const Soldier = preload("res://scripts/soldier.gd")

enum { ROOT, LOIN, RIBS, THROAT, SKULL, ARM_R, FORE_R, CLAW_R, ARM_L, FORE_L, CLAW_L,
	LEG_R, SHANK_R, HEEL_R, LEG_L, SHANK_L, HEEL_L, TAIL }
const TAIL_N := 8
const VEIL := TAIL + TAIL_N     # her forewings, the collar: the right, the left
const WING := VEIL + 2          # her hindwings, the mantle: the right one's inner edge and its outer, then the left's
const BONES := WING + 4
const UPPER := 0.62            # shoulder to elbow
const FOREARM := 0.6           # elbow to wrist
const THIGH := 0.92
const SHIN := 0.92
const ANKLE := 0.1             # the ankle over the sole
const TAIL_SEG := 0.34
const HIP := 1.98              # the pelvis at rest
const SHOULDER := 0.33         # the shoulder joints out from the middle
const WING_LEN := 2.15         # the mantle, root to hem
# each bone's rest position in its parent
const OFFSET := [Vector3(0.0, HIP, 0.0), Vector3(0.0, 0.3, 0.0), Vector3(0.0, 0.36, 0.0),
	Vector3(0.0, 0.42, -0.02), Vector3(0.0, 0.2, 0.0),
	Vector3(SHOULDER, 0.28, 0.0), Vector3(0.0, -UPPER, 0.0), Vector3(0.0, -FOREARM, 0.0),
	Vector3(-SHOULDER, 0.28, 0.0), Vector3(0.0, -UPPER, 0.0), Vector3(0.0, -FOREARM, 0.0),
	Vector3(0.13, -0.04, 0.0), Vector3(0.0, -THIGH, 0.0), Vector3(0.0, -SHIN, 0.0),
	Vector3(-0.13, -0.04, 0.0), Vector3(0.0, -THIGH, 0.0), Vector3(0.0, -SHIN, 0.0),
	Vector3(0.0, -0.02, 0.14), Vector3(0.0, 0.0, TAIL_SEG), Vector3(0.0, 0.0, TAIL_SEG), Vector3(0.0, 0.0, TAIL_SEG),
	Vector3(0.0, 0.0, TAIL_SEG), Vector3(0.0, 0.0, TAIL_SEG), Vector3(0.0, 0.0, TAIL_SEG), Vector3(0.0, 0.0, TAIL_SEG),
	Vector3(0.07, 0.36, 0.13), Vector3(-0.07, 0.36, 0.13),
	Vector3(0.19, 0.28, 0.15), Vector3(0.19, 0.28, 0.15), Vector3(-0.19, 0.28, 0.15), Vector3(-0.19, 0.28, 0.15)]
const PARENT := [-1, ROOT, LOIN, RIBS, THROAT, RIBS, ARM_R, FORE_R, RIBS, ARM_L, FORE_L,
	ROOT, LEG_R, SHANK_R, ROOT, LEG_L, SHANK_L,
	ROOT, TAIL, TAIL + 1, TAIL + 2, TAIL + 3, TAIL + 4, TAIL + 5, TAIL + 6,
	RIBS, RIBS, RIBS, RIBS, RIBS, RIBS]
const NAMES := ["root", "loin", "ribs", "throat", "skull", "arm_r", "fore_r", "claw_r", "arm_l", "fore_l", "claw_l",
	"leg_r", "shank_r", "heel_r", "leg_l", "shank_l", "heel_l",
	"tail0", "tail1", "tail2", "tail3", "tail4", "tail5", "tail6", "tail7",
	"veil_r", "veil_l", "wing_ri", "wing_ro", "wing_li", "wing_lo"]

static var _built := {}

# Each bone's rest position in body space.
static func rests() -> Array:
	var out: Array = []
	for i in BONES:
		var p: int = PARENT[i]
		out.append((OFFSET[i] as Vector3) + (out[p] as Vector3 if p >= 0 else Vector3.ZERO))
	return out

static func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in BONES:
		sk.add_bone(NAMES[i])
	for i in BONES:
		if int(PARENT[i]) >= 0:
			sk.set_bone_parent(i, PARENT[i])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, OFFSET[i]))
		sk.set_bone_pose_position(i, OFFSET[i])
	return sk

# The mesh (built once and shared): {"mesh": ArrayMesh, "slots": [slot per surface]}.
static func mesh() -> Dictionary:
	if not _built.is_empty():
		return _built
	var b = Soldier.new()
	b.rest = rests()
	_legs(b)
	_trunk(b)
	_arms(b)
	_head(b)
	_detail(b)
	_veil(b)
	_mantle(b)
	_tail(b)
	var parts: Dictionary = b.finish()
	var m := ArrayMesh.new()
	var slots: Array = []
	for slot in parts:
		var arrays: Array = parts[slot]
		if slot == "body":
			# every point of the one body told how far it is hers, in its colour
			# (red), and which way her tongues run there (green)
			var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var cols := PackedColorArray()
			cols.resize(vs.size())
			for i in vs.size():
				var h := _hers(vs[i])
				cols[i] = Color(h.x, h.y, 0.0, 1.0)
			arrays[Mesh.ARRAY_COLOR] = cols
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		slots.append(slot)
	_built = {"mesh": m, "slots": slots}
	return _built

# How far round from the front (degrees, each side) he is still himself, at
# each height from the hips up: the belly, widening to the breast, in again at
# the throat, the face, and closed over the brow.
const HIS := [[1.98, 52.0], [2.1, 60.0], [2.3, 62.0], [2.5, 58.0], [2.75, 54.0], [2.92, 60.0], [3.0, 50.0], [3.06, 40.0],
	[3.2, 34.0], [3.26, 36.0], [3.33, 41.0], [3.415, 46.0], [3.47, 40.0], [3.51, 24.0], [3.545, -16.0]]

# A point of the body at rest: (how far it is hers, 0 his .. 1 hers; which way
# her tongues run there, 0 round him, 1 along the limb).
static func _hers(p: Vector3) -> Vector2:
	var ax := absf(p.x)
	if p.z > 0.3 and p.y < 2.3:
		return Vector2(1.0, 1.0)                                # the tail
	if ax > 0.27 and p.y < 3.15:
		return Vector2(smoothstep(1.85, 2.35, p.y), 1.0)        # an arm: hers to the elbow, his below it
	if p.y < 1.95:
		# the legs: hers, but for the front of the hips and thighs, where he shows
		# through to above the knee
		var lh := lerpf(-30.0, 44.0, smoothstep(1.25, 1.9, p.y))
		var la := rad_to_deg(atan2(maxf(ax - 0.13, 0.0), -p.z))
		return Vector2(smoothstep(lh - 26.0, lh + 26.0, la), 0.0)
	var half: float = HIS[HIS.size() - 1][1]
	if p.y <= float(HIS[0][0]):
		half = HIS[0][1]
	else:
		for i in HIS.size() - 1:
			if p.y <= float(HIS[i + 1][0]):
				half = lerpf(HIS[i][1], HIS[i + 1][1], (p.y - float(HIS[i][0])) / (float(HIS[i + 1][0]) - float(HIS[i][0])))
				break
	var z0 := -0.02 * smoothstep(2.9, 3.1, p.y)
	var ang := rad_to_deg(atan2(ax, -(p.z - z0)))
	var band := lerpf(26.0, 12.0, smoothstep(2.95, 3.25, p.y))     # her tongues: long round the ribs, short on the face
	return Vector2(smoothstep(half - band, half + band, ang), 0.0)

# ------------------------------------------------------------ her shapes ----

# A membrane: a grid of points (rows of equal length), seen from both sides
# where its material is. `wts` is one {bone: weight} for all of it, or one per
# point. Its texture runs `ucells` across and 0..1 from the first row to the last.
static func _sheet(b, slot: String, grid: Array, wts, ucells := 1.0) -> void:
	var rows := grid.size()
	var cols: int = (grid[0] as Array).size()
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var per: Array = []
	var one: Array = Soldier._bw(wts) if wts is Dictionary else []
	for r in rows:
		for c in cols:
			var dr: Vector3 = (grid[mini(r + 1, rows - 1)][c] as Vector3) - (grid[maxi(r - 1, 0)][c] as Vector3)
			var dc: Vector3 = (grid[r][mini(c + 1, cols - 1)] as Vector3) - (grid[r][maxi(c - 1, 0)] as Vector3)
			var n := dr.cross(dc)
			v.append(grid[r][c])
			nm.append(n.normalized() if n.length() > 1e-10 else Vector3.BACK)
			uv.append(Vector2(float(c) / float(cols - 1) * ucells, float(r) / float(rows - 1)))
			per.append(one if wts is Dictionary else Soldier._bw(wts[r][c]))
	for r in rows - 1:
		for c in cols - 1:
			var a := r * cols + c
			var d := a + cols
			idx.append_array([a, a + 1, d, a + 1, d + 1, d])
	b._emit(slot, b.frame, v, nm, uv, idx, null, per)

# A point `f` of the way out along a ray from `o`: it starts `r0` out and bows
# toward `lean`.
static func _ray(o: Vector3, d: Vector3, ln: float, f: float, lean: Vector3, bow: float, r0: float) -> Vector3:
	var x := r0 + f * ln
	return o + d * x + lean * (bow * x * x)

# A wing: ivory rays out of `o` (each its own way, length and bones), her veil
# webbed between them as far as `web` of the way out, sagging by `sag` between
# one ray and the next.
static func _fan(b, o: Vector3, dirs: Array, lens: Array, wts: Array, web: float, sag: float, lean: Vector3, bow: float,
		r0: float, thick: float) -> void:
	var n := dirs.size()
	for i in n:
		var pts: Array = []
		var rads: Array = []
		var ww: Array = []
		for k in 5:
			var f := float(k) / 4.0
			pts.append(_ray(o, dirs[i], lens[i], f, lean, bow, r0))
			var r := thick * lerpf(1.0, 0.1, pow(f, 0.8))
			rads.append(Vector2(r, r))
			ww.append(wts[i])
		b.tube("plate", pts, rads, lean, ww, 2.0, true, false, 8, 2)
		for f: float in [0.34, 0.63]:
			b.ball("bone", thick * lerpf(1.0, 0.1, pow(f, 0.8)) * 1.45, _ray(o, dirs[i], lens[i], f, lean, bow, r0), wts[i])
	const SUB := 6
	const ROWS := 12
	var grid: Array = []
	var wg: Array = []
	for r in ROWS:
		var row: Array = []
		var wr: Array = []
		for i in n - 1:
			for q in SUB + (1 if i == n - 2 else 0):
				var t := float(q) / float(SUB)
				var d := (dirs[i] as Vector3).lerp(dirs[i + 1], t).normalized()
				var ln := lerpf(lens[i], lens[i + 1], t) * web * (1.0 - sag * sin(PI * t))
				row.append(_ray(o, d, ln, float(r) / float(ROWS - 1), lean, bow, r0))
				wr.append(Soldier._wlerp(wts[i], wts[i + 1], t))
		grid.append(row)
		wg.append(wr)
	_sheet(b, "veil", grid, wg, float(n - 1))

# A trunk loft's half-widths and centre at a height: (across, deep, centre z).
static func _at_y(ys: Array, rs: Array, zs: Array, y: float) -> Vector3:
	var i := 0
	while i < ys.size() - 2 and y > float(ys[i + 1]):
		i += 1
	var f := clampf((y - float(ys[i])) / (float(ys[i + 1]) - float(ys[i])), 0.0, 1.0)
	var r := (rs[i] as Vector2).lerp(rs[i + 1], smoothstep(0.0, 1.0, f))
	return Vector3(r.x, r.y, lerpf(zs[i], zs[i + 1], f))

# The front of his chest at (x, y), `out` proud of it: found on the chest's own loft.
static func _chest(x: float, y: float, out: float) -> Vector3:
	var P := _chest_pts()
	var q := _on_loft(P, CHEST_R, 2.3, x, y)
	var at: Array = _loft_frame(P, CHEST_R, 2.3, q.x, q.y)
	return (at[0] as Vector3) + (at[1] as Vector3) * out

static func _chest_pts() -> Array:
	var cp: Array = []
	for i in CHEST_Y.size():
		cp.append(Vector3(0.0, CHEST_Y[i], CHEST_Z[i]))
	return cp

static func _trunk_w(y: float) -> Dictionary:
	if y < 2.1:
		return {ROOT: 0.5, LOIN: 0.5}
	if y < 2.4:
		return {LOIN: 1.0}
	if y < 2.52:
		return {LOIN: 0.6, RIBS: 0.4}
	return {RIBS: 1.0}

# ------------------------------------------------------------------ legs ----

static func _legs(b) -> void:
	for s: float in [1.0, -1.0]:
		var th: int = LEG_R if s > 0.0 else LEG_L
		var sh := th + 1
		var ft := th + 2
		var x := 0.13 * s
		var T := {th: 1.0}
		var S := {sh: 1.0}
		var F := {ft: 1.0}
		var K := {th: 0.5, sh: 0.5}
		b.body(th)
		# hip to ankle in one long run, the knee bending inside it: a dancer's
		# leg, with a calf to it (hers, all of it)
		b.tube("body", [Vector3(x * 0.8, 2.03, 0.0), Vector3(x, 1.88, 0.0), Vector3(x * 1.02, 1.66, -0.004),
				Vector3(x, 1.42, -0.01), Vector3(x, 1.2, -0.012), Vector3(x, 1.08, -0.016), Vector3(x, 1.0, -0.02),
				Vector3(x, 0.92, -0.012), Vector3(x, 0.74, 0.008), Vector3(x, 0.52, 0.01), Vector3(x, 0.3, 0.004),
				Vector3(x, 0.14, 0.0)],
			[Vector2(0.13, 0.136), Vector2(0.122, 0.128), Vector2(0.106, 0.112), Vector2(0.09, 0.096),
				Vector2(0.076, 0.081), Vector2(0.07, 0.074), Vector2(0.068, 0.072), Vector2(0.066, 0.072),
				Vector2(0.07, 0.08), Vector2(0.06, 0.068), Vector2(0.05, 0.055), Vector2(0.044, 0.048)],
			Vector3.FORWARD, [T, T, T, T, T, {th: 0.75, sh: 0.25}, K, {th: 0.25, sh: 0.75}, S, S, S, {sh: 0.6, ft: 0.4}],
			2.2, false, false, 20)
		# the knee: one ivory thorn, rising
		b.tube("plate", [Vector3(x, 0.97, -0.066), Vector3(x, 1.06, -0.088), Vector3(x, 1.18, -0.102)],
			[Vector2(0.03, 0.016), Vector2(0.02, 0.01), Vector2(0.002, 0.002)], Vector3.FORWARD, [K, K, K], 2.4, true, false, 8, 2)
		# a long arched foot on the ball of it, the toe drawn out to an ivory
		# point, and under the raised heel a spur
		b.body(ft)
		b.tube("body", [Vector3(x, 0.14, 0.02), Vector3(x, 0.09, -0.05), Vector3(x, 0.045, -0.16), Vector3(x, 0.027, -0.27)],
			[Vector2(0.046, 0.046), Vector2(0.05, 0.04), Vector2(0.048, 0.026), Vector2(0.03, 0.014)],
			Vector3.UP, [{sh: 0.3, ft: 0.7}, F, F, F], 2.4, true, false, 12)
		b.tube("plate", [Vector3(x, 0.027, -0.26), Vector3(x, 0.018, -0.33), Vector3(x, 0.012, -0.4)],
			[Vector2(0.031, 0.015), Vector2(0.02, 0.01), Vector2(0.002, 0.002)], Vector3.UP, [F, F, F], 2.4, false, false, 10, 2)
		b.rbox("body", Vector3(0.066, 0.066, 0.076), Vector3(x, 0.07, 0.035), Vector3.ZERO, 2.5, F)
		b.tube("plate", [Vector3(x, 0.075, 0.06), Vector3(x, 0.03, 0.092), Vector3(x, 0.0, 0.098)],
			[Vector2(0.015, 0.015), Vector2(0.008, 0.008), Vector2(0.002, 0.002)], Vector3.FORWARD, [F, F, F], 2.0, true, false, 8, 2)

# ----------------------------------------------------------------- trunk ----

# His chest and waist as their lofts have them (height, half-widths, centre).
const CHEST_Y := [2.5, 2.62, 2.74, 2.86, 2.96, 3.0]
const CHEST_R := [Vector2(0.17, 0.11), Vector2(0.215, 0.14), Vector2(0.24, 0.152), Vector2(0.236, 0.148), Vector2(0.19, 0.124),
	Vector2(0.115, 0.09)]
const CHEST_Z := [0.004, -0.004, -0.008, -0.004, 0.004, 0.008]
const WAIST_Y := [1.94, 2.08, 2.22, 2.34, 2.46, 2.57]
const WAIST_R := [Vector2(0.16, 0.112), Vector2(0.138, 0.095), Vector2(0.114, 0.086), Vector2(0.11, 0.084), Vector2(0.142, 0.1),
	Vector2(0.2, 0.132)]
const WAIST_Z := [0.0, 0.004, 0.01, 0.012, 0.006, 0.0]

static func _trunk(b) -> void:
	var P := {ROOT: 1.0}
	var R := {RIBS: 1.0}
	b.body(ROOT)
	b.rbox("body", Vector3(0.34, 0.2, 0.22), Vector3(0.0, 1.99, 0.0), Vector3.ZERO, 3.0, P)
	# the waist, drawn in to a wasp's
	var wp: Array = []
	var ww: Array = []
	for i in WAIST_Y.size():
		wp.append(Vector3(0.0, WAIST_Y[i], WAIST_Z[i]))
		ww.append(_trunk_w(WAIST_Y[i]))
	b.body(LOIN)
	b.tube("body", wp, WAIST_R, Vector3.FORWARD, ww, 2.3, true, false, 26)
	# the chest: a man's
	b.body(RIBS)
	b.tube("body", _chest_pts(), CHEST_R, Vector3.FORWARD, [{LOIN: 0.4, RIBS: 0.6}, R, R, R, R, {RIBS: 0.6, THROAT: 0.4}],
		2.3, false, true, 26)
	# three of her fingers a side closed on him, round from his back among her
	# tongues: dark, standing off him, each ending in a claw of ivory near her heart
	for s: float in [1.0, -1.0]:
		for k in 3:
			var y0 := 2.69 + 0.095 * float(k)
			var g := _at_y(CHEST_Y, CHEST_R, CHEST_Z, y0)
			var tip: float = [0.075, 0.09, 0.115][k]
			var fp: Array = []
			for j in 6:
				var f := float(j) / 5.0
				fp.append(_chest(s * lerpf(g.x * 0.93, tip, f), y0 - 0.035 * f * f, 0.008))
			b.tube("shell", [fp[0], fp[1], fp[2], fp[3], fp[4]],
				[Vector2(0.012, 0.012), Vector2(0.011, 0.011), Vector2(0.0095, 0.0095), Vector2(0.008, 0.008), Vector2(0.0065, 0.0065)],
				Vector3.UP, [R, R, R, R, R], 2.0, true, false, 8, 2)
			b.tube("plate", [fp[4], fp[4].lerp(fp[5], 0.5), fp[5]], [Vector2(0.0065, 0.0065), Vector2(0.005, 0.005), Vector2(0.001, 0.001)],
				Vector3.UP, [R, R, R], 2.0, false, false, 8, 2)
	# her heart, where his was: a tall almond opened in the breastbone, lipped
	# with ivory, the knot of her beating in it, and her cords running up his throat
	var my := [2.62, 2.67, 2.72, 2.78, 2.84, 2.89, 2.925]
	var mw := [0.003, 0.026, 0.04, 0.045, 0.038, 0.022, 0.003]
	var mp: Array = []
	var mr: Array = []
	var mt: Array = []
	for k in my.size():
		mp.append(_chest(0.0, my[k], 0.006))
		mr.append(Vector2(mw[k], 0.01))
		mt.append(R)
	b.tube("flesh", mp, mr, Vector3.FORWARD, mt, 2.0, true, true, 12, 2)
	for s: float in [1.0, -1.0]:
		var rp: Array = []
		var rr: Array = []
		for k in my.size():
			var f := sin(PI * float(k) / float(my.size() - 1))
			rp.append(_chest(s * (float(mw[k]) + 0.003), my[k], 0.011))
			rr.append(Vector2(0.0025 + 0.0045 * f, 0.0025 + 0.0045 * f))
		b.tube("bone", rp, rr, Vector3.FORWARD, mt, 2.0, true, true, 8, 2)
		b.tube("vein", [_chest(s * 0.012, 2.9, 0.008), _chest(s * 0.028, 2.95, 0.007), Vector3(s * 0.04, 3.0, -0.088), Vector3(s * 0.046, 3.08, -0.078)],
			[Vector2(0.004, 0.004), Vector2(0.0035, 0.0035), Vector2(0.003, 0.003), Vector2(0.002, 0.002)], Vector3.RIGHT,
			[R, R, {RIBS: 0.6, THROAT: 0.4}, {THROAT: 1.0}], 2.0, true, true, 6, 2)
	b.ball("vein", 0.036, _chest(0.0, 2.775, -0.008), R)
	# the pendant, still on its chain round his neck, lying over the top of it
	for s: float in [1.0, -1.0]:
		b.tube("metal", [Vector3(s * 0.075, 3.0, -0.07), Vector3(s * 0.05, 2.975, -0.118), Vector3(s * 0.012, 2.955, -0.132)],
			[Vector2(0.0025, 0.0025), Vector2(0.0025, 0.0025), Vector2(0.0025, 0.0025)], Vector3.RIGHT, [R, R, R], 2.0, false, false, 6, 1)
	b.rbox("metal", Vector3(0.032, 0.04, 0.008), Vector3(0.0, 2.94, -0.137), Vector3(8.0, 0.0, 0.0), 2.4, R)
	# a thorn of ivory out of each shoulder
	for s: float in [1.0, -1.0]:
		var arm: int = ARM_R if s > 0.0 else ARM_L
		var Y := {RIBS: 0.4, arm: 0.6}
		b.tube("plate", [Vector3(s * 0.35, 3.03, 0.0), Vector3(s * 0.42, 3.09, 0.008), Vector3(s * 0.48, 3.18, 0.02)],
			[Vector2(0.018, 0.022), Vector2(0.01, 0.012), Vector2(0.002, 0.002)], Vector3.FORWARD, [Y, Y, Y], 2.2, true, false, 8, 2)
	# down his back she lies: her vertebrae in a column of ivory almonds from
	# the nape to the tail, her light running under them
	var bp: Array = []
	var br: Array = []
	var bw: Array = []
	for k in 11:
		var y := 2.02 + float(k) * 0.095
		var g: Vector3 = _at_y(WAIST_Y, WAIST_R, WAIST_Z, y) if y < 2.55 else _at_y(CHEST_Y, CHEST_R, CHEST_Z, y)
		var zb := g.z + g.y
		b.rbox("bone", Vector3(0.05, 0.082, 0.034), Vector3(0.0, y, zb + 0.012), Vector3(8.0, 0.0, 0.0), 2.0, _trunk_w(y))
		bp.append(Vector3(0.0, y, zb + 0.004))
		br.append(Vector2(0.009, 0.006))
		bw.append(_trunk_w(y))
	b.tube("vein", bp, br, Vector3.BACK, bw, 2.0, true, true, 6, 2)
	# and where her wings root, between his shoulder blades, a swell of her
	b.rbox("body", Vector3(0.5, 0.2, 0.09), Vector3(0.0, 2.95, 0.13), Vector3(8.0, 0.0, 0.0), 2.6, R)

# ------------------------------------------------------------------ arms ----

static func _arms(b) -> void:
	for s: float in [1.0, -1.0]:
		var ua: int = ARM_R if s > 0.0 else ARM_L
		var fa := ua + 1
		var ha := ua + 2
		var x := SHOULDER * s
		var U := {ua: 1.0}
		var A := {fa: 1.0}
		var H := {ha: 1.0}
		var E := {ua: 0.5, fa: 0.5}
		b.body(ua)
		# The mantle grows over the arm, a flexible root tied to the ribs,
		# then three separate scutes that follow the humerus.
		var joint := {RIBS: .63, ua: .37}
		b.tube("body",[Vector3(.15*s,2.97,.019),Vector3(.238*s,2.96,.02),Vector3(.309*s,2.922,.014),
			Vector3(x,2.819,0)],[Vector2(.076,.07),Vector2(.091,.089),Vector2(.115,.106),Vector2(.085,.081)],
			Vector3.FORWARD,[{RIBS:1.0},joint,U,U],2.18,true,true,16,3)
		for i in 3:
			var y:=2.97-i*.088
			var width:=.122-i*.013
			b.tube("shell",[Vector3(x-.076*s,y+.012,0),Vector3(x+.012*s,y,.005),
				Vector3(x+width*s,y-.066,.031),Vector3(x+(width+.045)*s,y-.127,.068)],
				[Vector2(.043,.058),Vector2(.066,width),Vector2(.042,width*.66),Vector2(.003,.004)],
				Vector3.FORWARD,[U,U,U,U],2.15,true,true,12,3)
		for i in 2:
			var y:=2.242-i*.14
			b.tube("shell",[Vector3(x,y,0),Vector3(x+.037*s,y-.071,.02),Vector3(x+.12*s,y-.3,.11)],
				[Vector2(.047,.061),Vector2(.046,.05),Vector2(.003,.003)],Vector3.FORWARD,[A,A,A],2.0,true,true,12,3)
		# a long arm: hers at the shoulder, his by the wrist (_hers)
		b.tube("body", [Vector3(x * 0.92, 2.98, 0.0), Vector3(x, 2.86, 0.0), Vector3(x, 2.64, 0.0), Vector3(x, 2.44, 0.004),
				Vector3(x, 2.34, 0.008), Vector3(x, 2.28, 0.008), Vector3(x, 2.18, 0.004), Vector3(x, 2.0, 0.0),
				Vector3(x, 1.84, 0.0), Vector3(x, 1.73, 0.0)],
			[Vector2(0.1, 0.1), Vector2(0.092, 0.094), Vector2(0.074, 0.076), Vector2(0.06, 0.062), Vector2(0.054, 0.056),
				Vector2(0.052, 0.054), Vector2(0.052, 0.054), Vector2(0.046, 0.048), Vector2(0.039, 0.041), Vector2(0.034, 0.03)],
			Vector3.FORWARD, [{RIBS: 0.35, ua: 0.65}, U, U, U, {ua: 0.6, fa: 0.4}, {ua: 0.4, fa: 0.6}, A, A, A, {fa: 0.5, ha: 0.5}],
			2.2, false, false, 20)
		b.tube("plate", [Vector3(x, 2.31, 0.044), Vector3(x, 2.3, 0.09), Vector3(x, 2.25, 0.15)],
			[Vector2(0.018, 0.022), Vector2(0.011, 0.013), Vector2(0.002, 0.002)], Vector3.UP, [E, E, E], 2.0, true, false, 8, 2)   # the elbow: a thorn
		# the hand: his, bare: a narrow palm and four long fingers, curled a
		# little, each ending in her claw
		b.body(ha)
		b.rbox("body", Vector3(0.03, 0.12, 0.08), Vector3(x, 1.66, 0.0), Vector3.ZERO, 3.0, H)
		var dzs := [-0.032, -0.011, 0.011, 0.032]
		var lens := [0.36, 0.4, 0.38, 0.32]
		for f in 4:
			var dz: float = dzs[f]
			var ln: float = lens[f]
			var base := Vector3(x, 1.61, dz)
			b.tube("body", [base, base + Vector3(0.0, -ln * 0.4, -0.01), base + Vector3(0.0, -ln * 0.74, -0.04)],
				[Vector2(0.012, 0.013), Vector2(0.0105, 0.011), Vector2(0.0085, 0.0085)], Vector3.FORWARD, [H, H, H], 2.0, true, false, 8, 2)
			b.tube("plate", [base + Vector3(0.0, -ln * 0.72, -0.038), base + Vector3(0.0, -ln, -0.085)],
				[Vector2(0.0088, 0.0088), Vector2(0.0015, 0.0015)], Vector3.FORWARD, [H, H], 2.0, false, false, 6, 2)
		var tb := Vector3(x - s * 0.013, 1.655, -0.038)
		b.tube("body", [tb, tb + Vector3(-s * 0.01, -0.07, -0.03), tb + Vector3(-s * 0.01, -0.14, -0.05)],
			[Vector2(0.012, 0.012), Vector2(0.009, 0.009), Vector2(0.003, 0.003)], Vector3.FORWARD, [H, H, H], 2.0, true, false, 8, 2)

# ------------------------------------------------------------------ head ----

# His head. The front of it is still his, and has gone to a mask: a long slim
# face with a pointed chin and no mouth (he hums), a thin ridge of a nose, and
# the eyes two slanted
# almond hollows with a slit of her light in each: she looks out of him. The
# rest of the head and the neck are hers (_hers), her tongues reaching in over
# his cheeks, and her own six eyes in the back of it.
static func _head(b) -> void:
	var N := {THROAT: 1.0}
	var K := {SKULL: 1.0}
	b.body(THROAT)
	b.tube("body", NECK_PTS, NECK_RADS, Vector3.FORWARD, [{RIBS: 0.7, THROAT: 0.3}, N, N, {THROAT: 0.5, SKULL: 0.5}, K], NECK_N, false, false, 22)
	# a man's head (soldier.gd _head, 1.7 times the size), slim, the jaw
	# narrowing to a pointed chin (HEAD_PTS, HEAD_RADS)
	b.body(SKULL)
	var hw: Array = []
	for i in HEAD_PTS.size():
		hw.append(K)
	b.tube("body", HEAD_PTS, HEAD_RADS, Vector3.FORWARD, hw, HEAD_N, true, true, 30, 3)
	# the nose: one thin low ridge, no more
	var nose: Array = []
	for q: Array in [[3.445, 0.002], [3.41, 0.008], [3.375, 0.016], [3.35, 0.02], [3.336, 0.004]]:
		nose.append(_on_face(0.0, q[0]) + Vector3(0.0, 0.0, -float(q[1])))
	b.tube("body", nose, [Vector2(0.005, 0.005), Vector2(0.006, 0.007), Vector2(0.0065, 0.008), Vector2(0.006, 0.006), Vector2(0.002, 0.002)],
		Vector3.FORWARD, [K, K, K, K, K], 2.0, true, true, 10, 2)
	for s: float in [1.0, -1.0]:
		# the eye: a slanted almond hollow, and her light in a slit across it
		_feature(b, "dark", Vector3(0.066, 0.025, 0.02), s * 0.054, 3.416, 0.0012, s * 14.0, 1.6, K)
		_feature(b, "vein", Vector3(0.042, 0.005, 0.006), s * 0.054, 3.416, 0.0028, s * 14.0, 2.0, K)
		# Cracks follow the cheek planes and run down into the collar.
		var jaw:Array=[]
		for p in [[.079,3.40],[.093,3.371],[.066,3.343],[.048,3.304],[.03,3.268]]:
			jaw.append(_on_face(s*p[0],p[1])+Vector3.FORWARD*.002)
		b.tube("shell",jaw,[Vector2.ONE*.002,Vector2.ONE*.008,Vector2.ONE*.006,Vector2.ONE*.004,Vector2.ONE*.001],
			Vector3.FORWARD,[K,K,K,K,K],2.0,true,true,8,2)
		_feature(b,"socket",Vector3(.072,.012,.013),s*.054,3.435,.002,s*18,1.8,K)
	# her eyes, in the back of his head
	for k in 3:
		for sg: float in [1.0, -1.0]:
			var at: Array = _loft_frame(HEAD_PTS, HEAD_RADS, HEAD_N, 3.5 + 0.8 * float(k), deg_to_rad(180.0 + sg * (20.0 - 3.0 * float(k))))
			b.ball("eye", 0.012, (at[0] as Vector3) + (at[1] as Vector3) * 0.004, K)
	_crown(b, K)

# His skin at (x, y), seen from the front (on the skull's loft).
static func _on_face(x: float, y: float) -> Vector3:
	var q := _on_loft(HEAD_PTS, HEAD_RADS, HEAD_N, x, y)
	return _loft_at(HEAD_PTS, HEAD_RADS, HEAD_N, q.x, q.y)

# Where on a loft's front (x, y) lies: (station, radians round).
static func _on_loft(P: Array, R: Array, pw: float, x: float, y: float) -> Vector2:
	var s := float(P.size() - 1) * 0.5
	var lam := 0.0
	for it in 3:
		var lo := 0.0
		var hi := float(P.size() - 1)
		for k in 20:
			var mid := (lo + hi) * 0.5
			if _loft_at(P, R, pw, mid, lam).y < y:
				lo = mid
			else:
				hi = mid
		s = (lo + hi) * 0.5
		var l0 := -1.3
		var l1 := 1.3
		for k in 20:
			var mid := (l0 + l1) * 0.5
			if _loft_at(P, R, pw, s, mid).x < x:
				l0 = mid
			else:
				l1 = mid
		lam = (l0 + l1) * 0.5
	return Vector2(s, lam)

# A flat feature of the face (`size` across, up, deep) laid on his skin at
# (x, y), its front `out` proud of it, turned `roll` degrees in the face.
static func _feature(b, slot: String, size: Vector3, x: float, y: float, out: float, roll: float, n: float, w: Dictionary) -> void:
	var p := _on_face(x, y)
	b.rbox(slot, size, p + Vector3(0.0, 0.0, size.z * 0.5 - out), Vector3(0.0, 0.0, roll), n, w)

# His skull and his neck exactly as _head lofts them (soldier.gd tube: the
# centres through the points, each ring square to the line through them, a
# superellipse of the loft's power), so what is laid on him lies on his skin
# wherever it bends.
# (A man's proportions: the skull no wider than the face under it, the eyes
# halfway between the chin and the crown, the jaw tapering evenly to the chin.)
const HEAD_PTS := [Vector3(0.0, 3.222, -0.1), Vector3(0.0, 3.245, -0.09), Vector3(0.0, 3.28, -0.07), Vector3(0.0, 3.335, -0.038),
	Vector3(0.0, 3.41, -0.012), Vector3(0.0, 3.47, -0.002), Vector3(0.0, 3.525, 0.008), Vector3(0.0, 3.555, 0.014)]
const HEAD_RADS := [Vector2(0.012, 0.014), Vector2(0.036, 0.038), Vector2(0.074, 0.084), Vector2(0.1, 0.122), Vector2(0.116, 0.142),
	Vector2(0.12, 0.148), Vector2(0.1, 0.13), Vector2(0.055, 0.07)]
const HEAD_N := 2.6
const NECK_PTS := [Vector3(0.0, 2.96, 0.0), Vector3(0.0, 3.03, -0.01), Vector3(0.0, 3.12, -0.02), Vector3(0.0, 3.22, -0.026),
	Vector3(0.0, 3.3, -0.024)]
const NECK_RADS := [Vector2(0.1, 0.092), Vector2(0.072, 0.07), Vector2(0.062, 0.06), Vector2(0.06, 0.06), Vector2(0.066, 0.068)]
const NECK_N := 2.1

static func _spw(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)

# A loft's centre line at `s` (station index, fractional).
static func _loft_c(P: Array, s: float) -> Vector3:
	var i := clampi(int(floor(s)), 0, P.size() - 2)
	var f := clampf(s - float(i), 0.0, 1.0)
	return (P[i] as Vector3).cubic_interpolate(P[i + 1], P[maxi(i - 1, 0)], P[mini(i + 2, P.size() - 1)], f)

# Its skin at station `s`, `lam` radians round from the front.
static func _loft_at(P: Array, R: Array, pw: float, s: float, lam: float) -> Vector3:
	s = clampf(s, 0.0, float(P.size() - 1))
	var i := clampi(int(floor(s)), 0, P.size() - 2)
	var r := (R[i] as Vector2).lerp(R[i + 1], smoothstep(0.0, 1.0, s - float(i)))
	var t := (_loft_c(P, minf(s + 0.02, float(P.size() - 1))) - _loft_c(P, maxf(s - 0.02, 0.0))).normalized()
	var u := (Vector3.FORWARD - t * Vector3.FORWARD.dot(t)).normalized()
	var a := PI * 0.5 + lam
	var e := 2.0 / pw
	return _loft_c(P, s) + t.cross(u) * (_spw(cos(a), e) * r.x) + u * (_spw(sin(a), e) * r.y)

# ...and that point with its outward normal and the way round.
static func _loft_frame(P: Array, R: Array, pw: float, s: float, lam: float) -> Array:
	var p := _loft_at(P, R, pw, s, lam)
	var tl := _loft_at(P, R, pw, s, lam + 0.03) - _loft_at(P, R, pw, s, lam - 0.03)
	var ts := _loft_at(P, R, pw, s + 0.03, lam) - _loft_at(P, R, pw, s - 0.03, lam)
	return [p, ts.cross(tl).normalized(), tl.normalized()]

# Her crown: nine blades of ivory grown out of his skull in a ring round the
# brow, thick where they root, raked back a little, the tallest over the middle
# of the brow - and that one's root runs on down his forehead as a keel, to
# between the eyes.
static func _crown(b, K: Dictionary) -> void:
	const AT := 5.7
	var up := Vector3(0.0, cos(0.2), sin(0.2))
	for q: Array in [[0.0, 0.38], [40.0, 0.25], [-40.0, 0.25], [80.0, 0.31], [-80.0, 0.31], [120.0, 0.25], [-120.0, 0.25],
			[160.0, 0.3], [-160.0, 0.3]]:
		var at: Array = _loft_frame(HEAD_PTS, HEAD_RADS, HEAD_N, AT, deg_to_rad(q[0]))
		var p: Vector3 = at[0]
		var nm: Vector3 = at[1]
		var h := Vector3(nm.x, 0.0, nm.z).normalized()
		var ln: float = q[1]
		b.tube("plate", [p - nm * 0.014 - up * 0.03, p + h * 0.012 + up * (ln * 0.25), p + h * 0.03 + up * (ln * 0.62), p + h * 0.06 + up * ln],
			[Vector2(0.026, 0.015), Vector2(0.016, 0.009), Vector2(0.009, 0.005), Vector2(0.0012, 0.0012)], h, [K, K, K, K],
			2.2, true, false, 8, 2)
	var kp: Array = []
	for y: float in [3.535, 3.51, 3.48, 3.452]:
		kp.append(_on_face(0.0, y) + Vector3(0.0, 0.0, -0.003))
	b.tube("plate", kp, [Vector2(0.01, 0.007), Vector2(0.0075, 0.0055), Vector2(0.0045, 0.004), Vector2(0.0015, 0.0015)],
		Vector3.FORWARD, [K, K, K, K], 2.0, true, true, 8, 2)

# ---------------------------------------------------------------- detail ----

# The second pass: what makes it a body and not a figure of one. On him, the
# anatomy under the skin: collarbones, the breast, the low ribs, the hip
# bones' lines running in to the groin, the navel; the cords of the throat and
# its apple; the calf, the ankle, the wrist, a knuckle at every joint of the
# long fingers. On her: the lames of her
# back either side of her spine, a second row of blades in the crown, the
# cords that hold her heart in him. All of it is the one body's surface (or
# her ivory), so it is his or hers by where it lies, like the rest.
static func _detail(b) -> void:
	var R := {RIBS: 1.0}
	var K := {SKULL: 1.0}
	var N := {THROAT: 1.0}
	b.body(RIBS)
	for s: float in [1.0, -1.0]:
		# the collarbone, from the notch of the throat out to the shoulder
		var cp: Array = []
		for q: Array in [[0.022, 2.958], [0.07, 2.968], [0.115, 2.977], [0.155, 2.982]]:
			cp.append(_chest(s * float(q[0]), q[1], 0.002))
		b.tube("body", cp, [Vector2(0.008, 0.008), Vector2(0.011, 0.011), Vector2(0.011, 0.011), Vector2(0.006, 0.006)],
			Vector3.FORWARD, [R, R, R, R], 2.0, true, true, 8, 2)
		# the breast: a man's, flat and wide
		b.rbox("body", Vector3(0.2, 0.135, 0.05), _chest(s * 0.108, 2.842, -0.017), Vector3(-4.0, s * -14.0, s * -7.0), 2.2, R, false, 14, 8)
		for j in 4:
			var y:=2.823-.068*j
			var cage:=[_chest(s*.219,y+.062,-.039),_chest(s*.178,y+.032,.011),
				_chest(s*.127,y-.015,.028),_chest(s*(.086+.012*sin(j)),y-.034,.019)]
			b.tube("shell",cage,[Vector2(.022,.017),Vector2(.019,.02),Vector2(.011,.013),Vector2(.001,.003)],
				Vector3.FORWARD,[R,R,R,R],2.0,true,true,10,3)
		# three low ribs under it, faint, running down and out from her heart
		for k in 3:
			var rp: Array = []
			for j in 5:
				var f := float(j) / 4.0
				rp.append(_chest(s * lerpf(0.05, 0.17, f), 2.675 - 0.046 * float(k) - 0.04 * f * f, 0.0))
			b.tube("body", rp, [Vector2(0.005, 0.005), Vector2(0.0075, 0.0075), Vector2(0.008, 0.008), Vector2(0.0075, 0.0075), Vector2(0.004, 0.004)],
				Vector3.UP, [R, R, R, R, R], 2.0, true, true, 8, 2)
		# the hip bone's line, in toward the groin
		var hp: Array = []
		for q: Array in [[0.125, 2.075], [0.095, 2.025], [0.065, 1.975], [0.04, 1.935]]:
			var g := _at_y(WAIST_Y, WAIST_R, WAIST_Z, q[1])
			var x: float = q[0]
			hp.append(Vector3(s * x, q[1], g.z - (g.y + 0.012) * pow(maxf(0.0, 1.0 - pow(minf(x / (g.x + 0.012), 1.0), 2.3)), 1.0 / 2.3)))
		b.tube("body", hp, [Vector2(0.006, 0.006), Vector2(0.009, 0.009), Vector2(0.009, 0.009), Vector2(0.005, 0.005)],
			Vector3.FORWARD, [{ROOT: 0.6, LOIN: 0.4}, {ROOT: 0.8, LOIN: 0.2}, {ROOT: 1.0}, {ROOT: 1.0}], 2.0, true, true, 8, 2)
		# the cords that hold her heart in him, from the knot out to the lips of the wound
		for q: Array in [[0.03, 2.7], [0.042, 2.775], [0.034, 2.85]]:
			b.tube("flesh", [_chest(0.0, 2.775, 0.004), _chest(s * float(q[0]) * 0.5, lerpf(2.775, q[1], 0.5), 0.011), _chest(s * float(q[0]), q[1], 0.009)],
				[Vector2(0.006, 0.006), Vector2(0.0035, 0.0035), Vector2(0.0025, 0.0025)], Vector3.FORWARD, [R, R, R], 2.0, true, true, 6, 2)
	# the navel
	var ng := _at_y(WAIST_Y, WAIST_R, WAIST_Z, 2.3)
	b.rbox("dark", Vector3(0.011, 0.017, 0.012), Vector3(0.0, 2.3, ng.z - ng.y + 0.003), Vector3.ZERO, 2.0, {LOIN: 1.0})
	# the throat: a cord each side from behind the jaw down to the notch, and its apple
	b.body(THROAT)
	for s: float in [1.0, -1.0]:
		var tp: Array = []
		var tw: Array = []
		for j in 5:
			var f := float(j) / 4.0
			var st := lerpf(3.35, 0.35, f)
			var at: Array = _loft_frame(NECK_PTS, NECK_RADS, NECK_N, st, s * deg_to_rad(lerpf(78.0, 13.0, pow(f, 0.8))))
			tp.append((at[0] as Vector3) + (at[1] as Vector3) * 0.001)
			tw.append({THROAT: 0.5, SKULL: 0.5} if st > 3.0 else (N if st > 0.8 else {RIBS: 0.6, THROAT: 0.4}))
		b.tube("body", tp, [Vector2(0.006, 0.006), Vector2(0.009, 0.009), Vector2(0.0095, 0.0095), Vector2(0.009, 0.009), Vector2(0.006, 0.006)],
			Vector3.FORWARD, tw, 2.0, true, true, 8, 2)
	var ap: Array = _loft_frame(NECK_PTS, NECK_RADS, NECK_N, 2.1, 0.0)
	b.rbox("body", Vector3(0.024, 0.034, 0.022), (ap[0] as Vector3) + (ap[1] as Vector3) * -0.003, Vector3(8.0, 0.0, 0.0), 2.0, N)
	b.body(SKULL)
	# the crown's second row: a short blade between each two of the nine
	var up := Vector3(0.0, cos(0.2), sin(0.2))
	for i in 9:
		var ld := -180.0 + 40.0 * float(i)
		var at: Array = _loft_frame(HEAD_PTS, HEAD_RADS, HEAD_N, 5.62, deg_to_rad(ld))
		var p: Vector3 = at[0]
		var nm: Vector3 = at[1]
		var h := Vector3(nm.x, 0.0, nm.z).normalized()
		var ln := 0.13 + 0.03 * absf(sin(float(i) * 2.1))
		b.tube("plate", [p - nm * 0.012 - up * 0.02, p + h * 0.012 + up * (ln * 0.4), p + h * 0.035 + up * ln],
			[Vector2(0.014, 0.009), Vector2(0.009, 0.006), Vector2(0.001, 0.001)], h, [K, K, K], 2.2, true, false, 8, 2)
	# her back: lames of her either side of her spine, from the loins to the shoulder blades
	for k in 9:
		var y := 2.1 + 0.095 * float(k)
		var g: Vector3 = _at_y(WAIST_Y, WAIST_R, WAIST_Z, y) if y < 2.55 else _at_y(CHEST_Y, CHEST_R, CHEST_Z, y)
		var w := _trunk_w(y)
		b.body(RIBS)
		for s: float in [1.0, -1.0]:
			var lp: Array = []
			for f: float in [0.14, 0.45, 0.78]:
				var x := g.x * f
				lp.append(Vector3(s * x, y + 0.024 - 0.06 * f, g.z + g.y * pow(maxf(0.0, 1.0 - pow(f, 2.3)), 1.0 / 2.3) + 0.004))
			b.tube("body", lp, [Vector2(0.008, 0.034), Vector2(0.007, 0.03), Vector2(0.002, 0.008)], Vector3.UP, [w, w, w], 2.6, true, true, 10, 2)
	# the limbs
	for s: float in [1.0, -1.0]:
		var ua: int = ARM_R if s > 0.0 else ARM_L
		var fa := ua + 1
		var ha := ua + 2
		var x := SHOULDER * s
		var H := {ha: 1.0}
		b.body(ua)
		b.rbox("body", Vector3(0.072, 0.22, 0.078), Vector3(x, 2.13, -0.014), Vector3.ZERO, 2.2, {fa: 1.0})                    # the forearm's belly
		b.ball("body", 0.015, Vector3(x + s * 0.03, 1.765, 0.014), {fa: 0.5, ha: 0.5})                                           # the wrist bone
		b.body(ha)
		var dzs := [-0.032, -0.011, 0.011, 0.032]
		var lens := [0.36, 0.4, 0.38, 0.32]
		for f in 4:
			var base := Vector3(x, 1.61, dzs[f])
			var ln: float = lens[f]
			b.ball("body", 0.0145, base, H)
			b.ball("body", 0.0125, base + Vector3(0.0, -ln * 0.4, -0.01), H)
			b.ball("body", 0.0105, base + Vector3(0.0, -ln * 0.72, -0.038), H)
		var th: int = LEG_R if s > 0.0 else LEG_L
		var lx := 0.13 * s
		b.body(th + 1)
		b.rbox("body", Vector3(0.118, 0.34, 0.11), Vector3(lx, 0.68, 0.036), Vector3(4.0, 0.0, 0.0), 2.2, {th + 1: 1.0}, false, 12, 8)   # the calf
		b.rbox("body", Vector3(0.075, 0.1, 0.05), Vector3(lx, 1.0, -0.058), Vector3.ZERO, 2.4, {th: 0.5, th + 1: 0.5})                   # the kneecap
		for o: float in [1.0, -1.0]:
			b.ball("body", 0.021, Vector3(lx + o * 0.036, 0.145, 0.006), {th + 1: 0.6, th + 2: 0.4})                                  # the ankle

# ----------------------------------------------------------------- wings ----

# Her forewings: the standing collar. Two lobes of six ivory rays each, webbed
# with her veil, rooted at his nape and raked back, tallest a little out from
# the middle so the two make a heart with the crown standing in its notch.
# Each lobe is a bone (VEIL) host.gd keeps upright as the trunk goes down.
static func _veil(b) -> void:
	var rest := rests()
	var up := Vector3(0.0, cos(0.42), sin(0.42))
	var inner: Array = []
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var W := {VEIL + side: 1.0}
		var dirs: Array = []
		var lens: Array = []
		var wts: Array = []
		for q: Array in [[8.0, 0.6], [22.0, 0.92], [38.0, 1.02], [56.0, 0.94], [76.0, 0.78], [98.0, 0.56]]:
			var th := deg_to_rad(q[0])
			dirs.append((Vector3(s * sin(th), 0.0, 0.0) + up * cos(th) + Vector3.FORWARD * (0.42 * sin(th) * sin(th))).normalized())
			lens.append(q[1])
			wts.append(W)
		b.body(VEIL + side)
		_fan(b, rest[VEIL + side], dirs, lens, wts, 0.86, 0.18, Vector3.FORWARD, 0.09, 0.05, 0.015)
		inner.append([rest[VEIL + side], dirs[0], W])
	# a low web across the notch, behind his head
	var grid: Array = []
	var wg: Array = []
	for r in 4:
		var row: Array = []
		var wr: Array = []
		for c in 5:
			var t := float(c) / 4.0
			var a: Vector3 = _ray(inner[0][0], inner[0][1], 0.3, float(r) / 3.0, Vector3.FORWARD, 0.09, 0.05)
			var d: Vector3 = _ray(inner[1][0], inner[1][1], 0.3, float(r) / 3.0, Vector3.FORWARD, 0.09, 0.05)
			row.append(a.lerp(d, t) + Vector3(0.0, -0.06 * sin(PI * t) * float(r) / 3.0, 0.0))
			wr.append(Soldier._wlerp(inner[0][2], inner[1][2], t))
		grid.append(row)
		wg.append(wr)
	_sheet(b, "veil", grid, wg, 1.0)

# Her hindwings: the mantle. Two long wings hung from his shoulder blades down
# his back to the calves: five rays each, the inner the longest, the fan of
# them swept back so it has depth from the side. Each has two bones, its inner
# edge and its outer (WING), so host.gd can let it hang, trail, and open like
# a fan.
static func _mantle(b) -> void:
	var rest := rests()
	for side in 2:
		var s := 1.0 if side == 0 else -1.0
		var wi: int = WING + side * 2
		var dirs: Array = []
		var lens: Array = []
		var wts: Array = []
		for i in 5:
			var g := float(i) / 4.0
			var a := deg_to_rad(lerpf(3.0, 34.0, g))
			dirs.append(Vector3(s * sin(a) * 0.57, -cos(a), sin(a) * 0.82))
			lens.append(lerpf(WING_LEN, 1.5, pow(g, 0.8)))
			wts.append({wi: 1.0 - g, wi + 1: g})
		b.body(wi)
		_fan(b, rest[wi], dirs, lens, wts, 0.95, 0.1, Vector3.BACK, 0.02, 0.03, 0.017)

# ------------------------------------------------------------------ tail ----

# The tail, carried like a sceptre: her backbone run on out of the small of
# his back, thick at the root, turned (swollen at each joint, waisted between),
# a ring of ivory at every joint and a fin of it along each segment, her light
# in a seam beneath; at the end of it an orb of her light in three ivory claws,
# and the barb: a long leaf, two hooks at its root.
static func _tail(b) -> void:
	var rest := rests()
	var pts: Array = [Vector3(0.0, 1.99, 0.02)]
	var rads: Array = [Vector2(0.13, 0.12)]
	var wts: Array = [{ROOT: 1.0}]
	var seam: Array = []
	var seam_r: Array = []
	var seam_w: Array = []
	for i in TAIL_N:
		var o: Vector3 = rest[TAIL + i]
		var r := lerpf(0.118, 0.03, pow(float(i) / float(TAIL_N - 1), 0.8))
		var J := {(ROOT if i == 0 else TAIL + i - 1): 0.5, TAIL + i: 0.5}
		var W := {TAIL + i: 1.0}
		pts.append(o)
		rads.append(Vector2(r, r * 0.92))
		wts.append(J)
		pts.append(o + Vector3(0.0, 0.0, TAIL_SEG * 0.5))
		rads.append(Vector2(r * 0.78, r * 0.72))
		wts.append(W)
		if i >= 1:
			seam.append(o + Vector3(0.0, -r * 0.9, 0.0))
			seam_r.append(Vector2(0.006, 0.006))
			seam_w.append(J)
			b.body(TAIL + i)
			b.tube("bone", [o + Vector3(0.0, 0.0, -0.011), o + Vector3(0.0, 0.0, 0.011)], [Vector2(r * 1.1, r * 1.02), Vector2(r * 1.1, r * 1.02)],
				Vector3.UP, [J, J], 2.4, true, true, 10, 1)
		var top := o + Vector3(0.0, r * 0.66, TAIL_SEG * 0.5)
		b.tube("plate", [top + Vector3(0.0, 0.0, -0.09), top + Vector3(0.0, 0.05, 0.02), top + Vector3(0.0, 0.16 - float(i) * 0.014, 0.13)],
			[Vector2(0.007, 0.03), Vector2(0.006, 0.024), Vector2(0.001, 0.002)], Vector3.UP, [W, W, W], 2.2, true, false, 8, 2)
		if i >= 1:
			for s: float in [1.0, -1.0]:
				var sp0 := o + Vector3(s * r * 0.7, 0.0, TAIL_SEG * 0.5)
				b.tube("plate", [sp0, sp0 + Vector3(s * 0.06, 0.0, 0.07), sp0 + Vector3(s * 0.1, -0.01, 0.17)],
					[Vector2(0.012, 0.012), Vector2(0.007, 0.007), Vector2(0.0015, 0.0015)], Vector3.UP, [W, W, W], 2.0, true, false, 6, 2)
	var end: Vector3 = (rest[TAIL + TAIL_N - 1] as Vector3) + Vector3(0.0, 0.0, TAIL_SEG)
	var T7 := {TAIL + TAIL_N - 1: 1.0}
	pts.append(end)
	rads.append(Vector2(0.024, 0.022))
	wts.append(T7)
	b.body(ROOT)
	b.tube("body", pts, rads, Vector3.UP, wts, 2.4, false, true, 16, 2)
	seam.append(end + Vector3(0.0, -0.018, -0.03))
	seam_r.append(Vector2(0.004, 0.004))
	seam_w.append(T7)
	b.tube("glow", seam, seam_r, Vector3.UP, seam_w, 2.0, true, true, 6, 2)
	b.body(TAIL + TAIL_N - 1)
	b.ball("glow", 0.046, end + Vector3(0.0, 0.0, 0.05), T7)
	for k in 3:
		var a := TAU * float(k) / 3.0 + PI * 0.5
		var d := Vector3(cos(a), sin(a), 0.0)
		b.tube("plate", [end + d * 0.022, end + d * 0.058 + Vector3(0.0, 0.0, 0.05), end + d * 0.03 + Vector3(0.0, 0.0, 0.105)],
			[Vector2(0.008, 0.008), Vector2(0.007, 0.007), Vector2(0.004, 0.004)], d, [T7, T7, T7], 2.0, true, true, 6, 2)
	b.tube("plate", [end + Vector3(0.0, 0.0, 0.09), end + Vector3(0.0, 0.0, 0.2), end + Vector3(0.0, 0.0, 0.4), end + Vector3(0.0, 0.0, 0.66)],
		[Vector2(0.012, 0.009), Vector2(0.052, 0.013), Vector2(0.034, 0.009), Vector2(0.002, 0.002)], Vector3.UP, [T7, T7, T7, T7],
		3.0, true, true, 8, 2)
	b.tube("plate", [end + Vector3(0.0, 0.011, 0.12), end + Vector3(0.0, 0.016, 0.3), end + Vector3(0.0, 0.007, 0.6)],
		[Vector2(0.005, 0.005), Vector2(0.006, 0.006), Vector2(0.0015, 0.0015)], Vector3.UP, [T7, T7, T7], 2.0, true, true, 6, 2)
	for s: float in [1.0, -1.0]:
		b.tube("plate", [end + Vector3(s * 0.02, 0.0, 0.16), end + Vector3(s * 0.075, 0.0, 0.13), end + Vector3(s * 0.1, 0.0, 0.04)],
			[Vector2(0.012, 0.008), Vector2(0.009, 0.006), Vector2(0.002, 0.002)], Vector3.UP, [T7, T7, T7], 2.4, true, false, 6, 2)
