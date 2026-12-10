extends Node3D
# One of THE HOST's feeding spines: what it raises the dead with. Out of it to a
# body in its reach, the body jerking on the end of it, and up it gets, the
# Host's. Pulled out of host.gd 2026-12-09 (QUEEN OF CORPSES, asked for: "the
# host is faster and more efficient at converting to compensate, and can convert
# multiple at once"), so the Host can feed through several at once and its
# second form (hostqueen.gd) through roots of its own.
#
# The boss that owns it answers: spine_cut(feed) when a spine is shot through
# (the body on it denied for good), feed_raised(feed) when one gets up. It sets
# the timings (out_time, spasm, spasm_live, back_time), the look (thick, low)
# and lays it each frame from where it leaves its body (draw).
#
# How it looks (redrawn 2026-11-15, asked for: it was a plain cylinder stretched
# straight to the body): it comes up out of its back, arcs over and plunges down
# into the corpse from above, writhing as it goes and thrashing while the body
# jerks on it: a core of her wine-black lacquer sheathed in ivory vertebrae, each
# with a thorn raked back off its crown, and a barbed point; while it feeds,
# beads of her light run up it from the body, and the wound glows. Its parts are
# made once (_build) and laid along the curve each frame, so a long one costs no
# more to draw than a short one. `low` lays it along the ground instead, out
# from the foot of the thing it grows from (the second form's roots).

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const Build = preload("res://scripts/build.gd")

const SLOTS := 72             # the most vertebrae it ever shows
const BEADS := 4
const SAMPLES := 48
const HITS := 4               # what a round can cut: four lengths of it along the curve
const HITBOX_LAYER := 1 << 9

var boss: Node
var mats: Dictionary          # the owner's: "bone", "plate", "shell", "glow"
var glow := Color(0.72, 1.0, 0.3)
var thick := 1.0              # its radii
var low := false              # along the ground, not arcing over
var out_time := 0.3
var spasm := 1.0              # the body jerking on the end of it (your window to cut it)
var spasm_live := 3.0         # ...a living man, fighting it
var back_time := 0.3
var hp_max := 140.0           # shoot the spine while the body jerks on it: cut, the body is denied it for good

var phase := 0                # 0 idle, 1 going out, 2 the body jerking on it, 3 coming back
var corpse: Node3D
var corpse_at := Transform3D.IDENTITY
var live := false             # the one on it was alive when it took him
var length := 0.0             # 0 in .. 1 reaching the body
var hp := 140.0
var t := 0.0
var to := Vector3.ZERO        # where it ends (the body, or where it let go of one)
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _verts: MultiMeshInstance3D
var _core: MultiMeshInstance3D
var _tip: MeshInstance3D
var _beads: Array = []
var _lamp: OmniLight3D
var _hit: SpineHit

func _ready() -> void:
	top_level = true
	_rng.randomize()
	_clock = _rng.randf() * 10.0
	_build()
	visible = false

func _exit_tree() -> void:
	if _hit != null and is_instance_valid(_hit):
		_hit.queue_free()

func idle() -> bool:
	return phase == 0

# Into `b`: a body (or, `alive`, a man of the garrison on his feet).
func take(b: Node3D, alive: bool) -> void:
	corpse = b
	live = alive
	corpse.set_meta("host_taken", true)
	corpse_at = corpse.global_transform
	to = corpse.global_position + Vector3(0.0, 0.5, 0.0)
	length = 0.0
	hp = hp_max
	phase = 1
	t = 0.0

func corpse_ok() -> bool:
	return corpse != null and is_instance_valid(corpse) and corpse.visible

# A tick of it: `busy`, the owner cannot feed now (it lets go); `reach`, how far
# from `from` a body may be before it lets go of it.
func step(delta: float, busy: bool, reach: float, from: Vector3) -> void:
	_clock += delta
	if phase == 0:
		return
	t += delta
	if phase < 3:
		var gone := not corpse_ok()
		if gone or busy or from.distance_to(corpse_at.origin) > reach:
			let_go()
			return
		to = corpse.global_position + Vector3(0.0, 0.5, 0.0)
	match phase:
		1:      # out, and into him
			length = smoothstep(0.0, out_time, t)
			if t >= out_time:
				phase = 2
				t = 0.0
				Fx.blood(get_tree().current_scene, corpse.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, 1.0, [], false)
				Sfx.play_3d(self, corpse.global_position, "host_squelch", 4.0, 1.0)
		2:      # the dead man jerks on the end of it (a living one longer, and harder)
			var sp := spasm_live if live else spasm
			var j := (0.2 if live else 0.12) * (1.0 - t / sp)
			corpse.global_transform = corpse_at.translated(Vector3(_rng.randf_range(-j, j), _rng.randf_range(0.0, j * 1.5), _rng.randf_range(-j, j))).rotated_local(Vector3.UP, _rng.randf_range(-j, j))
			if _rng.randf() < 0.1:
				Sfx.play_3d(self, corpse.global_position, "host_squelch", -2.0, _rng.randf_range(0.8, 1.3))
			if t >= sp:
				_raise()
				phase = 3
				t = 0.0
		3:      # back in
			length = maxf(0.0, length - delta / back_time)
			if length <= 0.0:
				end()

# It gets up: the body goes, and what it was stands where it lay, the Host's.
func _raise() -> void:
	if not corpse_ok():
		return
	var at := corpse_at.origin
	corpse.global_transform = corpse_at
	corpse.visible = false
	var was_dead: bool = corpse.get("_dead") == true
	if OS.get_environment("HOSTLOG") == "1":
		print("HOSTLOG %.1f raised %s" % [Time.get_ticks_msec() / 1000.0, "a corpse" if was_dead else "one of the living"])
	var main := get_tree().get_first_node_in_group("game")
	if main != null and main.has_method("raise_infested"):
		if was_dead:
			main.call("raise_infested", at + Vector3(0.0, 0.3, 0.0), corpse)
		else:
			main.call("infest_living", corpse)      # (taken alive: he is its now, one man and not two)
	Fx.impact(get_tree().current_scene, at + Vector3(0.0, 0.8, 0.0), Vector3.UP, glow, 1.4)
	Sfx.play_3d(self, at, "host_squelch", 2.0, 0.7)
	if boss != null and is_instance_valid(boss):
		boss.call("feed_raised", self)

# The body put back as it lay and let go (another try may take it), and the
# spine drawn back in from wherever it had got to.
func let_go() -> void:
	if corpse_ok():
		corpse.global_transform = corpse_at
		corpse.remove_meta("host_taken")
	corpse = null
	phase = 3
	t = 0.0

func end() -> void:
	if corpse_ok():
		corpse.global_transform = corpse_at
		if not corpse.has_meta("host_denied"):
			corpse.remove_meta("host_taken")
	corpse = null
	length = 0.0
	phase = 0

# A round into it (SpineHit): enough of them and it is cut through - the body
# on the end of it is denied it for good, and the owner reels (spine_cut).
func cut(amount: float, point: Vector3) -> void:
	if phase != 1 and phase != 2:
		return
	if boss == null or not is_instance_valid(boss) or boss.get("_dead") == true:
		return
	hp -= amount
	Fx.impact(get_tree().current_scene, point, Vector3.UP, glow, 0.6)
	if hp > 0.0:
		return
	if corpse != null and is_instance_valid(corpse):
		corpse.global_transform = corpse_at
		corpse.set_meta("host_denied", true)
	corpse = null
	phase = 3                 # what is left of it whips back in
	t = 0.0
	Fx.impact(get_tree().current_scene, point, Vector3.UP, glow, 2.2)
	Fx.blood(get_tree().current_scene, point, Vector3.UP, 1.2, [], false)
	Sfx.play_3d(self, point, "host_cut", 4.0, 1.0)
	get_tree().call_group("game", "flash_hitmarker", true)
	boss.call("spine_cut", self)

# ---------------------------------------------------------------- the look --

# Laid along its curve: from `a` (where it leaves the body) setting out along
# `out`, to `to`.
func draw(a: Vector3, out: Vector3) -> void:
	var on := length > 0.01 and phase != 0
	if not on:
		visible = false
		_shapes(false)
		return
	var b := to
	var span := a.distance_to(b)
	if span < 0.2:
		visible = false
		_shapes(false)
		return
	visible = true
	var c1: Vector3
	var c2: Vector3
	if low:
		# along the ground: out of its foot, low over the floor, and up into him
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		c1 = a + out * (0.8 + 0.25 * span) + flat * 0.25
		c2 = b - flat * 0.2 + Vector3.UP * (0.4 + 0.04 * span)
	else:
		c1 = a + out * (1.0 + 0.3 * span) + Vector3.UP * (0.15 * span)
		c2 = b + Vector3.UP * (1.0 + 0.35 * span)
	var side := (b - a).cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	# the curve, out as far as it has reached, sampled; it writhes along its
	# length (still at both ends), harder and quicker while the body jerks on it
	var feeding := phase == 2
	var amp := (0.18 + 0.02 * span) * (1.0 if feeding else 0.45) * (1.4 if low else 1.0)
	var pts := PackedVector3Array()
	var acc := PackedFloat32Array()
	var total := 0.0
	for i in SAMPLES + 1:
		var f := float(i) / float(SAMPLES)
		var p := a.bezier_interpolate(c1, c2, b, length * f)
		var w := sin(f * PI) * amp * (sin(_clock * (9.0 if feeding else 5.0) - f * 9.0) + (0.35 * sin(_clock * 23.0 + f * 4.0) if feeding else 0.0))
		p += side * w + Vector3.UP * ((0.15 if low else 0.4) * w * cos(_clock * 4.0 + f * 6.0))
		if i > 0:
			total += p.distance_to(pts[i - 1])
		pts.append(p)
		acc.append(total)
	# the vertebrae, the core between them, the point
	var sp := clampf(span / 36.0, 0.34, 0.9) * thick
	var tip_len := minf(clampf(total * 0.08, 0.35, 0.9) * thick, total)
	var body_len := total - tip_len
	var nv := mini(int(body_len / sp), SLOTS)
	var verts: MultiMesh = _verts.multimesh
	var core: MultiMesh = _core.multimesh
	var prev := 0.0
	for k in nv:
		var s := sp * (float(k) + 0.5)
		var r := _r(s, total)
		var q := _at(pts, acc, s)
		verts.set_instance_transform(k, Transform3D(_basis(q[1], r, sp * 0.3), q[0]))
		_seg(core, k, pts, acc, prev, s, total)
		prev = s
	_seg(core, nv, pts, acc, prev, body_len, total)
	verts.visible_instance_count = nv
	core.visible_instance_count = nv + 1
	var qt := _at(pts, acc, body_len)
	var rt := maxf(_r(body_len, total), 0.07 * thick) * 1.3
	_tip.transform = Transform3D(_basis(qt[1], rt, tip_len), qt[0])
	# her light, running up it from the body, and the wound
	for k in BEADS:
		var bead: MeshInstance3D = _beads[k]
		bead.visible = feeding
		if feeding:
			var s := body_len * (1.0 - fposmod(_clock * 0.9 + float(k) / float(BEADS), 1.0))
			bead.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _r(s, total) * 1.2), _at(pts, acc, s)[0])
	_lamp.visible = feeding
	if feeding:
		_lamp.position = b
		_lamp.light_energy = 0.9 + 0.6 * sin(_clock * 9.0)
	_place_hit(pts, acc, total)

# The core's radius `s` metres out of the back, `total` long: thick at the root,
# thin at the point.
func _r(s: float, total: float) -> float:
	return lerpf(0.12, 0.045, clampf(s / maxf(total, 0.01), 0.0, 1.0)) * thick

# Where the curve is `s` metres along it, and which way it runs there.
static func _at(pts: PackedVector3Array, acc: PackedFloat32Array, s: float) -> Array:
	var i := clampi(acc.bsearch(s), 1, pts.size() - 1)
	var seg := acc[i] - acc[i - 1]
	var f := clampf((s - acc[i - 1]) / seg, 0.0, 1.0) if seg > 0.0001 else 0.0
	var d := pts[i] - pts[i - 1]
	return [pts[i - 1].lerp(pts[i], f), d.normalized() if d.length() > 0.0001 else Vector3.UP]

# A part's basis on the curve: +Y along it (`len` long), +Z its back (as near
# up as it can be), `r` across.
static func _basis(tg: Vector3, r: float, len: float) -> Basis:
	var z := Vector3.UP - tg * tg.dot(Vector3.UP)
	if z.length() < 0.05:
		z = Vector3.FORWARD - tg * tg.dot(Vector3.FORWARD)
	z = z.normalized()
	return Basis(tg.cross(z) * r, tg * len, z * r)

# One length of the core, from `s0` to `s1` along the curve.
func _seg(core: MultiMesh, k: int, pts: PackedVector3Array, acc: PackedFloat32Array, s0: float, s1: float, total: float) -> void:
	var p0: Vector3 = _at(pts, acc, s0)[0]
	var p1: Vector3 = _at(pts, acc, s1)[0]
	var d := p1 - p0
	var tg := d.normalized() if d.length() > 0.0001 else Vector3.UP
	core.set_instance_transform(k, Transform3D(_basis(tg, _r((s0 + s1) * 0.5, total), maxf(d.length(), 0.01) + 0.04), (p0 + p1) * 0.5))

# The parts, made once a session (the meshes) and once a spine (the nodes): the
# vertebra (a slim ivory ring round the joint, slot "bone", as her tail is ringed,
# and a thorn raked back off its crown, slot "plate"), a length of core (her
# lacquer, swelling between the rings as her almonds do down his back), the
# barbed point (slot "plate", its texture running from its root so it comes
# stained out of her), the beads and the glow in the wound. Each is built round
# +Y with +Z its back at unit size; draw stretches them.
static var _meshes := {}

func _build() -> void:
	var key := str(mats.get("bone")) + str(mats.get("shell"))
	if not _meshes.has(key):
		var vm := ArrayMesh.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lathe(st, [-0.5, -0.25, 0.0, 0.25, 0.5], [0.98, 1.2, 1.27, 1.2, 0.98], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
		st.commit(vm)
		vm.surface_set_material(0, mats["bone"])
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lathe(st, [0.0, 0.5, 1.15, 1.8], [0.42, 0.28, 0.12, 0.0], 6, Vector3(0.0, 0.2, 1.15), Vector3(0.0, -0.8, 1.0).normalized(), Vector3.RIGHT)
		st.commit(vm)
		vm.surface_set_material(1, mats["plate"])
		var cm := ArrayMesh.new()
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lathe(st, [-0.5, -0.3, -0.05, 0.25, 0.5], [0.86, 1.08, 1.18, 1.08, 0.86], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
		st.commit(cm)
		cm.surface_set_material(0, mats["shell"])
		var tm := ArrayMesh.new()
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		lathe(st, [0.0, 0.1, 0.3, 0.55, 0.8, 1.0], [1.0, 1.2, 1.0, 0.62, 0.28, 0.0], 10, Vector3.ZERO, Vector3.UP, Vector3.RIGHT)
		for k in 3:
			var ang := TAU * float(k) / 3.0 + 0.5
			var radial := Vector3(cos(ang), 0.0, sin(ang))
			var axis := (radial * 0.55 - Vector3.UP).normalized()       # (a hook: back toward the root, and out)
			var u := axis.cross(Vector3.UP).normalized()
			lathe(st, [0.0, 0.18, 0.38], [0.24, 0.12, 0.0], 6, Vector3(0.0, 0.52, 0.0) + radial * 0.7, axis, u)
		st.commit(tm)
		tm.surface_set_material(0, mats["plate"])
		var sm := SphereMesh.new()
		Build.props(sm, {radius = 1.0, height = 2.0, radial_segments = 8, rings = 4, material = mats["glow"]})
		_meshes[key] = [vm, cm, tm, sm]
	var ms: Array = _meshes[key]
	_verts = _multi(ms[0])
	_core = _multi(ms[1])
	_tip = MeshInstance3D.new()
	Build.props(_tip, {mesh = ms[2], cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(_tip)
	_beads = []
	for k in BEADS:
		var bead := MeshInstance3D.new()
		Build.props(bead, {mesh = ms[3], cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(bead)
		_beads.append(bead)
	_lamp = OmniLight3D.new()
	Build.props(_lamp, {light_color = glow, omni_range = 3.5, light_energy = 1.0, shadow_enabled = false})
	add_child(_lamp)

func _multi(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	Build.props(mm, {transform_format = MultiMesh.TRANSFORM_3D, mesh = mesh, instance_count = SLOTS + 1})
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	Build.props(mi, {multimesh = mm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(mi)
	return mi

# A lathe into `st`: rings at `ys` along `axis` from `base`, of radii `rs`,
# `sides` round, starting from `u` (square to the axis). Wound clockwise from
# outside, normals out, its texture running round (u) and from the first ring
# to the last (v).
static func lathe(st: SurfaceTool, ys: Array, rs: Array, sides: int, base: Vector3, axis: Vector3, u: Vector3) -> void:
	var v := u.cross(axis)
	var n := ys.size()
	var ring: Array = []
	for k in n:
		var dr := float(rs[mini(k + 1, n - 1)]) - float(rs[maxi(k - 1, 0)])
		var dy := float(ys[mini(k + 1, n - 1)]) - float(ys[maxi(k - 1, 0)])
		var nl := Vector2(dy, -dr).normalized()
		var row: Array = []
		for j in sides + 1:
			var th := TAU * float(j) / float(sides)
			var rad := u * cos(th) + v * sin(th)
			row.append([base + axis * float(ys[k]) + rad * float(rs[k]), (rad * nl.x + axis * nl.y).normalized(),
				Vector2(float(j) / float(sides), (float(ys[k]) - float(ys[0])) / (float(ys[n - 1]) - float(ys[0])))])
		ring.append(row)
	for k in n - 1:
		for j in sides:
			var A: Array = ring[k][j]
			var B: Array = ring[k + 1][j]
			var C: Array = ring[k][j + 1]
			var D: Array = ring[k + 1][j + 1]
			for e: Array in [A, C, B, C, D, B]:
				st.set_normal(e[1])
				st.set_uv(e[2])
				st.add_vertex(e[0])

# What a round can cut: four lengths of it along the curve, while it is out
# and in the body.
func _place_hit(pts: PackedVector3Array, acc: PackedFloat32Array, total: float) -> void:
	if _hit == null:
		_hit = SpineHit.new()
		Build.props(_hit, {feed = self, collision_layer = HITBOX_LAYER, collision_mask = 0})
		_hit.add_to_group("bot_part")
		for k in HITS:
			var cs := CollisionShape3D.new()
			cs.shape = CapsuleShape3D.new()
			(cs.shape as CapsuleShape3D).radius = 0.24 * thick
			_hit.add_child(cs)
		get_tree().current_scene.add_child(_hit)
	var on := (phase == 1 or phase == 2) and length > 0.3
	_shapes(on)
	if not on:
		return
	_hit.global_transform = Transform3D.IDENTITY
	for k in HITS:
		var p0: Vector3 = _at(pts, acc, total * float(k) / float(HITS))[0]
		var p1: Vector3 = _at(pts, acc, total * float(k + 1) / float(HITS))[0]
		var d := p1 - p0
		var cs: CollisionShape3D = _hit.get_child(k)
		(cs.shape as CapsuleShape3D).height = maxf(d.length() + 0.4, 0.5)
		var y := d.normalized() if d.length() > 0.0001 else Vector3.UP
		var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
		cs.transform = Transform3D(Basis(x, y, x.cross(y)), (p0 + p1) * 0.5)

func _shapes(on: bool) -> void:
	if _hit == null:
		return
	for cs in _hit.get_children():
		(cs as CollisionShape3D).disabled = not on

class SpineHit extends StaticBody3D:
	var feed: Node
	var _dead: bool:
		get:
			return feed == null or not is_instance_valid(feed) or not (feed.get("phase") == 1 or feed.get("phase") == 2)

	func take_damage(amount: float, point: Vector3, _attacker: Node = null) -> void:
		if feed != null and is_instance_valid(feed):
			feed.cut(amount * Main.mark_mult(self), point)   # (SUNDER)

	func is_head_point(_point: Vector3) -> bool:
		return false
