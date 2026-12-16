extends Node3D
# THE ERILIM's missile (2026-12-16, asked for: "their missiles travel very
# quickly with a lockon warning, but can be destroyed by shooting it"). Kicked
# out of its tube at EJECT, its motor lights LIGHT_AT later and it runs up to
# SPEED over BOOST. While you are off the ground it steers for where you will
# be, at most TURN a second; once you are down it flies on straight the way it
# was going (an anti-air weapon: the answer to it is to land). It goes off on
# whatever it meets, within FUSE of your middle, or after LIFE: DMG at its
# centre to DMG_EDGE at REACH, to you only, and only with nothing between. Its
# body is a Hit on the hitbox layer in group "c4hit", HIT_R across (rounds find
# it as they find a charge or a mine), and a round of yours knocks it out of
# the air (Main._src is set only round yours: the garrison's leave it).
# In group "er_missile" while it flies: the player's warning counts them.

const Drone = preload("res://scripts/drone.gd")
const Erilim = preload("res://scripts/erilim.gd")
const Build = preload("res://scripts/build.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Main = preload("res://scripts/main.gd")
const Projectile = preload("res://scripts/projectile.gd")   # (CALLED_*: a signalman's call)

const HIT_LAYER := 1 << 9
const EJECT := 16.0
const SPEED := 64.0
const LIGHT_AT := 0.1
const BOOST := 0.35
const TURN := 2.4
const LEAD := 0.5          # the most of your movement it leads, in seconds
const FUSE := 1.6
const LIFE := 4.5
const DMG := 13.0
const DMG_EDGE := 4.0
const REACH := 3.2
const HIT_R := 0.6
const FLAME := Color(1.0, 0.72, 0.42)

var shooter: Node
var target: Node3D
var _dir := Vector3.FORWARD
var _speed := EJECT
var _t := 0.0
var _done := false
var _q: PhysicsRayQueryParameters3D
var _flame: MeshInstance3D
var _trail: CPUParticles3D
var _snd: AudioStreamPlayer3D
var _hurt := 1.0       # fired under a signalman's call: CALLED_DMG, its flame light red
var _called := false

static var _body_mesh: Mesh
static var _mats: Array = []

func launch(from: Vector3, dir: Vector3, by: Node, at: Node3D) -> void:
	shooter = by
	target = at
	_called = by != null and by.has_method("called_in") and by.called_in()
	if _called:
		_hurt = Projectile.CALLED_DMG
	_dir = dir.normalized()
	global_position = from
	_face()
	add_to_group("er_missile")
	_build()
	_q = PhysicsRayQueryParameters3D.new()
	_q.collision_mask = 1
	var ex: Array[RID] = []
	if shooter is CollisionObject3D:
		ex.append((shooter as CollisionObject3D).get_rid())
	_q.exclude = ex

func _face() -> void:
	var up := Vector3.UP if absf(_dir.y) < 0.98 else Vector3.RIGHT
	global_transform.basis = Basis.looking_at(_dir, up)

# Its look: a dark tube with the bays' warhead on its nose (erilim.gd's), four
# fins, the motor's flame behind it, a trail of smoke, its hit sphere, its roar.
func _build() -> void:
	if _body_mesh == null:
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		Drone._zcyl(t, 0.072, 0.072, 0.62, Vector3(0.0, 0.0, 0.31), 12)
		Drone._zcyl(t, 0.05, 0.065, 0.06, Vector3(0.0, 0.0, 0.65), 12)
		for k in 4:
			var b := Basis(Vector3.BACK, PI * 0.25 + PI * 0.5 * float(k))
			Drone._box(t, Vector3(0.012, 0.13, 0.15), Transform3D(b, b * Vector3(0.0, 0.11, 0.54)), 0.003)
		_body_mesh = t.commit()
		_mats = [Build.mat({albedo_color = Color(0.17, 0.17, 0.18), roughness = 0.45, metallic = 0.6}),
			Build.mat({albedo_color = Color(0.5, 0.38, 0.12), roughness = 0.75, metallic = 0.1}),
			Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
				blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
				albedo_texture = Fx._glow_tex(), albedo_color = FLAME}),
			Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
				blend_mode = BaseMaterial3D.BLEND_MODE_ADD, billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED,
				albedo_texture = Fx._glow_tex(), albedo_color = Projectile.CALLED_COL})]
	Drone._mi(self, _body_mesh, _mats[0])
	var nose := Drone._mi(self, (Erilim._meshes() as Dictionary)["nose"], _mats[1])
	nose.scale = Vector3.ONE * 0.85
	_flame = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	q.material = _mats[3] if _called else _mats[2]
	Build.props(_flame, {mesh = q, position = Vector3(0.0, 0.0, 0.78), visible = false,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(_flame)
	var hit := Hit.new()
	hit.missile = self
	Build.props(hit, {collision_layer = HIT_LAYER, collision_mask = 0})
	hit.add_to_group("c4hit")
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = HIT_R
	cs.shape = sh
	hit.add_child(cs)
	add_child(hit)
	_snd = AudioStreamPlayer3D.new()
	Build.props(_snd, {stream = Sfx._stream("er_missile"), volume_db = -4.0, unit_size = 6.0, max_distance = 100.0})
	add_child(_snd)

func _light() -> void:
	_flame.visible = true
	_trail = CPUParticles3D.new()
	Build.props(_trail, {
		mesh = Fx._sprite("dust", "smoke", false, true), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		local_coords = false, amount = 70, lifetime = 1.3, emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE,
		emission_sphere_radius = 0.06, direction = Vector3.BACK, spread = 12.0, initial_velocity_min = 0.5,
		initial_velocity_max = 1.5, gravity = Vector3(0.0, 0.4, 0.0), scale_amount_min = 0.25, scale_amount_max = 0.45,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.4), Vector2(1.0, 2.2)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.55, 0.52, 0.5, 0.0)], [0.08, Color(0.5, 0.48, 0.46, 0.55)], [1.0, Color(0.6, 0.58, 0.56, 0.0)]]),
		position = Vector3(0.0, 0.0, 0.75),
	})
	add_child(_trail)
	_trail.emitting = true              # (once it is in the tree: before, it costs a frame)
	_snd.play()

func _physics_process(delta: float) -> void:
	if _done:
		return
	_t += delta
	if _t >= LIGHT_AT and not _flame.visible:
		_light()
	if _t >= LIGHT_AT:
		_speed = lerpf(EJECT, SPEED, clampf((_t - LIGHT_AT) / BOOST, 0.0, 1.0))
		_flame.scale = Vector3.ONE * randf_range(0.8, 1.2)
	var chest := Vector3.INF
	if target != null and is_instance_valid(target):
		chest = target.global_position + Vector3(0.0, 1.0, 0.0)
		if _t >= LIGHT_AT and _aloft():
			var go := chest.distance_to(global_position) / maxf(_speed, 1.0)
			var tv: Variant = target.get("velocity")
			var aim := chest + ((tv as Vector3) * minf(go, LEAD) if tv is Vector3 else Vector3.ZERO)
			var want := (aim - global_position).normalized()
			var ang := _dir.angle_to(want)
			if ang > 0.0001:
				_dir = _dir.slerp(want, minf(1.0, TURN * delta / ang)).normalized()
	var from := global_position
	var to := from + _dir * _speed * delta
	_q.from = from
	_q.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(_q)
	if not hit.is_empty():
		_burst(hit.position as Vector3)
		return
	global_position = to
	_face()
	if chest != Vector3.INF and to.distance_to(chest) < FUSE:
		_burst(to)
		return
	if _t >= LIFE:
		_burst(to)

func _aloft() -> bool:
	var air: Variant = target.get("_air_t")
	return air is float and float(air) > 0.0

# It goes off: a small blast, and you, if it reaches you through nothing.
func _burst(at: Vector3) -> void:
	_done = true
	var scene := get_tree().current_scene
	Fx.explosion(scene, at, 0.6)
	Sfx.play_3d(scene, at, "explosion", -3.0, randf_range(1.2, 1.35), 30.0)
	if target != null and is_instance_valid(target) and target.has_method("take_damage"):
		var chest := target.global_position + Vector3(0.0, 1.0, 0.0)
		var d := at.distance_to(chest)
		if d < REACH:
			var q := PhysicsRayQueryParameters3D.create(at, chest)
			q.collision_mask = 1
			q.exclude = _q.exclude
			var wall := get_world_3d().direct_space_state.intersect_ray(q)
			if wall.is_empty() or wall.collider == target:
				target.take_damage(lerpf(DMG, DMG_EDGE, d / REACH) * _hurt, at, shooter)
		if d < 9.0 and target.has_method("add_shake"):
			target.add_shake(0.35 * (1.0 - d / 9.0))
	_end()

# Shot down by a round of yours: it bursts in the air, harmless.
func shot_down() -> void:
	if _done:
		return
	_done = true
	var scene := get_tree().current_scene
	Fx.explosion(scene, global_position, 0.35)
	Sfx.play_3d(scene, global_position, "er_pop", 0.0, randf_range(0.92, 1.08), 30.0)
	get_tree().call_group("game", "flash_hitmarker", false)
	_end()

# Gone, its smoke left hanging where it flew.
func _end() -> void:
	remove_from_group("er_missile")
	if _trail != null:
		var at := _trail.global_transform
		remove_child(_trail)
		get_tree().current_scene.add_child(_trail)
		_trail.global_transform = at
		_trail.emitting = false
		get_tree().create_timer(_trail.lifetime + 0.2, false).timeout.connect(_trail.queue_free)
	queue_free()

# What a round finds: the missile's own body.
class Hit extends StaticBody3D:
	var missile: Node

	func take_damage(_amount: float, _point: Vector3, _attacker: Node = null) -> void:
		if Main._src != "" and missile != null and is_instance_valid(missile):
			missile.shot_down()

	func is_head_point(_point: Vector3) -> bool:
		return false
