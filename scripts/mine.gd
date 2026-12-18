extends Node3D
# A minelayer's mine (2026-12-09, asked for: minelayer drones that "dont attack
# but lay mines across your pathways that persist and only go off when you
# either shoot them or walk over them"). A minelayer (bot.gd is_minelayer)
# drops it (drop); it falls, lands on whatever is under it, and arms ARM after.
# It stays for the rest of the map. Stepped on (you within STEP_R across its
# top, your feet within STEP_UP over it) it clicks and goes off FUSE later; your
# round (Main._src set: every gun of yours sets it) or a blast of yours (your
# grenades and charges call blast_near) sets it off at once. Nothing of the
# garrison's does. It hurts you, DMG at its heart to DMG_EDGE at REACH, and the
# garrison DMG_MEN to DMG_MEN_EDGE (shot among them, it is a weapon), each only
# with nothing between; it throws you a little (C4.push_player). Its light
# blinks slowly, and fast with a tick while you are within WARN. When the map is
# cleared every mine goes dark and stays harmless (main _level_complete:
# disarm). At most Main.MINE_CAP are down on a map at once.
#   Made bigger and brighter the same day (asked for: "larger, have a much more
# noticeable glow, and have that glow penetrate through water in the flooded
# levels"): SIZE times the first model, a steady red halo (AURA) and a light on
# the ground round it (GLOW_*) as well as the blink, which flares both; under a
# flood the halo and the light are lifted to the water's surface over it
# (_surface: the flood's water is opaque, and it hid a mine whole).

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const C4 = preload("res://scripts/c4.gd")

const HIT_LAYER := 1 << 9          # a round finds it (the enemies' hitboxes' layer), nothing walks into it
const GRAVITY := 20.0
const ARM := 1.4                   # landed, armed this long after (its light steady till then)
const STEP_R := 1.05
const STEP_UP := 1.4
const FUSE := 0.16
const WARN := 7.0
const BLINK := 1.1                 # its light's beat, and within WARN...
const BLINK_NEAR := 0.3            # ...this, with a tick
const DMG := 45.0                   # (Egret's shell at its heart: barrage.gd)
const DMG_EDGE := 10.0
const REACH := 4.5
const DMG_MEN := 160.0
const DMG_MEN_EDGE := 30.0
const THROW := 9.0                 # what it throws you with at its heart (C4's 24) down to...
const THROW_EDGE := 3.0            # ...this at REACH
const SIZE := 1.6                  # the whole model, against the first (0.21 m across the radius)
const R := 0.21 * SIZE             # its radius
const AURA := 1.5                  # the steady halo's size (m)...
const AURA_A := 0.42               # ...and how strong
const FLARE := 2.4                 # the blink's halo
const GLOW_RANGE := 3.4            # its light on the ground round it
const GLOW_E := 0.9                # steady (dim till armed)...
const GLOW_BLINK := 4.0            # ...and on the blink
const LED := Color(1.0, 0.12, 0.06)

static var _meshes := {}

var _vy := 0.0
var _drift := Vector3.ZERO         # a little of the minelayer's way as it fell
var _landed := false
var _armed := false
var _done := false
var _dark := false
var _t := 0.0
var _blink_t := 0.0
var _life := 6.0                   # falling: one that never lands is gone
var _lit: Node3D                   # the light on (blinking)
var _aura: Node3D                  # the steady halo and the light (at the water's surface under a flood)
var _glow: OmniLight3D
var _pl: Node3D

func _ready() -> void:
	add_to_group("mine")
	_build()

# Let go at `from` (the minelayer's belly), falling.
func drop(from: Vector3, vel := Vector3.ZERO) -> void:
	global_position = from
	_vy = minf(vel.y, 0.0)
	_drift = Vector3(vel.x, 0.0, vel.z) * 0.3

func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if not _landed:
		_fall(delta)
		return
	if _dark:
		return
	if not _armed:
		if _t >= ARM:
			_armed = true
			_glow.light_energy = GLOW_E
			Sfx.play_3d(self, global_position, "mine_tick", -6.0, 0.8)
		return
	if _pl == null or not is_instance_valid(_pl):
		_pl = get_tree().get_first_node_in_group("player") as Node3D
		if _pl == null:
			return
	var to := _pl.global_position - global_position
	var flat := Vector2(to.x, to.z).length()
	var near := flat < WARN and absf(to.y) < 4.0
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blink_t = BLINK_NEAR if near else BLINK
		_lit.visible = true
		_glow.light_energy = GLOW_BLINK
		get_tree().create_timer(0.12, false).timeout.connect(func() -> void:
			if is_instance_valid(_lit):
				_lit.visible = false
				_glow.light_energy = GLOW_E)
		if near:
			Sfx.play_3d(self, global_position, "mine_tick", -12.0, 1.0)
	# stepped on (not by a puppet, nor flying through it)
	if flat < STEP_R and to.y > -0.4 and to.y < STEP_UP and not bool(_pl.get("puppet")) and not Main._noclip \
			and not bool(_pl.get("_dying")):
		_done = true
		_lit.visible = true
		Sfx.play_3d(self, global_position, "mine_click", -2.0, 1.0)
		get_tree().create_timer(FUSE, false).timeout.connect(_explode)

func _fall(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	_vy -= GRAVITY * delta
	var step := Vector3(_drift.x, _vy, _drift.z) * delta
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.05, global_position + step + Vector3.DOWN * 0.05, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position += step
		rotation.x += delta * 3.0
		return
	_land(hit.position, hit.normal)

# Down: lying on what it hit, flat to it (tipped no more than 35 degrees), and
# something a round can find.
func _land(at: Vector3, n: Vector3) -> void:
	_landed = true
	_t = 0.0
	if n.angle_to(Vector3.UP) > deg_to_rad(35.0):
		n = Vector3.UP.slerp(n, 0.5).normalized()
	var x := n.cross(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	global_transform = Transform3D(Basis(x, n, x.cross(n)), at)
	var body := Hit.new()
	body.mine = self
	Build.props(body, {collision_layer = HIT_LAYER, collision_mask = 0})
	body.add_to_group("c4hit")              # (your shotgun's pellets set it off as they do a charge: projectile.gd)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = R + 0.04
	cyl.height = 0.16 * SIZE
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.06 * SIZE, 0.0)
	body.add_child(cs)
	add_child(body)
	Sfx.play_3d(self, at, "mine_land", -3.0, randf_range(0.94, 1.06))
	var top := _surface(at)
	_aura.global_position = Vector3(at.x, maxf(at.y + 0.12, top + 0.05), at.z)
	_aura.visible = true
	if top > at.y + 0.02:
		_lit.top_level = true             # (the blink with it, on the water)
		_lit.global_position = _aura.global_position + Vector3(0.0, 0.02, 0.0)

# Where the water stands over `at`, or -INF: the flood's surface, or the map's own
# water (Main._wet_fn) found by stepping up out of it.
func _surface(at: Vector3) -> float:
	if not Main.wet_at(at):
		return -INF
	if not Main._wet_fn.is_valid() and Main._flood_y > -INF:
		return Main._flood_y
	var y := at.y
	for i in 60:
		if not Main.wet_at(Vector3(at.x, y + 0.05, at.z)):
			break
		y += 0.05
	return y + 0.05 - 0.15

# A blast of yours went off at `at`, reaching `reach` (grenade.gd, c4.gd).
func blast_near(at: Vector3, reach: float) -> void:
	if _landed and not _done and global_position.distance_to(at) <= reach + 0.3:
		detonate(0.1)

func detonate(delay := 0.0) -> void:
	if _done:
		return
	_done = true
	if delay > 0.0:
		get_tree().create_timer(delay, false).timeout.connect(_explode)
	else:
		_explode()

# The map cleared: dark, and harmless for good.
func disarm() -> void:
	if _done:
		return
	_dark = true
	if _lit != null:
		_lit.visible = false
	if _aura != null:
		_aura.visible = false
	for c in get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh == _meshes["led"]:
			(c as MeshInstance3D).visible = false   # (its standing light out too)
	for c in get_children():
		if c is StaticBody3D:
			c.queue_free()                 # (no round finds it now)

func _explode() -> void:
	if not is_inside_tree():
		return
	var up := global_basis.y
	var pos := global_position + up * 0.1
	var space := get_world_3d().direct_space_state
	# you
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl != null and pl.has_method("take_damage"):
		var mid := pl.global_position + Vector3(0.0, 0.9, 0.0)
		var d := minf(mid.distance_to(pos), pl.global_position.distance_to(pos))
		if d < REACH and _clear(space, pos, mid, pl):
			Main._hurt_by = "MINE"   # (RUN HISTORY)
			pl.take_damage(lerpf(DMG, DMG_EDGE, d / REACH), pos)
			Main._hurt_by = ""
	# the garrison (the dead thrown away from it)
	var outer_at := Main._blast_at
	Main._blast_at = pos
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and is_instance_valid(b) and b.has_method("take_damage") and b.get("_dead") != true:
			var bm := (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
			var d := pos.distance_to(bm)
			if d < REACH + 0.5 and _clear(space, pos, bm, b):
				b.take_damage(lerpf(DMG_MEN, DMG_MEN_EDGE, clampf(d / REACH, 0.0, 1.0)), bm)
	Main._blast_at = outer_at
	C4.push_player(self, pos, REACH, THROW, THROW_EDGE)
	if pl != null and pl.has_method("add_shake"):
		pl.add_shake(clampf(1.0 - pos.distance_to(pl.global_position) / 30.0, 0.0, 1.0) * 0.22)
	var scene := get_tree().current_scene
	Sfx.play_3d(scene, pos, "explosion", 3.0, randf_range(0.95, 1.05))
	Fx.decal(scene, "scorch", pos, up, 2.0, 0.4, 45.0)
	queue_free()
	Fx.explosion(scene, pos, 1.3, Color(1.0, 0.5, 0.2), up)

# Nothing solid between the blast and `to` (`who` itself is not in the way).
static func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, who: Node) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + (to - from).normalized() * 0.05, to, 1)
	if who is CollisionObject3D:
		q.exclude = [(who as CollisionObject3D).get_rid()]
	return space.intersect_ray(q).is_empty()

# ---- its look: a squat drum of olive plate, a hazard band round it, a
# pressure plate with three prongs on top, and a red light at its edge (the
# meshes made once, shared) ----
func _build() -> void:
	if _meshes.is_empty():
		var olive := Build.mat({albedo_color = Color(0.2, 0.22, 0.16), roughness = 0.62, metallic = 0.35})
		var dark := Build.mat({albedo_color = Color(0.06, 0.06, 0.065), roughness = 0.5, metallic = 0.6})
		var band := Build.mat({albedo_color = Color(0.62, 0.46, 0.1), roughness = 0.7})
		var led_off := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(0.4, 0.04, 0.02)})   # (a dim point even in the dark)
		var led_on := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = LED * 2.0})
		var halo := Build.mat({
			shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
			blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
			albedo_texture = Fx._glow_tex(), albedo_color = Color(LED.r, LED.g, LED.b, 0.9),
		})
		var aura := halo.duplicate() as StandardMaterial3D
		aura.albedo_color = Color(LED.r, LED.g, LED.b, AURA_A)
		var k := SIZE
		_meshes["body"] = _cyl(R, R * 0.92, 0.075 * k, olive, 20)
		_meshes["band"] = _cyl(R + 0.006 * k, R + 0.006 * k, 0.022 * k, band, 20)
		_meshes["lip"] = _cyl(R * 0.94, R, 0.016 * k, dark, 20)
		_meshes["plate"] = _cyl(R * 0.6, R * 0.62, 0.022 * k, dark, 16)
		_meshes["prong"] = _cyl(0.011 * k, 0.008 * k, 0.05 * k, dark, 6)
		_meshes["led"] = _sphere(0.017 * k, led_off)
		_meshes["led_on"] = _sphere(0.02 * k, led_on)
		var hq := QuadMesh.new()
		hq.size = Vector2(FLARE, FLARE)
		hq.material = halo
		_meshes["halo"] = hq
		var aq := QuadMesh.new()
		aq.size = Vector2(AURA, AURA)
		aq.material = aura
		_meshes["aura"] = aq
	var k := SIZE
	for part: Array in [["lip", 0.008], ["body", 0.05], ["band", 0.05], ["plate", 0.096]]:
		_part(_meshes[part[0]], Vector3(0.0, float(part[1]) * k, 0.0), self)
	for i in 3:
		var a := TAU * float(i) / 3.0
		_part(_meshes["prong"], Vector3(cos(a) * 0.045 * k, 0.125 * k, sin(a) * 0.045 * k), self)
	var at := Vector3(R * 0.78, 0.09 * k, 0.0)
	_part(_meshes["led"], at, self)
	_lit = Node3D.new()
	_lit.position = at
	_lit.visible = false
	add_child(_lit)
	_part(_meshes["led_on"], Vector3.ZERO, _lit)
	_part(_meshes["halo"], Vector3(0.0, 0.03, 0.0), _lit)
	# the steady glow: a halo and a light, up off the ground (set where it lands)
	_aura = Node3D.new()
	_aura.top_level = true
	_aura.visible = false
	add_child(_aura)
	_part(_meshes["aura"], Vector3.ZERO, _aura)
	_glow = OmniLight3D.new()
	Build.props(_glow, {light_color = LED, light_energy = GLOW_E * 0.4, omni_range = GLOW_RANGE, omni_attenuation = 1.6,
		shadow_enabled = false, position = Vector3(0.0, 0.3, 0.0)})
	_aura.add_child(_glow)

static func _cyl(top: float, bottom: float, h: float, mat: Material, seg: int) -> CylinderMesh:
	var m := CylinderMesh.new()
	Build.props(m, {top_radius = top, bottom_radius = bottom, height = h, radial_segments = seg, rings = 1, material = mat})
	return m

static func _sphere(r: float, mat: Material) -> SphereMesh:
	var m := SphereMesh.new()
	Build.props(m, {radius = r, height = r * 2.0, radial_segments = 8, rings = 4, material = mat})
	return m

func _part(mesh: Mesh, at: Vector3, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = mesh, position = at, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	parent.add_child(mi)

# What a round finds: the mine's own body, which hands a round of yours on as
# the order to go off. (Main._src is set only round your rounds: the garrison's
# never set it off.)
class Hit extends StaticBody3D:
	var mine: Node

	func take_damage(_amount: float, _point: Vector3, _attacker: Node = null) -> void:
		if Main._src != "" and mine != null and is_instance_valid(mine):
			mine.detonate()

	func is_head_point(_point: Vector3) -> bool:
		return false
