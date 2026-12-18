extends Node3D
# A warden's hand grenade: lobbed over or round the shield in a short arc,
# bouncing and skittering when it lands. Nothing paints the ground for you;
# the grenade itself is the warning. It is big and plain to see, a red lamp
# on its crown glows and blinks, sparks stream off its fuze while it flies,
# and it chirps, a sound nothing else in the garrison makes, quicker and
# quicker as the fuse burns down. It goes off through the game's
# artillery_impact, so it is a blast like any other.

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Shield = preload("res://scripts/shield.gd")
const Main = preload("res://scripts/main.gd")
const Build = preload("res://scripts/build.gd")
const Projectile = preload("res://scripts/projectile.gd")   # (CALLED_*: a signalman's call)

const GRAVITY := 19.0
const RADIUS := 0.09
const REACH := 4.4            # metres: the blast's reach
const POWER := 0.7            # of artillery_impact's shell (49.5 at the heart)
const GROUND_FUSE := 1.15     # seconds it lies there, after it was meant to land
const BOUNCE := 0.36
const MAX_SPEED := 30.0
const LAMP := Color(1.0, 0.14, 0.05)

var _vel := Vector3.ZERO
var _fuse := 3.0
var _life := 3.0
var _shooter: Node
var _hurt := 1.0                # thrown under a signalman's call: Projectile.CALLED_DMG...
var _lamp_col := LAMP           # ...and its lamp, glow and blast light red
var _tint := Color(1.0, 0.55, 0.18)
var _resting := false
var _landed := false
var _body: Node3D
var _lamp: StandardMaterial3D
var _halo: MeshInstance3D
var _light: OmniLight3D
var _sparks: CPUParticles3D
var _blink := 0.0
var _chirp := 0.0
var _done := false
var _spin := Vector3.ZERO
# dropped live by a warden knocked off his throw (or killed in it): then it
# tears into the garrison too, him first
var fumble := false

# The lob from `from` onto `target` with no more than `apex` metres of rise
# (ZERO when there is no sane throw), and how long it is in the air.
static func solve(from: Vector3, target: Vector3, apex: float) -> Array:
	var d := target - from
	var flat := Vector3(d.x, 0.0, d.z)
	var dist := flat.length()
	if dist < 0.5:
		return [Vector3.ZERO, 0.0]
	var vy := sqrt(2.0 * GRAVITY * maxf(apex, 0.4))
	var disc := vy * vy - 2.0 * GRAVITY * d.y
	if disc < 0.0:
		return [Vector3.ZERO, 0.0]
	var t := (vy + sqrt(disc)) / GRAVITY
	var vh := dist / t
	if vh > MAX_SPEED:
		return [Vector3.ZERO, 0.0]
	return [(flat / dist) * vh + Vector3(0.0, vy, 0.0), t]

# The usable rise over the throw's path, under whatever roof is above it.
static func headroom(node: Node3D, from: Vector3, to: Vector3) -> float:
	var space := node.get_world_3d().direct_space_state
	var ceil_y := 1.0e9
	for i in 4:
		var p: Vector3 = from.lerp(to, float(i) / 3.0)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.3, 0.0), p + Vector3(0.0, 30.0, 0.0))
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		ceil_y = minf(ceil_y, (hit["position"] as Vector3).y if hit else p.y + 30.0)
	return maxf(ceil_y - from.y - 0.6, 0.4)

func setup(from: Vector3, vel: Vector3, shooter: Node, flight: float) -> void:
	global_position = from
	_vel = vel
	_shooter = shooter
	_fuse = flight + GROUND_FUSE
	if shooter != null and shooter.has_method("called_in") and shooter.called_in():
		_hurt = Projectile.CALLED_DMG
		_lamp_col = Projectile.CALLED_COL
		_tint = Projectile.CALLED_COL
		if _halo != null:
			_halo.material_override = Fx.round_mats(_lamp_col)["halo"]
			_light.light_color = _lamp_col
			_lamp.albedo_color = _lamp_col
	_life = _fuse
	_spin = Vector3(randf_range(-9.0, 9.0), randf_range(-6.0, 6.0), randf_range(-9.0, 9.0))

func _ready() -> void:
	# a fragmentation grenade, bigger than life so it reads at range: a
	# segmented olive egg, a steel fuze and spoon, the red lamp on its crown
	_body = Node3D.new()
	add_child(_body)
	var olive := Build.mat({albedo_color = Color(0.24, 0.27, 0.16), roughness = 0.55, metallic = 0.3})
	var steel := Build.mat({albedo_color = Color(0.55, 0.55, 0.57), roughness = 0.3, metallic = 0.9})
	_lamp = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = LAMP})
	var egg := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.095, height = 0.23, material = olive})
	egg.mesh = sm
	_body.add_child(egg)
	for y in [-0.04, 0.03]:                       # the segment grooves, in steel so they catch the light
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		Build.props(tm, {inner_radius = 0.088, outer_radius = 0.1, material = steel})
		band.mesh = tm
		band.position.y = y
		_body.add_child(band)
	var fuze := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {top_radius = 0.026, bottom_radius = 0.032, height = 0.06, material = steel})
	fuze.mesh = cm
	fuze.position = Vector3(0.0, 0.13, 0.0)
	_body.add_child(fuze)
	var lamp := MeshInstance3D.new()
	var lm := SphereMesh.new()
	Build.props(lm, {radius = 0.03, height = 0.06, material = _lamp})
	lamp.mesh = lm
	lamp.position = Vector3(0.0, 0.17, 0.0)
	_body.add_child(lamp)
	# the glow round it: a billboard halo, and real light on the floor under it
	_halo = MeshInstance3D.new()
	Build.props(_halo, {
		mesh = Fx.shared_mesh("halo"), material_override = Fx.round_mats(LAMP)["halo"],
		scale = Vector3.ONE * 0.55, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(_halo)
	_light = OmniLight3D.new()
	Build.props(_light, {
		light_color = LAMP, omni_range = 4.0, light_energy = 2.0, position = Vector3(0.0, 0.25, 0.0),
	})
	add_child(_light)
	# sparks off the burning fuze, streaming behind it in flight
	_sparks = CPUParticles3D.new()
	Build.props(_sparks, {
		mesh = Fx.shared_mesh("core"), material_override = Fx.round_mats(Color(1.0, 0.6, 0.2))["core"],
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 24, lifetime = 0.35,
		local_coords = false, gravity = Vector3(0.0, -6.0, 0.0), initial_velocity_min = 0.6,
		initial_velocity_max = 1.8, spread = 180.0, scale_amount_min = 0.012, scale_amount_max = 0.022,
		position = Vector3(0.0, 0.16, 0.0),
	})
	add_child(_sparks)
	_sparks.emitting = true

func _physics_process(delta: float) -> void:
	if _done:
		return
	_fuse -= delta
	if _fuse <= 0.0:
		_burst()
		return
	# the lamp blinks and the chirp quickens as the fuse burns down
	var urgency := clampf(1.0 - _fuse / _life, 0.0, 1.0)
	_blink += delta * lerpf(6.0, 26.0, urgency * urgency)
	var on := sin(_blink) > 0.0
	_lamp.albedo_color = _lamp_col if on else Color(0.3, 0.05, 0.03)
	_light.light_energy = 2.4 if on else 0.3
	_halo.scale = Vector3.ONE * (0.6 if on else 0.3)
	_chirp -= delta
	if _chirp <= 0.0:
		_chirp = lerpf(0.5, 0.11, urgency * urgency)
		Sfx.play_3d(self, global_position, "nade_tick", -2.0, lerpf(1.0, 1.25, urgency))
	if _resting:
		return
	_vel.y -= GRAVITY * delta
	var step := _vel * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * RADIUS)
	q.collision_mask = 0xFFFFFFFF & ~Shield.LAYER        # it sails over the garrison's own shields
	if _shooter != null and is_instance_valid(_shooter) and _shooter is CollisionObject3D:
		q.exclude = [(_shooter as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		var n: Vector3 = hit["normal"]
		global_position = (hit["position"] as Vector3) + n * RADIUS
		var into := _vel.dot(n)
		var hard := absf(into)
		_vel = (_vel - n * into * (1.0 + BOUNCE)) * 0.72   # bounce, and scrub off speed along the ground
		_spin *= 0.6
		if hard > 2.5:
			Sfx.play_3d(self, global_position, "nade_bounce", -4.0 + minf(hard, 8.0) * 0.6, randf_range(0.9, 1.15))
		if n.y > 0.5:
			_landed = true
		if n.y > 0.6 and _vel.length() < 1.1:
			_resting = true
			_vel = Vector3.ZERO
			_sparks.emitting = false
			_body.rotation = Vector3(PI * 0.5, randf() * TAU, 0.0)   # lying on its side
		return
	global_position += step
	_body.rotation += _spin * delta

func _burst() -> void:
	_done = true
	if fumble:
		var outer := Main._blast_depth
		var outer_at := Main._blast_at
		Main._blast_at = global_position  # (the dead are thrown away from it)
		Main._blast_depth = 0             # (what this kills, a blast killed: DEAD MAN'S FUSE III)
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and is_instance_valid(b) and b.has_method("take_damage"):
				var d := global_position.distance_to((b as Node3D).global_position)
				if d < REACH:
					b.take_damage(lerpf(170.0, 30.0, d / REACH), (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0))
		Main._blast_depth = outer
		Main._blast_at = outer_at
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("artillery_impact"):
		Main._hurt_by = Main.foe_name(_shooter)   # (RUN HISTORY: whose grenade)
		game.artillery_impact(global_position, POWER, REACH, _tint, _hurt)
		Main._hurt_by = ""
	else:
		Sfx.play_3d(self, global_position, "explosion", 0.0, 1.15)
	queue_free()
