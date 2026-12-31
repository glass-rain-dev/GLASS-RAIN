extends Node3D
# A reserve's drop shell (2026-12-07, asked for: the enemies' "own pods instead
# of reusing mine", with "headcrab canisters but scaled up as the inspiration").
# An armoured casing as long as a lorry, banded ochre like the artillery man's
# bombs, fired in on a slant: it streaks down its own line out of the sky,
# buries its nose and smokes; steam comes out of its seam, then its bolts blow,
# the tail is thrown off and the after half of the casing falls open in four
# petals onto the ground about it, round a rack of six cradles lit ember red,
# and the men come out of the gap on your side one at a time (main
# _pod_unload). The empty casing stays where it came down, cover for the rest
# of the map. main _shells_tick fires it at ground _open_pod_sites found, with
# the line in `line_in` found clear for its flight.
#
# Its frame: the node stands on the ground where the casing went in, -Z toward
# you. `_body` is the casing: its +Y runs up its axis from where it meets the
# ground (the nose under it, the tail over it), its +Z the gap the men come
# out of. Everything is measured along the axis from the nose's tip (`s`), and
# laid at y = s - BURY.

const Sfx = preload("res://scripts/sfx.gd")
const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")
const Fx = preload("res://scripts/fx.gd")

const R := 1.45          # the casing's radius
const SKIN := 0.09       # ...its thickness
const NOSE := 2.8        # the ogive, from the tip
const BARREL := 8.0      # the barrel's end (and the tail's seat)
const TAIL := 8.8        # the base
const BURY := 2.5        # how much of it goes into the ground
const HINGE := 3.9       # where the petals are hinged
const RACK := Vector2(4.85, 7.45)   # the cradles, foot to head
const SEAM := 0.018      # half the gap between two petals, in radians
const OPEN_MAX := 2.45   # the furthest a petal swings, if nothing stops it first
const TILT := 0.52       # off the vertical, as it comes in and as it stands
const FLY := 380.0       # how far up its line it is fired from
const FLY_T := 3.4       # ...and how long it flies (as long as your pod falls: its sound is timed to that)
const VENT_AT := 1.0     # down to the steam
const OPEN_AT := 2.0     # ...to the bolts
const SWING := 0.42      # the petals falling open
const OUT_AT := 2.8      # down to the first man out
const OUT_EVERY := 0.35
const CLEAR := 5.0       # the ground it needs clear round where it goes in (main _open_pod_sites)
const EXIT := R + 1.7    # how far out in front of it the men are set down

enum { IDLE, FLYING, DOWN }
var state := IDLE
var main: Node
var cargo: Array = []
var site := Vector3.ZERO
var _roof := -1.0             # a roof's hole over the site it breaks coming in (main _hole_top: the Cathedral's vault), or -1
var _t := 0.0
var _body: Node3D
var _petals: Array = []          # {pivot, a (round the axis), hinge, theta}
var _tail: Node3D
var _tail_v := Vector3.ZERO
var _tail_spin := Vector3.ZERO
var _tail_bounced := false
var _solid: StaticBody3D
var _barrel_col: CollisionShape3D
var _core_col: CollisionShape3D
var _hot: StandardMaterial3D
var _ember: StandardMaterial3D
var _lamp: OmniLight3D
var _glow: OmniLight3D
var _trail: GPUParticles3D
var _steam: GPUParticles3D
var _smoke: GPUParticles3D
var _fall_snd: AudioStreamPlayer3D
var _gn := Vector3.UP            # the ground where it went in
var _exit := Vector3.ZERO
var _unload_t := 0.0
var _emptied := -1.0

static var _mats := {}
static var _meshes := {}

# --------------------------------------------------------------- the flight --

# Its line in from `at`, given the way to you: tilted TILT away from you if
# the whole flight is clear, else turned further round, else steeper, else
# straight down; ZERO if not even that.
static func line_in(space: PhysicsDirectSpaceState3D, at: Vector3, toward: Vector3, ex: Array[RID]) -> Vector3:
	var away := Vector3(-toward.x, 0.0, -toward.z)
	away = away.normalized() if away.length() > 0.01 else Vector3.BACK
	for tilt: float in [TILT, TILT * 0.6, TILT * 0.25, 0.0]:
		for turn: float in [0.0, 0.7, -0.7, 1.5, -1.5]:
			if tilt == 0.0 and turn != 0.0:
				continue
			var ax := (Vector3.UP * cos(tilt) + away.rotated(Vector3.UP, turn) * sin(tilt)).normalized()
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 0.6, 0.0) + ax, at + ax * FLY)
			q.collision_mask = 1
			q.exclude = ex
			if space.intersect_ray(q).is_empty():
				return ax
	return Vector3.ZERO

# Its ground spoken for, before it is fired (main _shells_tick).
func book(at: Vector3) -> void:
	site = at
	position = at
	add_to_group("drop_shell")              # (main _drop_pod keeps yours off it, _sites_among the next one)

# Down, open and empty: only a casing now, and the next may come down on it.
func spent() -> bool:
	return _emptied >= 0.0

# Fired: in along `axis` (a world direction, up its line) onto `at`, its gap
# turned toward `toward`.
func drop(at: Vector3, toward: Vector3, axis: Vector3) -> void:
	site = at
	if main != null and is_instance_valid(main):
		_roof = float(main.call("_hole_top", at))
	add_to_group("drop_shell")              # (main _drop_pod keeps yours off it)
	var d := Vector3(toward.x, 0.0, toward.z)
	if d.length() < 0.01:
		d = Vector3.FORWARD
	global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), at)
	var ax := (global_transform.basis.inverse() * axis).normalized()
	var b := _axis_basis(ax)
	var to_you := b.inverse() * Vector3.FORWARD
	_build()
	_body.basis = b * Basis(Vector3.UP, atan2(to_you.x, to_you.z))
	_body.position = _body.basis.y * FLY
	state = FLYING
	_t = 0.0
	_fall_snd = AudioStreamPlayer3D.new()
	Build.props(_fall_snd, {
		stream = Sfx._stream("pod_fall"), unit_size = 70.0, max_distance = 1200.0, volume_db = 4.0,
		position = Vector3(0.0, 1.0 - BURY, 0.0),
	})
	_body.add_child(_fall_snd)
	_fall_snd.play()
	_trail = _fire_trail()
	_glow = OmniLight3D.new()
	Build.props(_glow, {
		light_color = Color(1.0, 0.55, 0.22), omni_range = 40.0, light_energy = 7.0,
		position = Vector3(0.0, 1.0 - BURY, 0.0),
	})
	_body.add_child(_glow)
	_hot.emission_energy_multiplier = 1.5

static func _axis_basis(ax: Vector3) -> Basis:
	if absf(ax.y) > 0.999:
		return Basis.IDENTITY
	var x := Vector3.UP.cross(ax).normalized()
	return Basis(x, ax, x.cross(ax).normalized())

func _process(delta: float) -> void:
	_t += delta
	match state:
		FLYING:
			_fly()
		DOWN:
			if _at(VENT_AT, delta):
				_vent()
			if _at(OPEN_AT, delta):
				_open()
			if _at(OPEN_AT + SWING, delta):
				_petals_down()
			if _t >= OUT_AT and not cargo.is_empty():
				_unload_t -= delta
				if _unload_t <= 0.0:
					_unload_t = OUT_EVERY
					var k: String = cargo.pop_back()
					var at := _exit + global_transform.basis.x * randf_range(-0.7, 0.7)
					if main != null and is_instance_valid(main):
						main.call("_pod_unload", k, at)
					if cargo.is_empty():
						_emptied = _t
			if _emptied > 0.0 and _at(_emptied + 1.6, delta):
				_lights_out()
			if _at(22.0, delta) and _smoke != null:
				_smoke.emitting = false
			_tail_tick(delta)
			if _t > 30.0 and _tail_v == Vector3.ZERO:
				set_process(false)

func _at(when: float, delta: float) -> bool:
	return _t >= when and _t - delta < when

func _fly() -> void:
	var u := clampf(_t / FLY_T, 0.0, 1.0)
	_body.position = _body.basis.y * FLY * (1.0 - u)
	if _roof >= 0.0 and _body.global_position.y < _roof + 2.5 and main != null and is_instance_valid(main):
		main.call("_break_hole", site)       # (through the roof, as your pod comes)
		_roof = -1.0
	if _glow != null:
		_glow.light_energy = 7.0 + 6.0 * u
	_hot.emission_energy_multiplier = 1.5 + 2.5 * u      # (any brighter and the stub of nose left showing reads as a lamp at its foot)
	if u >= 1.0:
		_body.position = Vector3.ZERO
		state = DOWN
		_t = 0.0
		_impact()

# The slam: your pod's boom and shake, earth and stones thrown out round it, a
# scorch, the casing solid, and where its petals will come to rest found now.
func _impact() -> void:
	if _trail != null:
		_trail.emitting = false
		get_tree().create_timer(2.0, false).timeout.connect(_trail.queue_free)
	if _glow != null:
		var tw := create_tween()
		tw.tween_property(_glow, "light_energy", 0.0, 0.6)
		tw.tween_callback(_glow.queue_free)
	var cool := create_tween()
	cool.tween_property(_hot, "emission_energy_multiplier", 0.0, 4.5).set_ease(Tween.EASE_OUT)
	Sfx.play_3d(self, global_position + Vector3(0.0, 1.0, 0.0), "pod_impact", 8.0, randf_range(0.9, 1.0))
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.has_method("add_shake"):
		p.call("add_shake", clampf(1.4 - p.global_position.distance_to(global_position) / 45.0, 0.15, 1.4))
	if main != null and is_instance_valid(main):
		main.call("_smash_casings", self)
		main.call("_pod_crush", self)          # (first: what it throws up is the level's, and would go with the props)
	_make_solid()
	var space := get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.5, 0.0), global_position + Vector3(0.0, -3.0, 0.0))
	down.collision_mask = 1
	down.exclude = _self_rid()
	var g := space.intersect_ray(down)
	if not g.is_empty():
		_gn = g.normal
	_solve_petals(space)
	_find_exit(space)
	_dust_ring()
	var scene := get_parent()
	Fx.rubble(scene, global_position + Vector3(0.0, 0.3, 0.0), 2.2)
	Fx.decal(scene, "scorch", global_position, _gn, 6.0, 1.5, 120.0)
	var fl := OmniLight3D.new()
	Build.props(fl, {light_color = Color(1.0, 0.7, 0.4), omni_range = 26.0, light_energy = 9.0, position = Vector3(0.0, 1.5, 0.0)})
	add_child(fl)
	var tf := create_tween()
	tf.tween_property(fl, "light_energy", 0.0, 0.35)
	tf.tween_callback(fl.queue_free)
	_smoke = _smoke_column()

# Steam out of the seam round the hinge, the bolts' hiss.
func _vent() -> void:
	Sfx.play_3d(self, _body.to_global(Vector3(0.0, HINGE - BURY, 0.0)), "pod_hiss", 2.0, 0.85)
	_steam = _ring_steam()

# The bolts: the tail blown off its seat, the petals falling open, the rack lit.
func _open() -> void:
	var mid := _body.to_global(Vector3(0.0, HINGE - BURY + 1.0, 0.0))
	Sfx.play_3d(self, mid, "shell_open", 6.0, randf_range(0.95, 1.05), 14.0)
	if _steam != null:
		_steam.emitting = false
	var scene := get_parent()
	for pd: Dictionary in _petals:
		var pv: Node3D = pd["pivot"]
		Fx.impact(scene, pv.global_position, (pv.global_basis.z).normalized(), Color(1.0, 0.62, 0.25), 1.1, false, false)
		var tw := create_tween()
		var th: float = pd["theta"]
		tw.tween_method(_swing.bind(pd), 0.0, th, SWING).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_method(_swing.bind(pd), th, th - 0.11, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_method(_swing.bind(pd), th - 0.11, th, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# the tail, thrown on up its line
	var up := _body.global_basis.y.normalized()
	_tail.reparent(self)
	_tail_v = up * randf_range(8.0, 10.0) + Vector3.UP * 3.0 + _body.global_basis.x * randf_range(-2.0, 2.0)
	_tail_spin = Vector3(randf_range(-1.0, 1.0), randf_range(-0.3, 0.3), randf_range(-1.0, 1.0)).normalized() * randf_range(3.0, 6.0)
	Fx.impact(scene, _tail.global_position, up, Color(1.0, 0.55, 0.2), 1.6, false, true)
	_barrel_col.disabled = true
	_core_col.disabled = false
	var tl := create_tween()
	tl.tween_property(_lamp, "light_energy", 2.4, 0.08)
	tl.tween_property(_lamp, "light_energy", 0.3, 0.07)
	tl.tween_property(_lamp, "light_energy", 2.4, 0.1)
	tl.parallel().tween_property(_ember, "emission_energy_multiplier", 4.0, 0.3)

func _swing(th: float, pd: Dictionary) -> void:
	(pd["pivot"] as Node3D).basis = Basis(Vector3.UP, float(pd["a"])) * Basis(Vector3.RIGHT, th)

# Each petal that came down on the ground throws up a little of it.
func _petals_down() -> void:
	var scene := get_parent()
	for pd: Dictionary in _petals:
		if bool(pd["grounded"]):
			var tip := _petal_xf(pd, float(pd["theta"])) * (_tips()[0] as Vector3)
			Fx.impact(scene, tip, _gn, Color(0.6, 0.57, 0.52), 1.5, false, false)

func _lights_out() -> void:
	var tw := create_tween()
	tw.tween_property(_lamp, "light_energy", 0.4, 0.06)
	tw.tween_property(_lamp, "light_energy", 1.8, 0.1)
	tw.tween_property(_lamp, "light_energy", 0.0, 0.5)
	tw.parallel().tween_property(_ember, "emission_energy_multiplier", 0.0, 3.0)

# The tail in the air, tumbling, until it comes down (once off whatever it
# meets, then lies there on its base, tipped on its fins).
func _tail_tick(delta: float) -> void:
	if _tail_v == Vector3.ZERO:
		return
	_tail_v.y -= 9.8 * delta
	var from := _tail.global_position
	var to := from + _tail_v * delta
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	q.exclude = _self_rid()
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		_tail.global_position = to
		_tail.global_rotate(_tail_spin.normalized(), _tail_spin.length() * delta)
		return
	var n: Vector3 = hit.normal
	Sfx.play_3d(self, hit.position, "impact", 4.0, 0.5)
	if not _tail_bounced and _tail_v.length() > 5.0:
		_tail_bounced = true
		_tail_v = _tail_v.bounce(n) * 0.35
		_tail.global_position = (hit.position as Vector3) + n * 0.3
		return
	_tail_v = Vector3.ZERO
	var lie := Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, randf_range(0.12, 0.28))
	var tw := create_tween()
	tw.tween_property(_tail, "global_transform", Transform3D(lie, (hit.position as Vector3) + n * 0.05), 0.18)
	Fx.impact(get_parent(), hit.position, n, Color(0.6, 0.57, 0.52), 1.3, false, false)

# --------------------------------------------------- where things come down --

# Each petal swings out from its hinge until its tip meets the ground (or
# anything else in the way), or OPEN_MAX.
func _solve_petals(space: PhysicsDirectSpaceState3D) -> void:
	var ex := _self_rid()
	var tips := _tips()
	for pd: Dictionary in _petals:
		var th := 0.0
		pd["grounded"] = false
		while th < OPEN_MAX:
			var nth := minf(th + 0.05, OPEN_MAX)
			var xf := _petal_xf(pd, nth)
			var stop := false
			for c: Vector3 in tips:
				if ((xf * c) - global_position).dot(_gn) < 0.12:
					stop = true
					pd["grounded"] = true
			if not stop:
				var q := PhysicsRayQueryParameters3D.create(xf.origin, xf * (tips[0] as Vector3))
				q.collision_mask = 1
				q.exclude = ex
				stop = not space.intersect_ray(q).is_empty()
			if stop:
				break
			th = nth
		pd["theta"] = maxf(th, 0.35)

func _petal_xf(pd: Dictionary, th: float) -> Transform3D:
	return global_transform * _body.transform * Transform3D(Basis(Vector3.UP, float(pd["a"])) * Basis(Vector3.RIGHT, th), pd["hinge"] as Vector3)

func _self_rid() -> Array[RID]:
	var ex: Array[RID] = [_solid.get_rid()]
	return ex

# A petal's tip, in its own frame: the middle of its far edge, and its corners.
static func _tips() -> Array:
	var l := BARREL - HINGE - 0.012
	var b := PI * 0.25 - SEAM
	return [Vector3(0.0, l, 0.0), Vector3(R * sin(b), l, R * cos(b) - R), Vector3(-R * sin(b), l, R * cos(b) - R)]

# Where the men are set down: on the ground in front of it, on the navmesh if
# that is near.
func _find_exit(space: PhysicsDirectSpaceState3D) -> void:
	var e := to_global(Vector3(0.0, 0.0, -EXIT))
	var q := PhysicsRayQueryParameters3D.create(e + Vector3(0.0, 2.5, 0.0), e + Vector3(0.0, -3.0, 0.0))
	q.collision_mask = 1
	q.exclude = _self_rid()
	var g := space.intersect_ray(q)
	if not g.is_empty():
		e = g.position
	var nav := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, e)
	if nav.distance_to(e) < 2.5:
		e = nav
	_exit = e + Vector3(0.0, 0.3, 0.0)

# The casing's collision: the collar standing out of the ground, the barrel
# over it until it opens, then only the rack's spine.
func _make_solid() -> void:
	_solid = StaticBody3D.new()
	Build.props(_solid, {collision_layer = 1, collision_mask = 0})
	_body.add_child(_solid)
	var collar := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	Build.props(cs, {radius = R, height = HINGE - BURY + 1.0})
	Build.props(collar, {shape = cs, position = Vector3(0.0, (HINGE - BURY - 1.0) * 0.5, 0.0)})
	_solid.add_child(collar)
	_barrel_col = CollisionShape3D.new()
	var bs := CylinderShape3D.new()
	Build.props(bs, {radius = R, height = TAIL - HINGE})
	Build.props(_barrel_col, {shape = bs, position = Vector3(0.0, (HINGE + TAIL) * 0.5 - BURY, 0.0)})
	_solid.add_child(_barrel_col)
	_core_col = CollisionShape3D.new()
	var ks := CylinderShape3D.new()
	Build.props(ks, {radius = 0.5, height = RACK.y + 0.2 - HINGE})
	Build.props(_core_col, {shape = ks, position = Vector3(0.0, (HINGE + RACK.y + 0.2) * 0.5 - BURY, 0.0), disabled = true})
	_solid.add_child(_core_col)

# ------------------------------------------------------------------ build ----

func _build() -> void:
	_hot = _mat("hot").duplicate() as StandardMaterial3D
	_ember = _mat("ember").duplicate() as StandardMaterial3D
	var parts := _parts()
	_body = Node3D.new()
	add_child(_body)
	_inst(_body, parts["body"])
	for i in 4:
		var a := PI * 0.25 + PI * 0.5 * float(i)
		var pv := Node3D.new()
		var hinge := Vector3(R * sin(a), HINGE + 0.012 - BURY, R * cos(a))
		Build.props(pv, {position = hinge, basis = Basis(Vector3.UP, a)})
		_body.add_child(pv)
		_inst(pv, parts["petal"])
		_petals.append({"pivot": pv, "a": a, "hinge": hinge, "theta": 0.0, "grounded": false})
	_tail = Node3D.new()
	_tail.position = Vector3(0.0, BARREL - BURY, 0.0)
	_body.add_child(_tail)
	_inst(_tail, parts["tail"])
	_lamp = OmniLight3D.new()
	Build.props(_lamp, {
		light_color = Color(1.0, 0.26, 0.08), omni_range = 7.5, light_energy = 0.0,
		position = Vector3(0.0, (HINGE + RACK.y) * 0.5 - BURY, 0.0),
	})
	_body.add_child(_lamp)

func _inst(parent: Node3D, part: Dictionary) -> void:
	for key: String in part:
		var mi := MeshInstance3D.new()
		mi.mesh = part[key]
		match key:
			"hot":
				mi.material_override = _hot
			"ember":
				mi.material_override = _ember
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_:
				mi.material_override = _mat(key)
		parent.add_child(mi)

static func _surface(t: Dictionary, tint: Color, metallic: float, uv: float) -> StandardMaterial3D:
	return Build.mat({
		albedo_texture = t["albedo"], albedo_color = tint, roughness = 1.0, roughness_texture = t["rough"],
		roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED, metallic = metallic,
		normal_enabled = true, normal_texture = t["normal"],
		uv1_triplanar = true, uv1_world_triplanar = false,   # in its own space: the plating stays on it as it flies
		uv1_scale = Vector3(uv, uv, uv),
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
	})

static func _flat(c: Color, rough: float, metallic := 0.0) -> StandardMaterial3D:
	return Build.mat({albedo_color = c, roughness = rough, metallic = metallic})

# Its materials, made once a session. "hot" (the nose, glowing as it comes in,
# cooling once down) and "ember" (the rack's lamps and the petals' seams) are
# copied for each shell.
static func _mat(key: String) -> Material:
	if _mats.is_empty():
		_mats["case"] = _surface(Tex.plate(907), Color(0.3, 0.31, 0.27), 0.45, 0.5)
		_mats["band"] = _flat(Color(0.66, 0.47, 0.13), 0.6, 0.2)
		_mats["inner"] = _flat(Color(0.11, 0.11, 0.1), 0.75, 0.3)
		_mats["frame"] = _flat(Color(0.19, 0.19, 0.2), 0.5, 0.6)
		_mats["strap"] = _flat(Color(0.3, 0.12, 0.08), 0.85)
		_mats["dark"] = _flat(Color(0.05, 0.05, 0.05), 0.6, 0.4)
		var hot := _flat(Color(0.07, 0.06, 0.055), 0.7, 0.3)
		Build.props(hot, {emission_enabled = true, emission = Color(1.0, 0.42, 0.14), emission_energy_multiplier = 0.0})
		_mats["hot"] = hot
		var em := _flat(Color(1.0, 0.3, 0.1), 0.4)
		Build.props(em, {emission_enabled = true, emission = Color(1.0, 0.3, 0.1), emission_energy_multiplier = 0.0})
		_mats["ember"] = em
	return _mats[key]

# The meshes, made once a session: "body" (the nose, the collar, the rack),
# "petal" (one, in its hinge's frame, the casing's middle toward +Z) and
# "tail"; each a mesh for each material.
static func _parts() -> Dictionary:
	if not _meshes.is_empty():
		return _meshes
	# the body
	var hot := MB.new()
	var nose := PackedVector2Array()
	for k in 15:
		var u := float(k) / 14.0
		nose.append(Vector2(R * pow(1.0 - pow(1.0 - u, 2.0), 0.62), NOSE * u))
	_lathe(hot, nose, BURY)
	var case := MB.new()
	var inner := MB.new()
	var band := MB.new()
	var frame := MB.new()
	var strap := MB.new()
	var ember := MB.new()
	_ring(case, inner, R - SKIN, R, NOSE, HINGE, BURY)
	_ring(band, band, R - 0.01, R + 0.025, 3.15, 3.45, BURY)
	_disc(inner, R - SKIN, HINGE - 0.03, BURY, true)
	_lathe(frame, PackedVector2Array([Vector2(0.3, HINGE - 0.05), Vector2(0.3, RACK.y + 0.2)]), BURY, 0.0, TAU, 16)
	_disc(frame, 0.3, RACK.y + 0.2, BURY, true)
	_ring(frame, frame, 0.95, 1.1, RACK.y + 0.06, RACK.y + 0.18, BURY)
	for k in 6:
		var a := PI / 3.0 * float(k)
		var turn := Basis(Vector3.UP, a)
		var mid := (RACK.x + RACK.y) * 0.5 - BURY
		var top := RACK.y - BURY
		var foot := RACK.x - BURY
		_box(frame, Transform3D(turn, turn * Vector3(0.0, mid, 0.62)), Vector3(0.3, 1.25, 0.035))         # its back
		for sd: float in [-1.0, 1.0]:
			_box(frame, Transform3D(turn, turn * Vector3(0.31 * sd, mid, 0.7)), Vector3(0.03, 1.25, 0.09))   # its rails
			_box(strap, Transform3D(turn * Basis(Vector3.FORWARD, 0.42 * sd), turn * Vector3(0.0, mid + 0.25, 0.665)), Vector3(0.035, 0.72, 0.012))
		_box(frame, Transform3D(turn, turn * Vector3(0.0, top - 0.25, 0.76)), Vector3(0.2, 0.06, 0.12))    # the head's bracket
		_box(frame, Transform3D(turn, turn * Vector3(0.0, foot + 0.06, 0.82)), Vector3(0.26, 0.04, 0.18))  # the step
		_box(ember, Transform3D(turn, turn * Vector3(0.0, top - 0.08, 0.68)), Vector3(0.09, 0.03, 0.03))   # its lamp
		var sp := Basis(Vector3.UP, a + PI / 6.0)
		_box(frame, Transform3D(sp, sp * Vector3(0.0, RACK.y + 0.12 - BURY, 0.65)), Vector3(0.04, 0.04, 0.35))   # a spoke out to the ring
	_meshes["body"] = {"hot": hot.mesh(), "case": case.mesh(), "inner": inner.mesh(), "band": band.mesh(),
		"frame": frame.mesh(), "strap": strap.mesh(), "ember": ember.mesh()}
	# a petal: a quarter of the barrel and its skin, in its hinge's frame
	var y0 := HINGE + 0.012
	var b := PI * 0.25 - SEAM
	var pc := MB.new()
	var pin := MB.new()
	var pb := MB.new()
	var pe := MB.new()
	var pf := MB.new()
	_ring(pc, pin, R - SKIN, R, y0, BARREL, y0, -b, b, 10, -R)
	_ring(pb, pb, R - 0.01, R + 0.022, 7.25, 7.55, y0, -b, b, 10, -R)
	var l := BARREL - y0
	for sd: float in [-1.0, 1.0]:
		var bb := b * sd
		var tn := Vector3(cos(bb), 0.0, -sin(bb)) * sd
		var o0 := Vector3(R * sin(bb), 0.0, R * cos(bb) - R)
		var i0 := Vector3((R - SKIN) * sin(bb), 0.0, (R - SKIN) * cos(bb) - R)
		var up := Vector3(0.0, l, 0.0)
		pin.quad(o0, o0 + up, i0 + up, i0, tn, tn, tn, tn)
		# the ember along each long edge, on the inside
		var eb := bb - 0.035 * sd
		var at := Vector3((R - SKIN - 0.012) * sin(eb), l * 0.5, (R - SKIN - 0.012) * cos(eb) - R)
		_box(pe, Transform3D(Basis(Vector3.UP, eb), at), Vector3(0.022, l * 0.5 - 0.15, 0.012))
	_box(pf, Transform3D(Basis.IDENTITY, Vector3(0.0, l * 0.5, -SKIN - 0.03)), Vector3(0.05, l * 0.5 - 0.1, 0.03))    # its rib
	_meshes["petal"] = {"case": pc.mesh(), "inner": pin.mesh(), "band": pb.mesh(), "ember": pe.mesh(), "frame": pf.mesh()}
	# the tail: the boat-tail, the base and its nozzle, four fins; in its seat's frame
	var tc := MB.new()
	var td := MB.new()
	var tb := MB.new()
	_lathe(tc, PackedVector2Array([Vector2(R, BARREL), Vector2(R * 0.93, BARREL + 0.45), Vector2(R * 0.84, TAIL)]), BARREL)
	_disc(tc, R - SKIN, BARREL, BARREL, false)
	_disc(td, R * 0.84, TAIL, BARREL, true)
	_ring(td, td, 0.42, 0.56, TAIL, TAIL + 0.22, BARREL)
	_ring(tb, tb, R * 0.93 - 0.005, R * 0.93 + 0.025, BARREL + 0.38, BARREL + 0.55, BARREL)
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * float(k)
		var fb := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.12)
		_box(tc, Transform3D(fb, Basis(Vector3.UP, a) * Vector3(0.0, 0.25, R + 0.18)), Vector3(0.035, 0.5, 0.3))
		_box(tb, Transform3D(fb, Basis(Vector3.UP, a) * Vector3(0.0, 0.62, R + 0.32)), Vector3(0.04, 0.14, 0.17))
	_meshes["tail"] = {"case": tc.mesh(), "dark": td.mesh(), "band": tb.mesh()}
	return _meshes

# A surface of revolution round the axis: `prof` is (radius, s), turned from
# `a0` to `a1` round a middle `cz` off the frame's (a petal's hinge is on its
# skin), laid at y = s - `y0`; its normals from the profile, smoothed over its
# joints, so the order of the profile says which way it faces.
static func _lathe(mb: MB, prof: PackedVector2Array, y0: float, a0 := 0.0, a1 := TAU, seg := 28, cz := 0.0) -> void:
	var m := prof.size()
	var nk := PackedVector2Array()
	for k in m:
		var acc := Vector2.ZERO
		if k > 0:
			var d := prof[k] - prof[k - 1]
			acc += Vector2(d.y, -d.x).normalized()
		if k < m - 1:
			var d := prof[k + 1] - prof[k]
			acc += Vector2(d.y, -d.x).normalized()
		nk.append(acc.normalized())
	for j in seg:
		var aa := lerpf(a0, a1, float(j) / float(seg))
		var ab := lerpf(a0, a1, float(j + 1) / float(seg))
		for k in m - 1:
			mb.quad(_rv(prof[k], aa, y0, cz), _rv(prof[k], ab, y0, cz), _rv(prof[k + 1], ab, y0, cz), _rv(prof[k + 1], aa, y0, cz),
				_rn(nk[k], aa), _rn(nk[k], ab), _rn(nk[k + 1], ab), _rn(nk[k + 1], aa))

static func _rv(p: Vector2, a: float, y0: float, cz: float) -> Vector3:
	return Vector3(p.x * sin(a), p.y - y0, p.x * cos(a) + cz)

static func _rn(n: Vector2, a: float) -> Vector3:
	return Vector3(n.x * sin(a), n.y, n.x * cos(a))

# A thick band from radius r0 to r1, s0 to s1: its outside into `outer`, the
# rest (its inside and its two ends) into `rest`; crisp at its corners.
static func _ring(outer: MB, rest: MB, r0: float, r1: float, s0: float, s1: float, y0: float, a0 := 0.0, a1 := TAU, seg := 28, cz := 0.0) -> void:
	_lathe(outer, PackedVector2Array([Vector2(r1, s0), Vector2(r1, s1)]), y0, a0, a1, seg, cz)
	_lathe(rest, PackedVector2Array([Vector2(r0, s1), Vector2(r0, s0)]), y0, a0, a1, seg, cz)
	_lathe(rest, PackedVector2Array([Vector2(r0, s0), Vector2(r1, s0)]), y0, a0, a1, seg, cz)
	_lathe(rest, PackedVector2Array([Vector2(r1, s1), Vector2(r0, s1)]), y0, a0, a1, seg, cz)

# A flat disc across the axis at `s`, facing up the axis or down it.
static func _disc(mb: MB, r: float, s: float, y0: float, up: bool, seg := 28) -> void:
	var n := Vector3.UP if up else Vector3.DOWN
	var c := Vector3(0.0, s - y0, 0.0)
	for j in seg:
		var aa := TAU * float(j) / float(seg)
		var ab := TAU * float(j + 1) / float(seg)
		mb.tri(c, c + Vector3(r * sin(aa), 0.0, r * cos(aa)), c + Vector3(r * sin(ab), 0.0, r * cos(ab)), n, n, n)

static func _box(mb: MB, xf: Transform3D, h: Vector3) -> void:
	for ax in 3:
		for sg: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = h[(ax + 1) % 3]
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = h[(ax + 2) % 3]
			var c := n * h[ax]
			var wn := (xf.basis * n).normalized()
			mb.quad(xf * (c - u - v), xf * (c + u - v), xf * (c + u + v), xf * (c - u + v), wn, wn, wn, wn)

# A mesh built a triangle at a time. Each is wound from the way its normals
# face: Godot's front faces go clockwise, so a triangle whose right-hand normal
# points out is turned round.
class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
			v.append(a); v.append(c); v.append(b)
			n.append(na); n.append(nc); n.append(nb)
		else:
			v.append(a); v.append(b); v.append(c)
			n.append(na); n.append(nb); n.append(nc)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
		tri(a, b, c, na, nb, nc)
		tri(a, c, d, na, nc, nd)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

# --------------------------------------------------------------- effects ----

# A soft round puff, coloured by its particle (the process material's ramp).
static func _puffs(lit: bool) -> QuadMesh:
	var mat := Build.mat({
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA, vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, albedo_texture = Fx.soft_dot(),
		shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX, disable_receive_shadows = true,   # (as fx.gd _sprite)
	})
	if not lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	qm.material = mat
	return qm

static func _ramp(stops: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, stops[0])
	for k in range(1, stops.size() - 1):
		g.add_point(float(k) / float(stops.size() - 1), stops[k])
	g.set_color(g.get_point_count() - 1, stops[stops.size() - 1])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	return gt

func _particles(parent: Node3D, pm: ParticleProcessMaterial, amount: int, life: float, aabb: AABB, lit: bool, one_shot := false) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	Build.props(p, {
		amount = amount, lifetime = life, one_shot = one_shot, local_coords = false, process_material = pm,
		draw_pass_1 = _puffs(lit), visibility_aabb = aabb,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	parent.add_child(p)
	return p

# Fire off its nose as it comes in, streaming back past it into smoke that
# hangs in the sky behind.
func _fire_trail() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 1.3,
		direction = Vector3(0.0, 1.0, 0.0), spread = 10.0, initial_velocity_min = 4.0, initial_velocity_max = 10.0,
		gravity = Vector3.ZERO, scale_min = 2.0, scale_max = 4.5,
		color_ramp = _ramp([Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.45, 0.12, 0.8), Color(0.15, 0.13, 0.12, 0.0)]),
	})
	var p := _particles(_body, pm, 300, 1.6, AABB(Vector3(-40.0, -40.0, -40.0), Vector3(80.0, 600.0, 80.0)), false)
	p.position = Vector3(0.0, NOSE * 0.55 - BURY, 0.0)
	p.emitting = true
	return p

# Steam round the seam at the hinge, until the bolts go.
func _ring_steam() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP,
		emission_ring_radius = R + 0.05, emission_ring_inner_radius = R, emission_ring_height = 0.1,
		direction = Vector3(0.0, 1.0, 0.0), spread = 40.0, initial_velocity_min = 1.5, initial_velocity_max = 3.5,
		gravity = Vector3(0.0, 0.5, 0.0), scale_min = 0.8, scale_max = 1.8,
		color_ramp = _ramp([Color(0.9, 0.92, 0.95, 0.45), Color(0.9, 0.92, 0.95, 0.0)]),
	})
	var p := _particles(_body, pm, 50, 1.4, AABB(Vector3(-10.0, -4.0, -10.0), Vector3(20.0, 14.0, 20.0)), true)
	p.position = Vector3(0.0, HINGE - BURY, 0.0)
	p.emitting = true
	get_tree().create_timer(OPEN_AT - VENT_AT + 1.6, false).timeout.connect(p.queue_free)
	return p

# Dust thrown out round its foot as it goes in.
func _dust_ring() -> void:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING, emission_ring_axis = Vector3.UP,
		emission_ring_radius = 3.2, emission_ring_inner_radius = 2.2, emission_ring_height = 0.3,
		direction = Vector3(0.0, 0.3, 0.0), spread = 80.0, flatness = 0.7, radial_velocity_min = 6.0,
		radial_velocity_max = 16.0, gravity = Vector3(0.0, -2.5, 0.0), damping_min = 4.0, damping_max = 7.0,
		scale_min = 1.5, scale_max = 3.5,
		color_ramp = _ramp([Color(0.55, 0.5, 0.45, 0.7), Color(0.45, 0.42, 0.4, 0.0)]),
	})
	var p := _particles(self, pm, 140, 2.6, AABB(Vector3(-30.0, -2.0, -30.0), Vector3(60.0, 14.0, 60.0)), true, true)
	p.explosiveness = 0.95
	p.emitting = true
	get_tree().create_timer(3.0, false).timeout.connect(p.queue_free)

# Smoke going up off it for a while after.
func _smoke_column() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	Build.props(pm, {
		emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 1.4,
		direction = Vector3(0.0, 1.0, 0.0), spread = 15.0, initial_velocity_min = 0.6, initial_velocity_max = 1.4,
		gravity = Vector3(0.0, 0.3, 0.0), scale_min = 1.5, scale_max = 3.0, damping_min = 0.1, damping_max = 0.3,
		color_ramp = _ramp([Color(0.3, 0.29, 0.28, 0.0), Color(0.32, 0.31, 0.3, 0.5), Color(0.4, 0.39, 0.38, 0.0)]),
	})
	var p := _particles(self, pm, 40, 6.0, AABB(Vector3(-12.0, -2.0, -12.0), Vector3(24.0, 30.0, 24.0)), true)
	p.position = Vector3(0.0, 1.0, 0.0)
	p.emitting = true
	return p
