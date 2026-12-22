extends Node3D
# THE RAIN's claw (rain.gd, his TYPHOON stage): his arm goes out of him as a
# great run of the sea, forty metres of it, with a hand on the end that closes.
#
# It goes at where you will be, bending after you a little, and is stopped by
# whatever stands in the way. If it has you it comes round under you as it lifts
# you up over the plaza, its talons standing up round you like bars and shut
# over your head, tightens, and throws you through the front of the nearest building still
# standing in front of you, which comes down round you (hospital.gd hold_in).
# While it holds you (player.gd HELD) you can still look and shoot. It lets go
# if he is broken, or if you die in it.

const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Tex = preload("res://scripts/tex.gd")
const Wet = preload("res://scripts/rain_fx.gd")

const SPEED := 42.0
const REACH := 46.0
const TURN := 1.1                 # how hard it bends after you (radians a second)
const CATCH := 1.9                # its palm this near your middle has you
const SEIZE := 8.0                # what being caught costs
const SQUEEZE := 4.0              # ...and each time it tightens
const SQUEEZES := [0.62, 0.86, 1.08]
const LIFT := 0.6                 # up, this long
const HOLD := 1.25                # ...and thrown at this
const WIND := 0.24                # drawn back to throw
const HIGH := 7.5
const CRASH := 34.0               # through the front of a building
const DASH := 24.0                # ...or, with none left standing, into the floor
const SPREAD := [0.92, 0.62]      # its talons, open and shut: how far out they lean...
const CURL := [1.05, 2.35]        # ...and how far over they hook
const TIGHT := 0.3                # ...and in on you, by the last squeeze
const TALONS := [0.1, 0.85, 1.75, 2.65, 4.5]        # where round the palm each is (four, and a thumb)
const CAGE := [0.0, 0.88, 2.26, 3.14, 4.71]         # ...and shut round you: between the middle two you can see him
const LONG := [3.3, 3.7, 3.6, 3.1, 2.8]
const TALL := 3.6                 # ...all of a length, standing round you
const UNDER := 0.34               # how long it takes to come round under you

var hos: Node3D
var rain: Node3D
var _p: CharacterBody3D
var _st := "out"                  # out | grip | wind | back
var _t := 0.0
var _at := Vector3.ZERO           # the palm
var _dir := Vector3.FORWARD
var _gone := 0.0
var _grab := Vector3.ZERO
var _over := Vector3.ZERO
var _squeezed := 0
var _shut := 0.0                  # its talons, 0 open to 1 shut
var _under := 0.0                 # 0 come at you, 1 under you
var _tight := 0.0                 # squeezed: 0 to 1
var _whole := 1.0
var _to := -1                     # the part of a building you are for
var _bow := Vector3.ZERO          # how the arm hangs
var _mats: Array[ShaderMaterial] = []
var _arm_mat: ShaderMaterial
var _palm: Node3D
var _horns: Array[MeshInstance3D] = []
var _spray_t := 0.0

# Out of `who`'s hand at `target` (you).
func reach(h: Node3D, who: Node3D, target: CharacterBody3D) -> void:
	hos = h
	rain = who
	_p = target
	h.add_child(self)
	_at = _wrist()
	var c := _middle()
	var lead := _p.velocity * (_at.distance_to(c) / SPEED) * 0.55
	lead.y = clampf(lead.y, -1.0, 1.0)
	_dir = (c + lead - _at).normalized()
	_make()
	Sfx.play_3d(hos, _at, "rain_claw", 4.0, randf_range(0.95, 1.05), 20.0)

# Held still at `at`, only to be drawn (hospital.gd rehearse).
func pose(root: Node3D, h: Node3D, at: Vector3) -> void:
	hos = h
	_at = at
	root.add_child(self)
	set_physics_process(false)
	_make()
	_draw()
	_arm_mat.set_shader_parameter("p0", at + Vector3(-3.0, 0.0, -2.0))

func done() -> bool:
	return _st == "back"

func has_you() -> bool:
	return _st == "grip" or _st == "wind"

# He is broken with you in it: it falls as rain, and you with it.
func abort() -> void:
	if has_you() and is_instance_valid(_p) and _p.get("held_by") == self:
		_p.call("let_go", Vector3(0.0, -1.0, 0.0))
	_fall_back()

func _middle() -> Vector3:
	return _p.global_position + Vector3(0.0, 1.0, 0.0)

func _wrist() -> Vector3:
	return rain.call("claw_from") if is_instance_valid(rain) else _at

# ---- what it is made of ----

static var _tube: ArrayMesh
static var _horn: ArrayMesh
static func _pipe(rings: int, sides: int, capped: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for r in rings + 1:
		for s in sides + 1:
			v.append(Vector3.ZERO)
			n.append(Vector3.UP)
			uv.append(Vector2(float(s) / sides, minf(float(r) / rings, 0.999 if capped else 1.0)))
	for r in rings:
		for s in sides:
			var o := r * (sides + 1) + s
			ix.append_array([o, o + 1, o + sides + 1, o + 1, o + sides + 2, o + sides + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _mat(part: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/rain_claw.gdshader")
	m.set_shader_parameter("grain", Tex.masonry_grain())
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("fierce", 0.75)
	m.set_shader_parameter("thick", 0.75)
	_mats.append(m)
	return m

func _make() -> void:
	if _tube == null:
		_tube = _pipe(110, 45, false)
		_horn = _pipe(26, 12, true)
	_bow = Vector3(randf_range(-2.0, 2.0), randf_range(1.6, 3.2), randf_range(-2.0, 2.0))
	_arm_mat = _mat(0)
	var arm := MeshInstance3D.new()
	Build.props(arm, {mesh = _tube, material_override = _arm_mat, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		custom_aabb = AABB(Vector3(-60.0, -5.0, -60.0), Vector3(120.0, 50.0, 120.0)), top_level = true})
	add_child(arm)
	arm.global_transform = Transform3D.IDENTITY
	_palm = Node3D.new()
	_palm.top_level = true
	add_child(_palm)
	var ball := SphereMesh.new()
	Build.props(ball, {radius = 0.62, height = 1.24, radial_segments = 28, rings = 14})
	var knot := MeshInstance3D.new()
	Build.props(knot, {mesh = ball, material_override = _mat(2), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, scale = Vector3(1.15, 0.85, 1.5)})
	_palm.add_child(knot)
	var horn := _mat(1)
	for a: float in TALONS:
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = _horn, material_override = horn, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			custom_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3.0, 3.0, 3.0))})
		_palm.add_child(mi)
		_horns.append(mi)
	_draw()

# The arm from his wrist to the palm, the talons as open as they are.
func _draw() -> void:
	var w := _wrist()
	var d := w.distance_to(_at)
	var sway := Vector3(sin(_gone * 0.4 + _t * 5.0), cos(_t * 4.1), cos(_gone * 0.3 + _t * 6.0)) * 0.5
	_arm_mat.set_shader_parameter("p0", w)
	# (the hand goes the way it is going; under you, it is turned up, and the arm bends to it)
	var flat := Vector3(_dir.x, 0.0, _dir.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.FORWARD
	var pitch := lerpf(asin(clampf(_dir.y, -1.0, 1.0)), 1.45, _under)
	var f := flat * cos(pitch) + Vector3.UP * sin(pitch)
	var up := Vector3.UP * cos(pitch) - flat * sin(pitch)
	var mid := (w + _at) * 0.5 + (_bow + sway) * clampf(d / 18.0, 0.1, 1.3)
	_arm_mat.set_shader_parameter("p1", mid.lerp(_at - f * clampf(d * 0.42, 0.5, 4.2) + sway * 0.5, _under))
	_arm_mat.set_shader_parameter("p2", _at)
	_arm_mat.set_shader_parameter("girth", Vector2(0.09, lerpf(0.35, 0.7, clampf(d / 8.0, 0.0, 1.0))))
	for m in _mats:
		m.set_shader_parameter("whole", _whole)
	_palm.global_transform = Transform3D(Basis.looking_at(f, up), _at)
	for i in _horns.size():
		var a := lerpf(TALONS[i], CAGE[i], _shut)
		var out := Vector3(cos(a), sin(a), 0.0)
		var lean := lerpf(SPREAD[0], SPREAD[1], _shut) - TIGHT * _tight + 0.05 * sin(_t * 9.0 + a * 2.0)
		var y := Vector3(0.0, 0.0, -1.0) * cos(lean) + out * sin(lean)
		var z := (Vector3(0.0, 0.0, -1.0) * sin(lean) - out * cos(lean)).normalized()
		_horns[i].transform = Transform3D(Basis(y.cross(z), y, z) * Basis.from_scale(Vector3.ONE * lerpf(LONG[i], TALL, _shut)), out * Vector3(0.62, lerpf(0.42, 0.62, _shut), 0.0) + Vector3(0.0, 0.0, -0.35))
		_horns[i].set_instance_shader_parameter("curl", lerpf(CURL[0], CURL[1], _shut) * (1.0 + 0.07 * sin(_t * 7.0 + a * 3.0)))

# ---- each tick ----

func _physics_process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(_p) or not is_instance_valid(rain):
		_fall_back()
	_spray_t -= delta
	if _spray_t <= 0.0 and _st != "back":
		_spray_t = 0.05
		var u := randf()
		var at := _wrist().lerp(_at, u) + _bow * 2.0 * u * (1.0 - u)
		Wet.burst(hos, at, Vector3.DOWN + _dir * 0.4, 0.3)
	match _st:
		"out":
			_go_out(delta)
		"grip":
			_grip(delta)
		"wind":
			_throw_you()
		"back":
			_whole = move_toward(_whole, 0.0, delta * 2.6)
			_at.y -= delta * 5.0 * (1.0 - _whole)
			if _whole <= 0.0:
				queue_free()
				return
	_draw()

func _go_out(delta: float) -> void:
	var c := _middle()
	var want := (c - _at).normalized()
	if want.dot(_dir) > 0.25:
		var ang := _dir.angle_to(want)
		if ang > 0.001:
			_dir = _dir.slerp(want, minf(TURN * delta / ang, 1.0)).normalized()
	var step := SPEED * delta
	var near := Geometry3D.get_closest_point_to_segment(c, _at, _at + _dir * step)
	if near.distance_to(c) < CATCH and not bool(_p.get("_dying")):
		_catch()
		return
	var q := PhysicsRayQueryParameters3D.create(_at, _at + _dir * (step + 0.7), 1)
	var skip: Array[RID] = [_p.get_rid()]
	for b in get_tree().get_nodes_in_group("bots"):
		if b is CollisionObject3D:
			skip.append((b as CollisionObject3D).get_rid())
	q.exclude = skip
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and _gone > 1.5:
		var at: Vector3 = hit.position
		Wet.burst(hos, at, hit.normal, 2.6, 70.0)
		Sfx.play_3d(hos, at, "hos_thud", 4.0, 1.2, 16.0)
		_fall_back()
		return
	_at += _dir * step
	_gone += step
	_shut = 0.12 * sin(_t * 9.0) * 0.5 + 0.06
	if _gone > REACH:
		_fall_back()

func _catch() -> void:
	_st = "grip"
	_t = 0.0
	_at = _middle() - _dir * 1.1
	_grab = _p.global_position
	var from := rain.global_position
	var flat := Vector3(_grab.x - from.x, 0.0, _grab.z - from.z)
	var off := clampf(flat.length(), 5.0, 10.0)
	_over = Vector3(from.x, 0.0, from.z) + (flat.normalized() if flat.length() > 0.2 else Vector3.FORWARD) * off
	_over.y = HIGH
	_p.call("hold", self)
	_p.call("take_damage", SEIZE, _at, rain)
	_p.call("add_shake", 0.3)
	Sfx.play_2d(hos, "rain_grab", 2.0, 1.0)
	Wet.burst(hos, _grab + Vector3.UP * 0.4, Vector3.UP, 1.6)
	rain.call("claw_has", true)

func _grip(delta: float) -> void:
	if bool(_p.get("_dying")) or _p.get("held_by") != self:
		_fall_back()
		return
	_shut = move_toward(_shut, 1.0, delta * 4.5)
	_under = smoothstep(0.0, UNDER, _t)
	_tight = move_toward(_tight, float(_squeezed) / SQUEEZES.size(), delta * 5.0)
	var u := clampf(_t / LIFT, 0.0, 1.0)
	u = 1.0 - pow(1.0 - u, 2.4)
	var at := _grab.lerp(_over, u) + Vector3(sin(_t * 21.0), sin(_t * 17.0 + 1.0), cos(_t * 19.0)) * 0.05
	if _squeezed < SQUEEZES.size() and _t >= float(SQUEEZES[_squeezed]):
		_squeezed += 1
		_p.call("take_damage", SQUEEZE, _at, rain)
		_p.call("add_shake", 0.16)
		Sfx.play_2d(hos, "rain_grab", -6.0, 1.25 + 0.1 * _squeezed)
	var from := _wrist()
	_dir = (at + Vector3(0.0, 1.0, 0.0) - from).normalized()
	if _t >= HOLD:
		if _to < 0:
			# which way: a building he can throw you into, for choice the way you are held
			var look := Vector3(_dir.x, 0.0, _dir.z).normalized()
			_to = hos.pick(at, look, true)
			if _to < 0:
				_to = -2
			Sfx.play_3d(hos, from, "rain_fling", 5.0, 1.0, 22.0)
			rain.call("claw_flings", hos.mod_at(_to) if _to >= 0 else at)
		# drawn back, away from it, before it goes
		var away: Vector3 = (at - (hos.mod_at(_to) as Vector3)) * Vector3(1.0, 0.0, 1.0) if _to >= 0 else Vector3.ZERO
		var k := clampf((_t - HOLD) / WIND, 0.0, 1.0)
		at += (away.normalized() * 2.2 + Vector3.UP * 1.2) * sin(k * PI * 0.5)
		if k >= 1.0:
			_st = "wind"
	_p.set("held_at", at)
	# (it took you round the middle; it holds you up on its palm)
	_at = (at + Vector3(0.0, 1.0, 0.0) - _dir * 1.1).lerp(at - Vector3(0.0, 0.5, 0.0), _under)

func _throw_you() -> void:
	if _p.get("held_by") == self and not bool(_p.get("_dying")):
		if _to >= 0 and hos.stands(_to):
			hos.hold_in(_p, _to, CRASH)
		else:
			# (nothing left to throw you into: down)
			_p.call("let_go", Vector3(_dir.x, 0.0, _dir.z).normalized() * 15.0 + Vector3.DOWN * 16.0)
			_p.call("take_damage", DASH, _at, rain)
	rain.call("claw_has", false)
	Wet.burst(hos, _at, _dir, 2.0, 40.0)
	_fall_back()

func _fall_back() -> void:
	if _st == "back":
		return
	_st = "back"
	if is_instance_valid(rain):
		rain.call("claw_has", false)
