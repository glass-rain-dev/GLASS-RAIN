extends Node3D
# A hunk of the hospital, two and a half metres of it, and what THE RAIN fights
# with in his TYPHOON stage. hospital.gd throws them clear of whatever comes
# down (`drop`: a ring on the tiles where each will land). Lying, one is solid:
# something to stand behind, or on, until he wants it. rain.gd takes it up in a
# skin of water (`take`, `carry`), and throws it at you (`fling`), or stands two
# of them up for his flood to bring (rain_flood.gd, `ride`). Neither you nor the
# tiles stop one: it goes on until it meets something that does, and bursts on
# it (`burst`), and if that is a building it tears a piece out of it.

const Main = preload("res://scripts/main.gd")
const Kit = preload("res://scripts/hospital_kit.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Tex = preload("res://scripts/tex.gd")
const Strike = preload("res://scripts/boss_fx.gd")
const Wet = preload("res://scripts/rain_fx.gd")

enum {FLYING, LYING, HELD, THROWN, RIDING, GONE}
const G := 13.0                  # thrown out of a building, it falls like something big
const LAND_R := 2.7              # what its landing hurts, and by how much at the middle and the rim
const LAND_DMG := Vector2(34.0, 10.0)
const HIT_R := 1.75              # thrown: this near your middle is a hit
const HIT_DMG := 44.0
const RIDE_DMG := 38.0           # ...borne on his flood
const BURST_R := 4.4             # ...and what its bursting does round it
const BURST_DMG := Vector2(24.0, 7.0)
const RIM := Color(0.62, 0.72, 0.86)
const CORE := Color(0.95, 0.97, 1.0)
const MOST_FLIGHT := 3.0

var v := 0
var hos: Node3D
var by: Node3D                   # whose it is: THE RAIN, once he has it
var st := FLYING
var goal := Vector3.ZERO
var half := Vector3.ONE
var vel := Vector3.ZERO
var _struck := false             # it has hit you, and will not again
var _skips := 0
var _t := 0.0
var _dur := 1.0
var _from := Vector3.ZERO
var _born := Vector3.INF         # the wall it came out of
var _vy := 0.0
var _rest: Basis
var _spin := Vector3.ZERO
var _body: StaticBody3D
var _shape: CollisionShape3D
var _skin: MeshInstance3D
var _skin_mat: ShaderMaterial
var _cover := 0.0
var _cover_to := 0.0
var _mark: MeshInstance3D
static var _meshes := {}
static var _hulls := {}

func _ready() -> void:
	add_to_group("wreck")
	half = Kit.WRECK_HALF[v]
	var mat: Material = hos.get("_mat")
	if not _meshes.has(v) or (_meshes[v] as Mesh).surface_get_material(0) != mat:
		_meshes[v] = Kit.wreck(v, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[v]
	mi.set_instance_shader_parameter("tag", Color(randf(), 0.0, 0.0, 0.0))
	add_child(mi)
	_body = StaticBody3D.new()
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = half * 1.84
	_shape.shape = bs
	_shape.disabled = true
	_body.add_child(_shape)
	_body.add_to_group("wreck_body")
	add_child(_body)
	_rest = Basis(Vector3.UP, randf() * TAU) * Basis.from_euler(Vector3(randf_range(-0.14, 0.14), 0.0, randf_range(-0.14, 0.14)))

# Thrown out of a building, from `a` to lie at `b` in `secs`.
func drop(a: Vector3, b: Vector3, secs: float) -> void:
	st = FLYING
	goal = b
	_from = a
	if _born == Vector3.INF:
		_born = a
	global_position = a
	_dur = secs
	_t = 0.0
	var end := b.y + half.y * 0.88
	_vy = (end - a.y + 0.5 * G * secs * secs) / secs
	_spin = Vector3(randf_range(-1.0, 1.0), randf_range(-0.5, 0.5), randf_range(-1.0, 1.0)).normalized()
	_mark = Strike.zone(hos, b + Vector3(0.0, float(hos.get("level")), 0.0), LAND_R, RIM, CORE)
	var tw := _mark.create_tween()
	tw.tween_method(func(k: float) -> void: ((_mark.mesh as PrimitiveMesh).material as ShaderMaterial).set_shader_parameter("left", k), 1.0, 0.0, secs)

func _unmark() -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null

func _physics_process(delta: float) -> void:
	_t += delta
	if absf(_cover - _cover_to) > 0.001:
		_cover = move_toward(_cover, _cover_to, delta * 1.9)
		if _skin_mat != null:
			_skin_mat.set_shader_parameter("cover", _cover)
	match st:
		FLYING:
			var u := minf(_t / _dur, 1.0)
			var at := _from.lerp(goal, u)
			at.y = _from.y + _vy * _t - 0.5 * G * _t * _t
			global_transform = Transform3D(Basis(_spin, (1.0 - u) * 5.0) * _rest, at)
			if u >= 1.0:
				_come_down()
		THROWN:
			_fly(delta)

func _come_down() -> void:
	st = LYING
	_unmark()
	global_transform = Transform3D(_rest, goal + Vector3(0.0, half.y * 0.88, 0.0))
	_shape.disabled = false
	Sfx.play_3d(hos, goal, "hos_thud", 4.0, randf_range(0.88, 1.1), 16.0)
	_splash(goal, 1.0)
	hos.call("ripple", goal, 2.2)
	hos.call("_scatter", goal + Vector3(0.0, 1.0, 0.0), 5, 3.2)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z)
	p.call("add_shake", 0.11 * clampf(1.0 - d.length() / 30.0, 0.0, 1.0))
	if d.length() < LAND_R + 0.4 and p.global_position.y < 3.0:
		hos.call("_strike_you", lerpf(LAND_DMG.x, LAND_DMG.y, clampf(d.length() / LAND_R, 0.0, 1.0)), goal + Vector3(0.0, 1.0, 0.0))
		var away := Vector3(d.x, 0.0, d.y).normalized() if d.length() > 0.2 else Vector3.RIGHT
		p.call("launch", away * 9.0 + Vector3.UP * 5.0)

# ---- his ----

# He takes it: the water climbs over it, and it is nobody's cover any more.
func take(who: Node3D) -> void:
	by = who
	st = HELD
	_shape.set_deferred("disabled", true)
	if _skin == null:
		var out := half * 1.03 + Vector3.ONE * 0.1
		if not _hulls.has(v):
			_hulls[v] = _hull(out)
		_skin_mat = ShaderMaterial.new()
		_skin_mat.shader = load("res://scripts/rain_skin.gdshader")
		_skin_mat.set_shader_parameter("grain", Tex.masonry_grain())
		_skin_mat.set_shader_parameter("cover", 0.0)
		_skin_mat.set_shader_parameter("half_size", out)
		_skin = MeshInstance3D.new()
		Build.props(_skin, {mesh = _hulls[v], material_override = _skin_mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		add_child(_skin)
	_cover_to = 1.0
	_spin = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()

# A block `h` half its size each way with its corners and edges well rounded:
# what a skin of water over something that shape comes to.
static func _hull(h: Vector3) -> ArrayMesh:
	const ROUND := 5.0
	const RINGS := 22
	const SIDES := 40
	var st_ := SurfaceTool.new()
	st_.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		var lat := PI * (float(r) / RINGS - 0.5)
		for s in SIDES + 1:
			var a := TAU * float(s) / SIDES
			var d := Vector3(cos(lat) * cos(a) * h.x, sin(lat) * h.y, cos(lat) * sin(a) * h.z).normalized()
			var k := pow(absf(d.x) / h.x, ROUND) + pow(absf(d.y) / h.y, ROUND) + pow(absf(d.z) / h.z, ROUND)
			var p := d * pow(k, -1.0 / ROUND)
			var n := Vector3(signf(p.x) * pow(absf(p.x) / h.x, ROUND - 1.0) / h.x, signf(p.y) * pow(absf(p.y) / h.y, ROUND - 1.0) / h.y, signf(p.z) * pow(absf(p.z) / h.z, ROUND - 1.0) / h.z)
			st_.set_normal(n.normalized())
			st_.add_vertex(p)
	for r in RINGS:
		for s in SIDES:
			var o := r * (SIDES + 1) + s
			for i: int in [o, o + 1, o + SIDES + 1, o + 1, o + SIDES + 2, o + SIDES + 1]:
				st_.add_index(i)
	return st_.commit()

# Held: drawn toward `at`, turning over slowly.
func carry(at: Vector3, delta: float, pull := 5.0, turn := 0.7) -> void:
	global_position = global_position.lerp(at, 1.0 - exp(-pull * delta))
	global_basis = (Basis(_spin, turn * delta) * global_basis).orthonormalized()

# Let go of: it falls where it is and lies there again (he was struck down with it up).
func let_fall() -> void:
	if st == GONE or st == LYING:
		return
	_cover_to = 0.0
	var on := Vector3(global_position.x, 0.0, global_position.z)
	if not hos.on_tiles(on, 1.0):
		burst(global_position, Vector3.UP, false)
		return
	_rest = Basis(Vector3.UP, global_rotation.y)
	drop(global_position, on, maxf(sqrt(2.0 * maxf(global_position.y - half.y, 0.1) / G), 0.2))

func fling(v0: Vector3) -> void:
	st = THROWN
	vel = v0
	_t = 0.0
	_spin = v0.normalized().cross(Vector3.UP).normalized()

func _fly(delta: float) -> void:
	vel.y -= 4.0 * delta
	if _sweep(vel * delta, HIT_DMG, 13.0, 5.5):
		return
	global_basis = (Basis(_spin, -5.5 * delta) * global_basis).orthonormalized()
	if Engine.get_physics_frames() % 3 == 0:
		Wet.burst(hos, global_position, -vel.normalized() + Vector3.UP * 0.3, 0.35, 30.0)
	if _t > MOST_FLIGHT or global_position.y < -1.0:
		burst(global_position, Vector3.UP, true)

# On his flood (rain_flood.gd): borne along with it, `v` m/s, turning over. True
# once it has met something and is gone.
func ride(v: Vector3, up: float, delta: float) -> bool:
	st = RIDING
	vel = v
	var rise := (up - global_position.y) * (1.0 - exp(-7.0 * delta))
	if _sweep(v * delta + Vector3(0.0, rise, 0.0), RIDE_DMG, 13.0, 7.0):
		return true
	global_basis = (Basis(_spin, -2.6 * delta) * global_basis).orthonormalized()
	return false

# On by `step`: into you (once; it does not stop for you, and what is behind you
# has the rest of it), over the tiles like a skimmed stone, or into something
# that ends it. True if it has ended.
func _sweep(step: Vector3, hurt: float, along: float, up: float) -> bool:
	var a := global_position
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p != null and not _struck and not bool(p.get("_dying")):
		var c := p.global_position + Vector3(0.0, 0.9, 0.0)
		var near := Geometry3D.get_closest_point_to_segment(c, a, a + step)
		# (his height is most of him: struck anywhere on it, he is struck)
		near.y = move_toward(near.y, c.y, 0.55)
		if near.distance_to(c) < HIT_R:
			_struck = true
			_strike(p, hurt)
			p.call("launch", Vector3(vel.x, 0.0, vel.z).normalized() * along + Vector3.UP * up)
			p.call("add_shake", 0.3)
			Sfx.play_3d(hos, near, "hos_thud", 3.0, 1.25, 14.0)
			_splash(near, 1.2)
	var ball := SphereShape3D.new()
	ball.radius = 0.75
	var q := PhysicsShapeQueryParameters3D.new()
	Build.props(q, {shape = ball, transform = Transform3D(Basis.IDENTITY, a), motion = step, collision_mask = 1})
	var skip: Array[RID] = []
	for b in get_tree().get_nodes_in_group("bots") + [p, _body]:
		if b is CollisionObject3D:
			skip.append((b as CollisionObject3D).get_rid())
	q.exclude = skip
	var space := get_world_3d().direct_space_state
	var r := space.cast_motion(q)
	if r[1] >= 1.0:
		global_position = a + step
		return false
	var at := a + step * r[0]
	if st == THROWN and at.y < 1.5 and vel.y < 0.0 and absf(vel.y) < 0.62 * Vector2(vel.x, vel.z).length() and _skips < 4:
		# off the tiles, and on
		q.transform.origin = at + Vector3(0.0, 0.5, 0.0)
		q.motion = Vector3(step.x, 0.0, step.z) * 2.0
		if space.cast_motion(q)[1] >= 1.0:
			_skips += 1
			global_position = at + Vector3(0.0, 0.12, 0.0)
			vel = Vector3(vel.x * 0.94, absf(vel.y) * 0.2 + 1.2, vel.z * 0.94)
			var on := Vector3(at.x, float(hos.get("level")), at.z)
			Wet.burst(hos, on, vel.normalized() + Vector3.UP * 1.1, 1.7, 34.0)
			hos.call("ripple", on, 1.8)
			Sfx.play_3d(hos, on, "hos_thud", 2.0, randf_range(1.1, 1.25), 14.0)
			return false
	burst(at, -vel.normalized(), true)
	return true

func _strike(p: Node, amount: float) -> void:
	if by != null and is_instance_valid(by):
		p.call("take_damage", amount, global_position, by)
	else:
		hos.call("_strike_you", amount, global_position)

# It meets something, and that is the end of it.
func burst(at: Vector3, normal: Vector3, hurts: bool) -> void:
	if st == GONE:
		return
	st = GONE
	_unmark()
	remove_from_group("wreck")
	Sfx.play_3d(hos, at, "rain_wreck", 5.0, randf_range(0.9, 1.1), 24.0)
	_splash(at, 1.5)
	hos.call("_puffs", at, 4.0, 6)
	hos.call("_scatter", at + Vector3(0.0, 0.6, 0.0), 14, 6.0)
	hos.call("ripple", at, 2.6)
	hos.call("smash", at, -normal)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		var c := p.global_position + Vector3(0.0, 0.9, 0.0)
		var d := c.distance_to(at)
		p.call("add_shake", 0.2 * clampf(1.0 - d / 32.0, 0.0, 1.0))
		if hurts and not _struck and d < BURST_R:
			_strike(p, lerpf(BURST_DMG.x, BURST_DMG.y, d / BURST_R))
	queue_free()

func _splash(at: Vector3, power: float) -> void:
	Wet.burst(hos, at + Vector3(0.0, 0.2, 0.0), Vector3.UP, 1.4 * power, 58.0)

# Up off the tiles and back into the wall it was thrown out of, `wait` seconds
# from now (hospital_risen.gd).
func go_back(secs: float, wait := 0.0) -> void:
	if st == GONE:
		return
	st = GONE
	_unmark()
	remove_from_group("wreck")
	_shape.set_deferred("disabled", true)
	_cover_to = 0.0
	var was := global_transform
	var tw := create_tween()
	tw.tween_interval(maxf(wait, 0.01))
	tw.tween_method(func(u: float) -> void:
		global_transform = Transform3D(Basis(Vector3(0.6, 0.3, -0.7).normalized(), -5.0 * u) * was.basis * Basis.from_scale(Vector3.ONE * (1.0 - 0.6 * smoothstep(0.85, 1.0, u))),
			was.origin.lerp(_born, u) + Vector3.UP * sin(PI * u) * 3.5), 0.0, 1.0, secs).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(queue_free)

# Under the water and gone (hospital.gd clear_lane).
func go_under() -> void:
	if st == GONE:
		return
	st = GONE
	_unmark()
	remove_from_group("wreck")
	_shape.set_deferred("disabled", true)
	var tw := create_tween()
	tw.tween_property(self, "global_position:y", -half.y * 1.6, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(queue_free)
