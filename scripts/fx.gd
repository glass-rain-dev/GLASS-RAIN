extends RefCounted
# Shared effects: bullet strikes, explosions, blood and gibs, and the marks they
# leave. Everything is built from a handful of textures (tex.gd) and materials
# made once a session and shared; every emitter is one-shot and frees itself;
# nothing here casts shadows. Decals are pooled per kind, so a long firefight
# recycles its oldest bullet holes and splats instead of piling up.
#
#   impact     a round striking something hard: hot streaking sparks, a puff of
#              dust, flying chips, a moment of light, and a bullet hole.
#   explosion  a white-hot flash, a fireball that rolls up and cools to soot, a
#              column of smoke that hangs, sparks thrown on long arcs, debris
#              that lands and settles, a shockwave ring and a skirt of dust
#              racing out along the ground, the light of it, and a scorch.
#   blood      a wound: a mist, droplets streaking along the round's path, and
#              a splat on whatever is behind and below.
#   gibs       a death: a burst of blood, pieces that fly and land with a
#              splash, and a pool spreading under the body.

const Tex = preload("res://scripts/tex.gd")
const Sfx = preload("res://scripts/sfx.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Chunks = preload("res://scripts/chunks.gd")
const ContactArt = preload("res://scripts/contact_art.gd")
const Build = preload("res://scripts/build.gd")

static var _t: Dictionary = {}          # textures
static var _m: Dictionary = {}          # materials and meshes, by name
static var _decals: Array = []          # [Decal or glass crack, kind], oldest first
const DECAL_MAX := {"hole": 70, "blood": 64, "scorch": 14}

# ------------------------------------------------------------- resources --

static func _tex(name: String) -> Texture2D:
	# A boss can request glow or soft_dot before the first impact.
	if not _t.has("smoke"):
		_t.merge({
			"smoke": Tex.billow(811), "fire": Tex.billow(812, true), "streak": Tex.trail(),
			"ring": Tex.ring(), "scorch0": Tex.scorch(813), "scorch1": Tex.scorch(814),
			"hole0": Tex.hole(815), "hole1": Tex.hole(816), "hole2": Tex.hole(817),
		})
		for k in 4:
			var s: Dictionary = Tex.splat(820 + k)
			_t["blood%d" % k] = s["albedo"]
			_t["blood%d_orm" % k] = s["orm"]
	return _t[name]

# A camera-facing particle quad: additive (fire, sparks) or alpha-blended
# (smoke, dust, mist), tinted per particle by its colour ramp.
static func _sprite(name: String, tex: String, additive: bool, lit := false) -> QuadMesh:
	if _m.has(name):
		return _m[name]
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if lit else BaseMaterial3D.SHADING_MODE_UNSHADED,   # (at its corners: by the pixel, a puff over the whole screen paid for every lamp near it)
		transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		disable_receive_shadows = true,   # (the sun's soft shadow is filtered at every pixel, corner-lit or not: three quarters of what smoke cost. _shade asks once instead)
	})
	if additive:

		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	Build.props(m, {
		albedo_texture = _tex(tex), vertex_color_use_as_albedo = true,
		billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES, billboard_keep_scale = true,
		cull_mode = BaseMaterial3D.CULL_DISABLED, roughness = 1.0,
	})
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	q.material = m
	_m[name] = q
	return q

# A spark: a thin hot rod, stood along its own velocity by the emitter.
static func _rod(name: String, col: Color, length: float, width: float, additive := true) -> BoxMesh:
	if _m.has(name):
		return _m[name]
	var m := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, vertex_color_use_as_albedo = true,
		albedo_color = col,
	})
	if additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var b := BoxMesh.new()
	b.size = Vector3(width, length, width)
	b.material = m
	_m[name] = b
	return b

static func _lit(name: String, col: Color, rough: float, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	if _m.has(name):
		return _m[name]
	var m := Build.mat({albedo_color = col, roughness = rough, metallic = metal})
	if glow > 0.0:
		Build.props(m, {emission_enabled = true, emission = col, emission_energy_multiplier = glow})
	_m[name] = m
	return m

static func _rocks() -> Array:
	if not _m.has("rocks"):
		_m["rocks"] = [FortKit.rock(851, Vector3.ONE), FortKit.rock(852, Vector3(1.2, 0.7, 1.0)), FortKit.rock(853, Vector3(0.8, 1.0, 1.3))]
	return _m["rocks"]

static func _ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for s in stops:
		g.add_point(float(s[0]), s[1])
	return g

static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p in points:
		c.add_point(p)
	return c

# Smoke takes no shadows, so whether the sun reaches it is asked once, where it
# is thrown up: under a roof or behind a wall it goes on a render layer the
# shadowed suns leave alone, and keeps only the sky's light and the lamps'.
const SHADE_LAYER := 1 << 15            # render layer 16
static var _suns: Array = []            # the scene's shadowed suns
static var _suns_of := 0                # ...and which scene that is

static func _shade(p: GeometryInstance3D, scene: Node, pos: Vector3) -> void:
	var cur := scene.get_tree().current_scene if scene.is_inside_tree() else null
	if cur == null or not scene is Node3D:
		return
	if _suns_of != cur.get_instance_id():
		_suns_of = cur.get_instance_id()
		_suns = cur.find_children("*", "DirectionalLight3D", true, false).filter(func(l: Light3D) -> bool: return l.shadow_enabled)
		for l: Light3D in _suns:
			l.light_cull_mask &= ~SHADE_LAYER
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var from := pos + Vector3(0.0, 0.5, 0.0)
	for l in _suns:
		if not is_instance_valid(l) or not (l as Light3D).is_visible_in_tree():
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + (l as Light3D).global_basis.z * 60.0, 1)
		for i in 4:                          # (past whoever stands in the way: a man is no roof)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			if hit.collider is CharacterBody3D:
				q.exclude = q.exclude + [hit.rid]
				continue
			p.layers = SHADE_LAYER
			return

# A one-shot emitter at `pos`, freed when it is done.
static func _emitter(scene: Node, pos: Vector3, mesh: Mesh, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	Build.props(p, {
		mesh = mesh, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		local_coords = true,   # a burst spawned from a physics callback keeps its place
		amount = maxi(1, amount), one_shot = true, explosiveness = 1.0, lifetime = life,
	})
	scene.add_child(p)
	p.global_position = pos
	if mesh is QuadMesh and mesh.material is BaseMaterial3D and mesh.material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		_shade(p, scene, pos)
	p.emitting = true
	var tree := scene.get_tree()
	if tree != null:
		tree.create_timer(life * 1.6 + 0.3, false).timeout.connect(p.queue_free)
	return p

static func _light(scene: Node, pos: Vector3, col: Color, energy: float, rng: float, fade: float) -> void:
	var l := OmniLight3D.new()
	Build.props(l, {light_color = col, omni_range = rng, light_energy = energy})
	scene.add_child(l)
	l.global_position = pos
	var lt := l.create_tween()
	lt.tween_property(l, "light_energy", 0.0, fade).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	lt.tween_callback(l.queue_free)

static func _ground(scene: Node, pos: Vector3, reach: float, exclude: Array[RID] = []) -> Dictionary:
	var w := (scene as Node3D).get_world_3d() if scene is Node3D else null
	if w == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.3, 0.0), pos - Vector3(0.0, reach, 0.0))
	q.exclude = exclude
	return w.direct_space_state.intersect_ray(q)

# ---- what is marked on the ground (floor_mark.gdshaderinc) ----

# The lie of the ground round `pos` out to `radius`: where its middle is and the
# way it leans, taken from seven places of it, so a mark on a slope or a stair
# lies along it. What is far over or under the middle (a wall's top, a drop) is
# left out of it, and anything that walks is looked past.
static func floor_frame(scene: Node, pos: Vector3, radius: float) -> Transform3D:
	var w := (scene as Node3D).get_world_3d() if scene is Node3D else null
	if w == null:
		return Transform3D(Basis.IDENTITY, pos)
	var skip: Array[RID] = []
	for b in scene.get_tree().get_nodes_in_group("bots") + scene.get_tree().get_nodes_in_group("player"):
		if b is CollisionObject3D and (b as Node3D).global_position.distance_squared_to(pos) < (radius + 2.0) * (radius + 2.0):
			skip.append((b as CollisionObject3D).get_rid())
	var at: Array[Vector3] = []
	var most := radius * 0.62 * 0.9 + 0.3        # (a lean of about forty degrees)
	for i in 7:
		var off := Vector3.ZERO if i == 0 else Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0)) * radius * 0.62
		var q := PhysicsRayQueryParameters3D.create(pos + off + Vector3.UP * (0.6 if i == 0 else most + 0.6), pos + off + Vector3.DOWN * (most + 0.6), 1, skip)
		var hit := w.direct_space_state.intersect_ray(q)
		if hit.is_empty():
			if i == 0:
				at.append(pos)
			continue
		if i == 0 or absf((hit.position as Vector3).y - at[0].y) < most:
			at.append(hit.position)
	if at.size() < 4:
		return Transform3D(Basis.IDENTITY, at[0])
	# the plane that fits them best (y over x and z, by least squares)
	var c := Vector3.ZERO
	for p in at:
		c += p / float(at.size())
	var xx := 0.0
	var xz := 0.0
	var zz := 0.0
	var xy := 0.0
	var zy := 0.0
	for p in at:
		var d := p - c
		xx += d.x * d.x
		xz += d.x * d.z
		zz += d.z * d.z
		xy += d.x * d.y
		zy += d.z * d.y
	var det := xx * zz - xz * xz
	if det < 0.001:
		return Transform3D(Basis.IDENTITY, at[0])
	var n := Vector3(-(xy * zz - zy * xz) / det, 1.0, -(zy * xx - xy * xz) / det).normalized()
	return Transform3D(_onto(n), c + (pos - c) - n * (pos - c).dot(n))

# The box a mark is drawn in: `half` across, and as far up and down as the
# ground may come and go in it. `mat` includes floor_mark.gdshaderinc.
static func floor_box(half: float, mat: ShaderMaterial) -> MeshInstance3D:
	var h := Vector3(half, minf(1.2 + half * 0.26, 2.6), half)
	mat.set_shader_parameter("floor_half", h)
	var box := BoxMesh.new()
	Build.props(box, {size = h * 2.0, material = mat})
	var m := MeshInstance3D.new()
	Build.props(m, {mesh = box, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	return m

# A basis whose Y is `n` (a decal projects along -Y) and whose X runs along
# `along` where it can, else is turned to `spin`.
static func _onto(n: Vector3, along := Vector3.ZERO, spin := 0.0) -> Basis:
	# a ray that starts inside a collider reports a zero normal: lay it flat
	var y := n.normalized() if n.length() > 0.001 else Vector3.UP
	var x := along - y * along.dot(y)
	if x.length() < 0.05:
		x = (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD)
		x = (x - y * x.dot(y)).normalized()
		x = x.rotated(y, spin)
	x = x.normalized()
	return Basis(x, y, x.cross(y))

# --------------------------------------------------------------- decals --

static func _reserve_mark(kind: String) -> void:
	# recycle the oldest of this kind past its cap; forget any the level took with it
	var n := 0
	for i in range(_decals.size() - 1, -1, -1):
		if not is_instance_valid(_decals[i][0]):
			_decals.remove_at(i)
	for e in _decals:
		if e[1] == kind:
			n += 1
	if n >= int(DECAL_MAX[kind]):
		for i in _decals.size():
			if _decals[i][1] == kind:
				(_decals[i][0] as Node).queue_free()
				_decals.remove_at(i)
				break

static func decal(scene: Node, kind: String, pos: Vector3, normal: Vector3, size: float, depth: float,
		life: float, along := Vector3.ZERO, texture: Texture2D = null) -> Decal:
	if scene == null:
		return null
	_reserve_mark(kind)
	var d := Decal.new()
	match kind:
		"hole":
			d.texture_albedo = texture if texture != null else _tex("hole%d" % (randi() % 3))
		"scorch":
			d.texture_albedo = _tex("scorch%d" % (randi() % 2))
		_:
			var v := randi() % 4
			d.texture_albedo = _tex("blood%d" % v)
			d.texture_orm = _tex("blood%d_orm" % v)
	Build.props(d, {size = Vector3(size, depth, size), upper_fade = 0.15, lower_fade = 0.35, normal_fade = 0.45})
	scene.add_child(d)
	d.global_transform = Transform3D(_onto(normal, along, randf() * TAU), pos)
	_decals.append([d, kind])
	var tw := d.create_tween()
	tw.tween_interval(life)
	tw.tween_property(d, "modulate:a", 0.0, 3.0)
	tw.tween_callback(d.queue_free)
	return d

# --------------------------------------------------------------- impacts --

# A ring going out over water to `wide` across, in `life` seconds; `faint` how
# much of it is not there to begin with.
static func ring(scene: Node, pos: Vector3, normal: Vector3, wide: float, life: float, faint := 0.0) -> void:
	var ripple := MeshInstance3D.new()
	Build.props(ripple, {mesh = ContactArt.ripple(), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, transparency = faint})
	scene.add_child(ripple)
	ripple.global_transform = Transform3D(_onto(normal).scaled(Vector3.ONE * 0.09), pos + normal * 0.028)
	var wave := ripple.create_tween().set_parallel()
	wave.tween_property(ripple, "scale", Vector3.ONE * wide, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	wave.tween_property(ripple, "transparency", 1.0, life)
	wave.chain().tween_callback(ripple.queue_free)

# A round striking something hard. `mark` leaves a bullet hole; `light` a
# moment of light (left off for the enemy's rounds, which come in numbers).
static func impact(scene: Node, pos: Vector3, normal: Vector3, col: Color, power := 1.0, mark := true, light := true, surface := "") -> void:
	if scene == null:
		return
	if normal.length() < 0.1:
		normal = Vector3.UP
	normal = normal.normalized()
	var custom := ContactArt.LOOK.has(surface)
	var look: Array = ContactArt.LOOK.get(surface, ContactArt.LOOK["stone"])
	var splash := surface == "water"
	if not custom or surface == "steel":
		_sparks(scene, pos, normal, col, power)
		if light:
			_light(scene, pos + normal * 0.15, col, 3.2 * power, 3.5, 0.11)
	# The plume is brief on glass and metal. Loose powder hangs in the air.
	var plume: Color = look[2]
	var scale: float = look[3] * power
	var dp := _emitter(scene, pos + normal * 0.04, _sprite("dust", "smoke", false, true),
			int(4.0 * power) + 1, 0.32 if surface in ["water", "steel", "glass", "mud"] else 0.7)
	Build.props(dp, {
		direction = normal, spread = 55.0, gravity = Vector3.UP * (-3.0 if splash else 0.6),
		initial_velocity_min = 0.6 * power, initial_velocity_max = 2.2 * power,
		damping_min = 2.5, damping_max = 4.0, angle_max = 360.0,
		scale_amount_min = 0.18 * scale, scale_amount_max = 0.42 * scale,
		scale_amount_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.8)]),
		color_ramp = _ramp([[0.0, plume], [1.0, Color(plume, 0.0)]]),
	})
	# A one-shot emitter can fire as it enters the tree. Restart only after
	# its velocity and spread are set or every particle falls in one clump.
	dp.restart()
	var mesh: Mesh = ContactArt.chip(surface) if custom else _rod("chip", Color(0.22, 0.21, 0.2), 0.02, 0.016, false)
	var count := 14 if splash else (8 if custom else 4)
	var ch := _emitter(scene, pos + normal * 0.012, mesh, int(count * power), 0.48)
	Build.props(ch, {
		direction = normal, spread = 61.0 if custom else 50.0, gravity = Vector3.DOWN * 15.0,
		initial_velocity_min = 1.8, initial_velocity_max = maxf(2.5, 5.0 * power),
		angular_velocity_min = -900.0, angular_velocity_max = 900.0, particle_flag_align_y = surface in ["wood", "water", "glass"],
		particle_flag_rotate_y = surface not in ["wood", "water", "glass"], angle_max = 360.0,
		scale_amount_min = 0.6, scale_amount_max = 1.4, lifetime_randomness = 0.32,
		scale_amount_curve = _curve([Vector2(0.0, 1.0), Vector2(0.62, 1.0), Vector2(1.0, 0.0)]),
	})
	ch.restart()
	if splash:
		ring(scene, pos, normal, power * 0.75, 0.46)
		return
	if not mark:
		return
	if not custom:
		decal(scene, "hole", pos, normal, clampf(0.085 * power, 0.06, 0.13), 0.12, 25.0)
		return
	var size: float = look[4] * clampf(power, 0.72, 1.32)
	var take := randi() % 2
	if surface == "glass":
		_reserve_mark("hole")
		var crack := MeshInstance3D.new()
		Build.props(crack, {mesh = ContactArt.crack(take), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		scene.add_child(crack)
		crack.global_transform = Transform3D(_onto(normal, Vector3.ZERO, randf() * TAU).scaled(Vector3.ONE * size), pos + normal * 0.008)
		_decals.append([crack, "hole"])
		var tw := crack.create_tween()
		tw.tween_interval(15.0)
		tw.tween_property(crack, "transparency", 1.0, 2.0)
		tw.tween_callback(crack.queue_free)
	else:
		var grain := Vector3.ZERO
		if surface == "wood":
			grain = Vector3.RIGHT if absf(normal.y) > 0.75 else normal.cross(Vector3.UP)
		decal(scene, "hole", pos, normal, size, 0.12, 25.0, grain, ContactArt.mark(surface, take))

static func _sparks(scene: Node, pos: Vector3, normal: Vector3, col: Color, power: float) -> void:
	# sparks: hot rods streaking off the face, falling
	var sp := _emitter(scene, pos, _rod("spark", Color(1.0, 1.0, 1.0), 0.09, 0.008), int(9.0 * power), 0.32)
	sp.particle_flag_align_y = true
	sp.direction = normal
	sp.spread = 62.0
	sp.gravity = Vector3(0.0, -15.0, 0.0)
	sp.initial_velocity_min = 4.0 * power
	sp.initial_velocity_max = 11.0 * power
	sp.scale_amount_min = 0.6
	sp.scale_amount_max = 1.5
	sp.damping_min = 1.0
	sp.damping_max = 4.0
	sp.lifetime_randomness = 0.5
	sp.color_ramp = _ramp([[0.0, Color(col.r * 3.0, col.g * 3.0, col.b * 3.0, 1.0)], [0.6, Color(col.r * 1.5, col.g * 0.9, col.b * 0.5, 0.8)], [1.0, Color(col.r, col.g * 0.4, 0.0, 0.0)]])
	sp.restart()

# ------------------------------------------------------------- explosions --

# How much of its own smoke a blast throws up here: all of it into clear air,
# less the more is still hanging within SMOKE_NEAR of it (SMOKE_MOST puffs and
# over: a quarter). Shell after shell into one place stood 170 puffs round your
# eye, each over the whole screen, and a frame took 20 to 60 ms of the GPU.
const SMOKE_MOST := 70.0
const SMOKE_NEAR := 9.0
static var _smoke_up: Array = []        # [where, how many puffs, gone by (ms)]
const MIST_MOST := 40.0                 # the same for the red mists of men torn apart, counted by themselves: six men at once are one cloud
static var _mist_up: Array = []

static func _smoke_share(pos: Vector3, puffs: int, mist := false) -> float:
	var now := Time.get_ticks_msec()
	var hung: Array = (_mist_up if mist else _smoke_up).filter(func(e: Array) -> bool: return int(e[2]) > now)
	var up := 0.0
	for e: Array in hung:
		if pos.distance_to(e[0]) < SMOKE_NEAR:
			up += float(e[1])
	var k := clampf(1.0 - up / (MIST_MOST if mist else SMOKE_MOST), 0.25, 1.0)
	hung.append([pos, float(puffs) * k, now + 3000])
	if mist:
		_mist_up = hung
	else:
		_smoke_up = hung
	return k

# A blast `power` strong (1.0: a 40 mm grenade). `tint` warms or cools the fire;
# `normal` is the face it went off against, when there was one (a scorch goes
# there as well as on the ground). `edge`: what it does at the rim of `radius`,
# as a share of what it does at its heart (every blast falls off in a line).
static func explosion(scene: Node, pos: Vector3, power := 1.0, tint := Color(1.0, 0.55, 0.18), normal := Vector3.ZERO,
		radius := -1.0, edge := 0.2) -> void:
	if scene == null:
		return
	if scene.is_inside_tree():
		# C4 (c4.gd): a charge this reaches goes off with it
		scene.get_tree().call_group("c4", "blast_near", pos, radius if radius > 0.0 else 3.0 * power)
	var p := power
	var sp := sqrt(p)
	# its reach, plainly: domes thrown out to exactly how far it hurts (`radius`),
	# graded by how much. A blast that hurts nobody - a wreck going up - throws
	# one dome, but dim, its rim broken into dashes and no ring on the ground: it
	# looks like the others and says it is harmless
	if radius > 0.0:
		blast_dome(scene, pos, radius, tint, true, edge)
	else:
		blast_dome(scene, pos, 4.0 * sp, tint, false)
	# the flash: a white-hot ball, there and gone
	var fm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = _tex("fire"),
		albedo_color = Color(1.0, 0.92, 0.75, 1.0), billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var flash := MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(1.0, 1.0)
	fq.material = fm
	flash.mesh = fq
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(flash)
	flash.global_position = pos
	flash.scale = Vector3.ONE * 0.5 * sp
	var ft := flash.create_tween().set_parallel(true)
	ft.tween_property(flash, "scale", Vector3.ONE * 5.0 * sp, 0.08)
	ft.tween_property(fm, "albedo_color:a", 0.0, 0.22).set_delay(0.04)
	ft.chain().tween_callback(flash.queue_free)
	# the fireball: billows rolling out and up, cooling from white to soot
	var fb := _emitter(scene, pos, _sprite("fire", "fire", true), int(18.0 * p) + 6, 1.0)
	fb.explosiveness = 0.92
	fb.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fb.emission_sphere_radius = 0.35 * sp
	fb.direction = Vector3.UP
	fb.spread = 180.0
	fb.initial_velocity_min = 1.5 * sp
	fb.initial_velocity_max = 6.0 * sp
	fb.damping_min = 5.0
	fb.damping_max = 8.0
	fb.gravity = Vector3(0.0, 2.6, 0.0)
	fb.scale_amount_min = 1.1 * sp
	fb.scale_amount_max = 2.3 * sp
	fb.scale_amount_curve = _curve([Vector2(0.0, 0.45), Vector2(0.25, 1.0), Vector2(1.0, 1.3)])
	fb.angle_max = 360.0
	fb.angular_velocity_min = -40.0
	fb.angular_velocity_max = 40.0
	fb.lifetime_randomness = 0.3
	fb.color_ramp = _ramp([[0.0, Color(1.6, 1.45, 1.15, 1.0)], [0.16, Color(tint.r * 1.6, tint.g * 1.5, tint.b * 1.3, 0.95)],
		[0.42, Color(tint.r * 0.9, tint.g * 0.45, tint.b * 0.25, 0.7)], [0.75, Color(0.24, 0.08, 0.03, 0.35)], [1.0, Color(0.05, 0.03, 0.02, 0.0)]])
	# the smoke: a dark column that hangs and drifts up long after
	var share := _smoke_share(pos, int(14.0 * p) + 5)
	var sm := _emitter(scene, pos + Vector3(0.0, 0.3 * sp, 0.0), _sprite("smoke", "smoke", false, true), maxi(3, int(float(int(14.0 * p) + 5) * share)), 3.4)
	sm.explosiveness = 0.75
	sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = 0.5 * sp
	sm.direction = Vector3.UP
	sm.spread = 65.0
	sm.initial_velocity_min = 1.2 * sp
	sm.initial_velocity_max = 3.4 * sp
	sm.damping_min = 1.2
	sm.damping_max = 2.2
	sm.gravity = Vector3(0.0, 1.0, 0.0)
	sm.scale_amount_min = 1.3 * sp
	sm.scale_amount_max = 2.5 * sp
	sm.scale_amount_curve = _curve([Vector2(0.0, 0.5), Vector2(0.3, 1.0), Vector2(1.0, 2.0)])
	sm.angle_max = 360.0
	sm.angular_velocity_min = -12.0
	sm.angular_velocity_max = 12.0
	sm.lifetime_randomness = 0.35
	sm.color_ramp = _ramp([[0.0, Color(0.14, 0.12, 0.11, 0.0)], [0.08, Color(0.16, 0.14, 0.13, 0.78)],
		[0.5, Color(0.27, 0.26, 0.25, 0.45)], [1.0, Color(0.36, 0.35, 0.34, 0.0)]])
	# sparks: thrown out on long arcs, burning down as they fall
	var sk := _emitter(scene, pos, _rod("spark", Color(1.0, 1.0, 1.0), 0.09, 0.008), int(40.0 * p) + 10, 1.1)
	sk.particle_flag_align_y = true
	sk.direction = Vector3.UP
	sk.spread = 110.0
	sk.initial_velocity_min = 7.0 * sp
	sk.initial_velocity_max = 21.0 * sp
	sk.gravity = Vector3(0.0, -11.0, 0.0)
	sk.damping_min = 0.4
	sk.damping_max = 1.4
	sk.scale_amount_min = 1.0
	sk.scale_amount_max = 2.6
	sk.lifetime_randomness = 0.6
	sk.color_ramp = _ramp([[0.0, Color(3.0, 2.4, 1.4, 1.0)], [0.45, Color(2.2, 1.0, 0.3, 0.9)], [1.0, Color(0.8, 0.2, 0.0, 0.0)]])
	# the light of it, and a dimmer glow from the fire that lingers
	_light(scene, pos + Vector3(0.0, 0.6, 0.0), tint.lerp(Color(1.0, 0.85, 0.6), 0.4), 11.0 * p, 16.0 * sp, 0.45)
	_light(scene, pos + Vector3(0.0, 0.9, 0.0), tint, 2.5 * p, 9.0 * sp, 1.4)
	# debris: stones and burning grit that land and settle
	var ch := Chunks.new()
	scene.add_child(ch)
	ch.sound = "impact"
	ch.hold = 7.0
	var stone := _lit("debris", Color(0.3, 0.28, 0.26), 0.95)
	var ember := _lit("ember", Color(1.0, 0.36, 0.08), 0.9, 0.0, 1.4)
	var rocks := _rocks()
	for k in int(9.0 * p) + 3:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 1.0), randf_range(-1.0, 1.0)).normalized()
		ch.add(rocks[k % rocks.size()], ember if k % 5 == 0 else stone, pos + d * 0.3 + Vector3(0.0, 0.25, 0.0),
			d * randf_range(4.0, 11.0) * sp, randf_range(0.035, 0.08) * sp * (0.6 if k % 5 == 0 else 1.0))
	# on the ground: the shockwave ring, the dust skirt racing out, the scorch
	var g := _ground(scene, pos, 2.2 * sp)
	if not g.is_empty():
		var gp: Vector3 = g.position
		var gn: Vector3 = g.normal
		var dk :=_emitter(scene, gp + gn * 0.25, _sprite("dust", "smoke", false, true), maxi(5, int(float(int(16.0 * p) + 6) * share)), 1.4)
		dk.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		dk.emission_ring_axis = gn
		dk.emission_ring_radius = 0.7 * sp
		dk.emission_ring_inner_radius = 0.3 * sp
		dk.emission_ring_height = 0.1
		dk.direction = Vector3(1.0, 0.0, 0.0)
		dk.spread = 180.0
		dk.flatness = 1.0
		dk.initial_velocity_min = 5.0 * sp
		dk.initial_velocity_max = 10.0 * sp
		dk.damping_min = 6.0
		dk.damping_max = 9.0
		dk.gravity = Vector3(0.0, 0.5, 0.0)
		dk.scale_amount_min = 0.7 * sp
		dk.scale_amount_max = 1.5 * sp
		dk.scale_amount_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.8)])
		dk.angle_max = 360.0
		dk.lifetime_randomness = 0.3
		dk.color_ramp = _ramp([[0.0, Color(0.6, 0.56, 0.5, 0.0)], [0.1, Color(0.58, 0.54, 0.48, 0.6)], [1.0, Color(0.55, 0.52, 0.48, 0.0)]])
		decal(scene, "scorch", gp, gn, 4.2 * sp, 1.2, 40.0)
	if normal.length() > 0.5 and normal.y < 0.7:
		decal(scene, "scorch", pos, normal, 3.4 * sp, 1.2, 40.0)

# A blast's reach, drawn, and how hard it hits across it: translucent domes that
# snap out together, one to `radius` and one each to two-thirds and a third of
# it (bright at their rims, faint through their middles, so each edge reads from
# inside as well as from far off), hotter and brighter the nearer the heart,
# where they pile up into a hot core; and on the ground a crisp ring where each
# lands, over a glow that fades from the heart to the rim as the damage does
# (`edge`: the rim's share of the heart's). A round's damage falls off in a line,
# so the outer band is a graze: under the third ring you take most of it, out
# past the second little. All hold a beat at full size, then fade.
const DOME_GROW := 0.18
const DOME_HOLD := 0.12
const DOME_FADE := 0.35
const DOME_BANDS := 3

static func blast_dome(scene: Node, pos: Vector3, radius: float, tint := Color(1.0, 0.55, 0.18), hurts := true, edge := 0.2) -> void:
	if scene == null or radius <= 0.05:
		return
	var col := tint.lerp(Color(1.0, 0.9, 0.7), 0.35)
	if not hurts:
		_dome_shell(scene, pos, radius, col, 0.5, 1.0)
		return
	for i in range(DOME_BANDS, 0, -1):
		var f := float(i) / float(DOME_BANDS)          # this shell's reach, of the whole
		var hit := lerpf(1.0, edge, f)                 # what it does out there, of the heart's
		_dome_shell(scene, pos, radius * f, tint.lerp(Color(1.0, 0.9, 0.7), lerpf(0.75, 0.35, f)), 0.55 + 0.45 * hit, 0.0)
	# the bands on the ground
	var g := _ground(scene, pos, radius)
	if g.is_empty():
		return
	var rm := ShaderMaterial.new()
	rm.shader = _ring_shader()
	rm.set_shader_parameter("tint", col)
	rm.set_shader_parameter("edge_hit", edge)
	rm.set_shader_parameter("floor_half", Vector3(1.0, 0.45, 1.0))
	var ring := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(2.0, 0.9, 2.0)
	Build.props(ring, {
		mesh = bx, material_override = rm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	scene.add_child(ring)
	ring.global_transform = floor_frame(scene, g.position, radius)
	ring.scale = Vector3.ONE * radius * 0.12
	var rt := ring.create_tween()
	rt.tween_property(ring, "scale", Vector3.ONE * radius, DOME_GROW).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rt.tween_interval(DOME_HOLD)
	rt.tween_method(func(v: float) -> void: rm.set_shader_parameter("fade", v), 1.0, 0.0, DOME_FADE)
	rt.tween_callback(ring.queue_free)

# One dome of a blast, thrown out to `radius` (`dashed` 1: a harmless one's).
static var _dome_sphere: SphereMesh
static func _dome_shell(scene: Node, pos: Vector3, radius: float, col: Color, strength: float, dashed: float) -> void:
	if _dome_sphere == null:
		_dome_sphere = SphereMesh.new()
		Build.props(_dome_sphere, {radius = 1.0, height = 2.0, radial_segments = 40, rings = 20})
	var dm := ShaderMaterial.new()
	dm.shader = _dome_shader()
	dm.set_shader_parameter("tint", col)
	dm.set_shader_parameter("strength", strength)
	dm.set_shader_parameter("dashed", dashed)
	var dome := MeshInstance3D.new()
	Build.props(dome, {
		mesh = _dome_sphere, material_override = dm, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	scene.add_child(dome)
	dome.global_position = pos
	dome.scale = Vector3.ONE * radius * 0.12
	var dt := dome.create_tween()
	dt.tween_property(dome, "scale", Vector3.ONE * radius, DOME_GROW).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	dt.tween_interval(DOME_HOLD)
	dt.tween_method(func(v: float) -> void: dm.set_shader_parameter("fade", v), 1.0, 0.0, DOME_FADE)
	dt.tween_callback(dome.queue_free)

static var _dome_sh: Shader
static func _dome_shader() -> Shader:
	if _dome_sh == null:
		_dome_sh = Shader.new()
		_dome_sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float fade = 1.0;
uniform float strength = 1.0;
uniform float dashed = 0.0;            // 1: a harmless blast, its rim in dashes
void fragment() {
	float f = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(f, 3.0);
	rim *= mix(1.0, step(0.5, fract(UV.x * 28.0)), dashed);
	// faint bands round it, stylised, like a drawn shell
	float band = 0.5 + 0.5 * sin(UV.y * 120.0);
	ALBEDO = tint.rgb * (0.12 + 0.05 * band + 1.3 * rim) * fade * strength;
}
"""
	return _dome_sh

static var _ring_sh: Shader
static func _ring_shader() -> Shader:
	if _ring_sh == null:
		_ring_sh = Shader.new()
		_ring_sh.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_add, shadows_disabled;
#include "res://scripts/floor_mark.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.3, 1.0);
uniform float fade = 1.0;
uniform float edge_hit = 0.2;          // the damage at the rim, as a share of the heart's
// a band just inside `at` (of the reach), thicker and brighter the harder it hits there
float band(float d, float at, float w) {
	float k = mix(1.0, edge_hit, at);
	float th = 0.035 + 0.045 * k;
	return smoothstep(at - th - w, at - th * 0.45, d) * (1.0 - smoothstep(at - 0.005 - w, at, d)) * (0.7 + 0.7 * k);
}
void fragment() {
	vec3 on = floor_mark(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, CAMERA_POSITION_WORLD);
	float d = length(on.xy);
	float w = min(fwidth(d) * 1.5, 0.08);
	float rings = band(d, 1.0, w) + band(d, 2.0 / 3.0, w) + band(d, 1.0 / 3.0, w);
	float fill = (1.0 - smoothstep(1.0 - w, 1.0, d)) * (0.03 + 0.14 * mix(1.0, edge_hit, clamp(d, 0.0, 1.0)));
	ALBEDO = tint.rgb * (rings * 1.4 + fill) * fade * on.z;
}
"""
	return _ring_sh

# ----------------------------------------------------------------- blood --

# A wound at `pos`, the round having come along `dir`. `amount` 1.0 is a rifle
# hit; a headshot or a heavy round is more. `exclude` keeps the casts that find
# the wall behind from stopping on the body itself.
static func blood(scene: Node, pos: Vector3, dir: Vector3, amount := 1.0, exclude: Array[RID] = [], splat := true) -> void:
	if scene == null:
		return
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.UP
	var a := clampf(amount, 0.5, 2.2)
	var sa := sqrt(a)
	# the entry wound kicks a mist and a spatter back toward the shooter (the
	# side you see); the exit throws its spray on along the path, onto the wall
	var mist := _emitter(scene, pos, _sprite("mist", "smoke", false), int(5.0 * a) + 3, 0.55)
	mist.direction = -d * 0.6 + Vector3(0.0, 0.5, 0.0)
	mist.spread = 60.0
	mist.initial_velocity_min = 0.5
	mist.initial_velocity_max = 1.9 * sa
	mist.damping_min = 3.0
	mist.damping_max = 5.0
	mist.gravity = Vector3(0.0, -1.2, 0.0)
	mist.scale_amount_min = 0.1 * minf(sa, 1.2)
	mist.scale_amount_max = 0.22 * minf(sa, 1.2)
	mist.scale_amount_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.9)])
	mist.angle_max = 360.0
	mist.color_ramp = _ramp([[0.0, Color(0.22, 0.014, 0.01, 0.55)], [0.4, Color(0.17, 0.01, 0.008, 0.3)], [1.0, Color(0.12, 0.008, 0.006, 0.0)]])
	var back := _emitter(scene, pos, _rod("drop", Color(0.4, 0.025, 0.02), 0.05, 0.014, false), int(9.0 * a) + 3, 0.7)
	back.particle_flag_align_y = true
	back.direction = -d * 0.45 + Vector3(0.0, 0.65, 0.0)
	back.spread = 70.0
	back.initial_velocity_min = 1.5
	back.initial_velocity_max = 4.5 * sa
	back.gravity = Vector3(0.0, -15.0, 0.0)
	back.scale_amount_min = 0.5
	back.scale_amount_max = 1.4
	back.lifetime_randomness = 0.4
	var exit := _emitter(scene, pos, _rod("drop", Color(0.4, 0.025, 0.02), 0.05, 0.014, false), int(7.0 * a) + 2, 0.6)
	exit.particle_flag_align_y = true
	exit.direction = d + Vector3(0.0, 0.2, 0.0)
	exit.spread = 24.0
	exit.initial_velocity_min = 3.0
	exit.initial_velocity_max = 8.0 * sa
	exit.gravity = Vector3(0.0, -14.0, 0.0)
	exit.scale_amount_min = 0.6
	exit.scale_amount_max = 1.6
	exit.lifetime_randomness = 0.4
	Sfx.play_3d(scene, pos, "flesh", -7.0 + 3.0 * minf(amount - 1.0, 1.0), randf_range(0.85, 1.15))
	if not splat:
		return
	var w := (scene as Node3D).get_world_3d() if scene is Node3D else null
	if w == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos + d * 0.3, pos + d * (2.4 + amount))
	q.exclude = exclude
	var hit := w.direct_space_state.intersect_ray(q)
	if not hit.is_empty() and not (hit.collider is Node and ((hit.collider as Node).is_in_group("bots") or (hit.collider as Node).is_in_group("player"))):
		decal(scene, "blood", hit.position, hit.normal, randf_range(0.9, 1.5) * amount, 0.4, 45.0, d)
	if randf() < 0.45:
		var g := _ground(scene, pos + d * 0.4, 2.6, exclude)
		if not g.is_empty() and not (g.collider is Node and (g.collider as Node).is_in_group("bots")):
			decal(scene, "blood", g.position, g.normal, randf_range(0.5, 0.9) * amount, 0.4, 45.0, d)

# A death: a burst of blood all round, pieces that fly and splash where they
# land, and a pool spreading under the body. `violent` (a blast, a huge hit)
# throws more of everything further.
static func gibs(scene: Node, pos: Vector3, scale := 1.0, cloth := Color(0.2, 0.2, 0.2), violent := false, exclude: Array[RID] = []) -> void:
	if scene == null:
		return
	var k := 1.6 if violent else 1.0
	for i in 2:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 0.8), randf_range(-1.0, 1.0))
		blood(scene, pos + Vector3(0.0, randf_range(-0.2, 0.3), 0.0), d, 1.3 * k, exclude, i == 0)
	var ch := Chunks.new()
	scene.add_child(ch)
	ch.hold = 9.0
	ch.sound = "flesh"
	ch.exclude = exclude
	var sc := scene
	ch.on_land = func(at: Vector3, n: Vector3) -> void:
		if is_instance_valid(sc) and randf() < 0.6:
			decal(sc, "blood", at, n, randf_range(0.3, 0.55), 0.3, 40.0)
	var meat := _lit("meat", Color(0.24, 0.025, 0.02), 0.32, 0.0, 0.03)
	var cl := _lit("cloth%d" % cloth.to_rgba32(), cloth, 0.85)
	var rocks := _rocks()
	var n := int((5.0 if not violent else 11.0) * maxf(scale, 1.0))
	for i in n:
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.5, 1.3), randf_range(-1.0, 1.0)).normalized()
		ch.add(rocks[i % rocks.size()], cl if i % 3 == 2 else meat, pos + d * 0.2,
			d * randf_range(1.2, 3.5) * (1.4 if violent else 1.0), randf_range(0.05, 0.1) * scale * (1.25 if violent else 1.0),
			Vector3(randf_range(0.6, 1.4), randf_range(0.35, 0.7), randf_range(0.6, 1.2)))
	pool(scene, pos, 1.5 * scale * k, exclude)
	if violent:
		Sfx.play_3d(scene, pos, "gib", 0.0, randf_range(0.9, 1.1))

# A man the anti-tank rifle's round went through (2026-12-08, asked for: it
# "should properly gib/pulverize normal-tier troops (anything smaller than the
# brute)"): nothing of him is left to fall. Blood blown out along the round's
# line `dir` (on whatever wall is behind him) and all round, a red mist hanging
# where he stood, three times a blast-death's pieces thrown mostly the way the
# round went, from his whole height, some of them his kit's cloth, a smear of
# blood down the floor along the line and a pool. bot.gd hides the body. A
# charge can do it to a whole squad in one tick, and each man is 2 to 3 ms of
# pieces to make: PULP_PER_TICK of them go at once, the rest a tick or two on.
const PULP_PER_TICK := 1
static var _pulp_tick := -1
static var _pulp_n := 0

static func pulverize(scene: Node, pos: Vector3, dir: Vector3, scale := 1.0, cloth := Color(0.2, 0.2, 0.2), exclude: Array[RID] = []) -> void:
	if scene == null:
		return
	var tick := Engine.get_physics_frames()
	if tick != _pulp_tick:
		_pulp_tick = tick
		_pulp_n = 0
	_pulp_n += 1
	if scene.is_inside_tree():
		var tree := scene.get_tree()
		for i in (_pulp_n - 1) / PULP_PER_TICK:
			await tree.physics_frame
			if not is_instance_valid(scene) or not scene.is_inside_tree():
				return
	var fwd := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	for i in 4:
		var d := (fwd * (1.4 if i < 2 else 0.4) + Vector3(randf_range(-0.6, 0.6), randf_range(-0.1, 0.5), randf_range(-0.6, 0.6))).normalized()
		blood(scene, pos + Vector3(0.0, randf_range(-0.5, 0.4) * scale, 0.0), d, 2.2, exclude, i < 2)
	var mist := _emitter(scene, pos, _sprite("dust", "smoke", false, true), int(18.0 * _smoke_share(pos, 18, true)), 2.2)
	Build.props(mist, {
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 0.45 * scale,
		direction = fwd, spread = 70.0, initial_velocity_min = 0.6, initial_velocity_max = 3.2,
		damping_min = 2.5, damping_max = 4.0, gravity = Vector3(0.0, -0.9, 0.0),
		scale_amount_min = 0.8 * scale, scale_amount_max = 1.7 * scale, angle_max = 360.0,
		scale_amount_curve = _curve([Vector2(0.0, 0.6), Vector2(1.0, 1.7)]),
		color_ramp = _ramp([[0.0, Color(0.42, 0.03, 0.02, 0.0)], [0.06, Color(0.4, 0.03, 0.02, 0.9)], [0.5, Color(0.34, 0.03, 0.02, 0.55)], [1.0, Color(0.28, 0.03, 0.02, 0.0)]]),
	})
	var ch := Chunks.new()
	scene.add_child(ch)
	ch.hold = 9.0
	ch.sound = "flesh"
	ch.exclude = exclude
	var sc := scene
	ch.on_land = func(at: Vector3, n: Vector3) -> void:
		if is_instance_valid(sc) and randf() < 0.5:
			decal(sc, "blood", at, n, randf_range(0.3, 0.6), 0.3, 40.0)
	var meat := _lit("meat", Color(0.24, 0.025, 0.02), 0.32, 0.0, 0.03)
	var cl := _lit("cloth%d" % cloth.to_rgba32(), cloth, 0.85)
	var rocks := _rocks()
	var n := int(26.0 * maxf(scale, 1.0))
	for i in n:
		var d := (fwd * randf_range(0.4, 1.6) + Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.2), randf_range(-1.0, 1.0))).normalized()
		var at := pos + Vector3(0.0, randf_range(-0.85, 0.75) * scale, 0.0) + d * 0.15
		ch.add(rocks[i % rocks.size()], cl if i % 3 == 2 else meat, at, d * randf_range(2.0, 7.5),
			(randf_range(0.16, 0.24) if i < 5 else randf_range(0.07, 0.16)) * scale, Vector3(randf_range(0.6, 1.4), randf_range(0.35, 0.75), randf_range(0.6, 1.3)))
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	for i in 3:
		var g := _ground(scene, pos + flat * (0.8 + 1.1 * float(i)), 3.0, exclude)
		if not g.is_empty() and not (g.collider is Node and (g.collider as Node).is_in_group("bots")):
			decal(scene, "blood", g.position, g.normal, randf_range(0.9, 1.4) - 0.2 * float(i), 0.5, 60.0, flat)
	pool(scene, pos, 2.0 * scale, exclude)
	Sfx.play_3d(scene, pos, "gib", 4.0, randf_range(0.85, 1.0))

# A pool of blood spreading out under a body over a few seconds.
static func pool(scene: Node, pos: Vector3, size: float, exclude: Array[RID] = []) -> void:
	var g := _ground(scene, pos, 3.0, exclude)
	if g.is_empty():
		return
	var d := decal(scene, "blood", g.position, g.normal, 0.3, 0.5, 90.0)
	if d == null:
		return
	var tw := d.create_tween()
	tw.tween_property(d, "size", Vector3(size, 0.5, size), 3.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

# Something of stone breaking up (a gargoyle): broken pieces of it thrown
# down, a burst of grit and a cloud of dust.
static func rubble(scene: Node, pos: Vector3, scale := 1.0, col := Color(0.5, 0.48, 0.45)) -> void:
	if scene == null:
		return
	var ch := Chunks.new()
	scene.add_child(ch)
	ch.sound = "impact"
	ch.hold = 8.0
	var mat := _lit("stone%d" % col.to_rgba32(), col, 0.9)
	var rocks := _rocks()
	for i in int(10.0 * scale):
		var d := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 0.8), randf_range(-1.0, 1.0)).normalized()
		ch.add(rocks[i % rocks.size()], mat, pos + d * 0.3, d * randf_range(1.5, 5.0), randf_range(0.07, 0.18) * scale)
	impact(scene, pos, Vector3.UP, Color(0.8, 0.75, 0.68), 1.4 * scale, false, false)
	var dk := _emitter(scene, pos, _sprite("dust", "smoke", false, true), int(12.0 * scale) + 4, 2.2)
	dk.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dk.emission_sphere_radius = 0.5 * scale
	dk.direction = Vector3.UP
	dk.spread = 180.0
	dk.initial_velocity_min = 0.8
	dk.initial_velocity_max = 3.0 * scale
	dk.damping_min = 2.0
	dk.damping_max = 3.5
	dk.gravity = Vector3(0.0, -0.6, 0.0)
	dk.scale_amount_min = 0.6 * scale
	dk.scale_amount_max = 1.3 * scale
	dk.scale_amount_curve = _curve([Vector2(0.0, 0.5), Vector2(1.0, 1.8)])
	dk.angle_max = 360.0
	dk.color_ramp = _ramp([[0.0, Color(0.62, 0.6, 0.56, 0.0)], [0.1, Color(0.6, 0.58, 0.54, 0.7)], [1.0, Color(0.58, 0.56, 0.53, 0.0)]])

# ------------------------------------------------------------ projectiles --

# A soft round glow, white, for halos (additive, tinted by the material).
# A fracture, for SUNDER's mark (main.gd at_mark): cracks running out from a
# struck point, jagged, branching and thinning as they go, white-hot along
# their cores in a blue glow, on clear. `v` picks one of three (each made once).
static func crack_tex(v: int) -> Texture2D:
	var key := "crack%d" % (v % 3)
	if _t.has(key):
		return _t[key]
	const SIZE := 192
	var core := PackedFloat32Array()
	core.resize(SIZE * SIZE)
	var glow := PackedFloat32Array()
	glow.resize(SIZE * SIZE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151 + 97 * (v % 3)
	var c := Vector2(SIZE, SIZE) * 0.5
	# the cracks: [from, heading, width, length left], each walked out in steps,
	# now and then throwing off a thinner branch to one side
	var todo: Array = []
	var arms := 8 + rng.randi_range(0, 2)
	for i in arms:
		var h := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / float(arms)
		todo.append([c + Vector2.from_angle(h) * rng.randf_range(2.0, 6.0), h, rng.randf_range(2.0, 2.8), rng.randf_range(58.0, 88.0)])
	while not todo.is_empty():
		var a: Array = todo.pop_back()
		var p: Vector2 = a[0]
		var h: float = a[1]
		var w: float = a[2]
		var left: float = a[3]
		var total := left
		while left > 0.0:
			var step := rng.randf_range(3.0, 6.5)
			h += rng.randf_range(-0.42, 0.42)
			var q := p + Vector2.from_angle(h) * step
			var wq := w * clampf(left / total, 0.25, 1.0)
			_crack_seg(core, glow, SIZE, p, q, wq)
			p = q
			left -= step
			if rng.randf() < 0.1 and wq > 0.8:
				todo.append([p, h + rng.randf_range(0.5, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0), wq * 0.7, left * rng.randf_range(0.35, 0.6)])
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var cv := clampf(core[i], 0.0, 1.0)
			var gv := clampf(glow[i], 0.0, 1.0)
			# (and a little light in the struck point itself)
			var r := Vector2(x, y).distance_to(c) / (SIZE * 0.5)
			gv = maxf(gv, pow(clampf(1.0 - r * 7.0, 0.0, 1.0), 2.0))
			var col := Color(0.25, 0.6, 1.0).lerp(Color(0.92, 0.97, 1.0), cv)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(maxf(cv, gv * 0.75), 0.0, 1.0)))
	img.generate_mipmaps()
	_t[key] = ImageTexture.create_from_image(img)
	return _t[key]

# One step of a crack: its core `w` across, its glow a few pixels round it.
static func _crack_seg(core: PackedFloat32Array, glow: PackedFloat32Array, size: int, a: Vector2, b: Vector2, w: float) -> void:
	var reach := w + 5.0
	var lo := Vector2i(floori(minf(a.x, b.x) - reach), floori(minf(a.y, b.y) - reach)).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	var hi := Vector2i(ceili(maxf(a.x, b.x) + reach), ceili(maxf(a.y, b.y) + reach)).clamp(Vector2i.ZERO, Vector2i(size - 1, size - 1))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var d := Geometry2D.get_closest_point_to_segment(Vector2(x, y) + Vector2(0.5, 0.5), a, b).distance_to(Vector2(x, y) + Vector2(0.5, 0.5))
			var i := y * size + x
			core[i] = maxf(core[i], clampf(1.0 - (d - w * 0.5), 0.0, 1.0))
			glow[i] = maxf(glow[i], exp(-d / (1.6 + w)) * clampf(1.0 - d / reach, 0.0, 1.0))

# A soft white dot, fading straight to nothing at its edge: the puff that smoke,
# spray and dust are drawn with (the drop pods', the falls' spray).
static func soft_dot() -> Texture2D:
	if not _t.has("soft_dot"):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		Build.props(gt, {gradient = g, fill = GradientTexture2D.FILL_RADIAL, fill_from = Vector2(0.5, 0.5), fill_to = Vector2(0.5, 0.0), width = 64, height = 64})
		_t["soft_dot"] = gt
	return _t["soft_dot"]

static func _glow_tex() -> Texture2D:
	if not _t.has("glow"):
		var size := 64
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for py in size:
			for px in size:
				var dx := (float(px) + 0.5) / float(size) - 0.5
				var dy := (float(py) + 0.5) / float(size) - 0.5
				var r := sqrt(dx * dx + dy * dy) * 2.0
				var a := pow(clampf(1.0 - r, 0.0, 1.0), 2.2)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
		img.generate_mipmaps()
		_t["glow"] = ImageTexture.create_from_image(img)
	return _t["glow"]

# The materials of a round of colour `col`, shared by every round that colour:
# its white-hot core, the halo round it, the streak it draws behind it.
static func round_mats(col: Color) -> Dictionary:
	var key := "round%d" % col.to_rgba32()
	if _m.has(key):
		return _m[key]
	var core := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = col.lerp(Color(1.0, 1.0, 1.0), 0.6),
		emission_enabled = true, emission = col.lerp(Color(1.0, 1.0, 1.0), 0.4),
		emission_energy_multiplier = 5.0,
	})
	var halo := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = _glow_tex(),
		albedo_color = Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, 0.85),
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var tail := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = _tex("streak"),
		albedo_color = Color(col.r * 1.6, col.g * 1.6, col.b * 1.6, 1.0),
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	var d := {"core": core, "halo": halo, "tail": tail}
	_m[key] = d
	return d

static func shared_mesh(name: String) -> Mesh:
	if _m.has(name):
		return _m[name]
	var m: Mesh
	match name:
		"core":
			var s := SphereMesh.new()
			Build.props(s, {radius = 1.0, height = 2.0, radial_segments = 10, rings = 5})
			m = s
		"halo":
			var q := QuadMesh.new()
			q.size = Vector2(1.0, 1.0)
			m = q
		_:
			var p := PlaneMesh.new()
			p.size = Vector2(1.0, 1.0)
			m = p
	_m[name] = m
	return m

# Build everything shared up front (called as a level loads), so the first blast
# or wound of a fight doesn't stall it making textures.
static func warm() -> void:
	ContactArt.warm()
	_tex("smoke")
	_glow_tex()
	_rocks()
	_sprite("fire", "fire", true)
	_sprite("smoke", "smoke", false, true)
	_sprite("dust", "smoke", false, true)
	_sprite("mist", "smoke", false)
	_sprite("trail_smoke", "smoke", false, true)
	_rod("spark", Color(1.0, 1.0, 1.0), 0.09, 0.008)
	_rod("chip", Color(0.22, 0.21, 0.2), 0.02, 0.016, false)
	_rod("drop", Color(0.36, 0.02, 0.015), 0.05, 0.014, false)
	for c in [Color(1.0, 0.6, 0.25), Color(1.0, 0.35, 0.18), Color(1.0, 0.2, 0.1), Color(0.5, 0.72, 1.0), Color(1.0, 0.55, 0.22), Color(1.0, 0.45, 0.15)]:
		round_mats(c)
	for n in ["core", "halo", "tail"]:
		shared_mesh(n)

# Draw every material the effects use once, invisibly small, right in front of
# the camera, while the level is still settling in; keep one decal of every
# texture parked far below the world so the decal atlas already holds them; and
# synthesize the sounds. Without it the first blast or wound of a fight stalls
# the game while its shaders compile and its atlas rebuilds.
static func prime(scene: Node3D) -> void:
	warm()
	for s in ["explosion", "flesh", "gib", "whistle", "impact", "brass"]:
		Sfx._stream(s)
	var vp := scene.get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	var holder := Node3D.new()
	scene.add_child(holder)
	if cam != null:
		holder.global_position = cam.global_position - cam.global_transform.basis.z * 0.6
	holder.scale = Vector3.ONE * 0.002
	var meshes: Array = [_m["fire"], _m["smoke"], _m["dust"], _m["mist"], _m["trail_smoke"], _m["spark"], _m["chip"], _m["drop"]]
	for mesh in meshes:
		var p := CPUParticles3D.new()
		Build.props(p, {
			mesh = mesh, amount = 1, lifetime = 0.5, local_coords = true, gravity = Vector3.ZERO,
			initial_velocity_max = 0.0, particle_flag_align_y = mesh is BoxMesh,
			color_ramp = _ramp([[0.0, Color(1, 1, 1, 1)], [1.0, Color(1, 1, 1, 1)]]),
		})
		holder.add_child(p)
	var solids: Array = []
	for k in _m.keys():
		if String(k).begins_with("round"):
			var d: Dictionary = _m[k]
			solids.append([shared_mesh("core"), d["core"]])
			solids.append([shared_mesh("halo"), d["halo"]])
			solids.append([shared_mesh("tail"), d["tail"]])
	for mat in [_lit("debris", Color(0.3, 0.28, 0.26), 0.95), _lit("ember", Color(1.0, 0.36, 0.08), 0.9, 0.0, 1.4),
			_lit("meat", Color(0.24, 0.025, 0.02), 0.32, 0.0, 0.03)]:
		solids.append([_rocks()[0], mat])
	var fm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		blend_mode = BaseMaterial3D.BLEND_MODE_ADD, albedo_texture = _tex("fire"),
		billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED, cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	solids.append([shared_mesh("halo"), fm])
	var rm := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = _tex("ring"), cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	solids.append([shared_mesh("tail"), rm])
	for s in solids:
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		var mat: Material = s[1]
		# A billboard ignores its node's scale, so shrinking the holder does not
		# hide it: it drew full size in the player's face for the first 0.6 s of
		# every level. Draw a see-through copy (same shader, so it still primes).
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED \
				and not (mat as BaseMaterial3D).billboard_keep_scale:
			var see := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
			see.albedo_color.a = 0.0
			mat = see
		mi.material_override = mat
		holder.add_child(mi)
	var tree := scene.get_tree()
	if tree != null:
		tree.create_timer(0.6, false).timeout.connect(holder.queue_free)
	# the parked decals, one per texture, kept for the life of the level
	var park := Node3D.new()
	scene.add_child(park)
	park.global_position = Vector3(0.0, -5000.0, 0.0)
	for k in 4:
		var d := Decal.new()
		d.texture_albedo = _tex("blood%d" % k)
		d.texture_orm = _tex("blood%d_orm" % k)
		d.size = Vector3(0.01, 0.01, 0.01)
		park.add_child(d)
	for t in ["scorch0", "scorch1", "hole0", "hole1", "hole2"]:
		var d := Decal.new()
		d.texture_albedo = _tex(t)
		d.size = Vector3(0.01, 0.01, 0.01)
		park.add_child(d)
