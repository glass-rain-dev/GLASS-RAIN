extends Node3D
# An artillery shell: a heavy, slow, high-arcing round that detonates on contact.
#
# The firing solution is solved against the ceiling ABOVE THE FLIGHT PATH rather
# than assuming open sky. On a tall map it lobs a proper mortar arc; under a low
# roof (the penthouse's 5 m plate, the catacomb tunnels, a rooftop overhang) the
# same weapon automatically flattens into a fast line-drive instead of burying
# the round in the ceiling two metres out of the tube.

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Build = preload("res://scripts/build.gd")
const Projectile = preload("res://scripts/projectile.gd")   # (CALLED_*: a signalman's call)
const Main = preload("res://scripts/main.gd")

const GRAVITY := 26.0
const MAX_SPEED := 64.0        # past this the shot is refused, not fired flat as a railgun
const LIFETIME := 9.0
const RADIUS := 0.42

var _vel := Vector3.ZERO
var _life := LIFETIME
var _shooter: Node
var _hurt := 1.0                  # fired under a signalman's call: Projectile.CALLED_DMG...
var _tint := Color(1.0, 0.55, 0.18) # ...and light red, its glow and its blast
var _glow: MeshInstance3D
var _glow_l: OmniLight3D
var _mark: MeshInstance3D
var _body: Node3D             # the bomb, turned nose-first along its flight
var _trail: CPUParticles3D
var _impact_at := Vector3.ZERO
var _mark_mat: StandardMaterial3D
var _fill: MeshInstance3D
var _fill_mat: StandardMaterial3D
var _pulse := 0.0
var _whistled := false
var _arm := 0.0                # a high round's climb out of the tube: it passes through anything this long (a deck over the gunner's shoulder, a branch)

# The lofted solution from `from` to `target` whose apex fits inside `apex` metres
# of headroom. Returns ZERO when there is no sane shot — too far for the roof
# available — and the gunner simply holds fire rather than firing something silly.
static func solve(from: Vector3, target: Vector3, apex: float) -> Vector3:
	var d := target - from
	var flat := Vector3(d.x, 0.0, d.z)
	var dist := flat.length()
	if dist < 0.5:
		return Vector3.ZERO
	var a: float = maxf(apex, 0.6)
	var vy: float = sqrt(2.0 * GRAVITY * a)
	var disc: float = vy * vy - 2.0 * GRAVITY * d.y
	if disc < 0.0:
		return Vector3.ZERO                       # target sits above the usable ceiling
	var t: float = (vy + sqrt(disc)) / GRAVITY    # descending branch: land on the way down
	if t < 0.08:
		return Vector3.ZERO
	var vh: float = dist / t
	if vh > MAX_SPEED:
		return Vector3.ZERO
	return (flat / dist) * vh + Vector3(0.0, vy, 0.0)

# Lowest ceiling over the flight path, expressed as usable apex above `from`:
# over the first `upto` of it (the gunner's end; 1.0, the whole way). A roof
# over the gunner flattens his shot into a line drive; a roof over his target
# only means the round comes down on the roof (2026-11-16: checked the whole way,
# a man in a cabin was shot at flat, too fast to be fired, and never shelled).
static func headroom(node: Node3D, from: Vector3, to: Vector3, upto := 1.0) -> float:
	var space := node.get_world_3d().direct_space_state
	var ceil_y := 1.0e9
	for i in 5:
		var p: Vector3 = from.lerp(to, float(i) / 4.0 * upto)
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 0.3, 0.0), p + Vector3(0.0, 70.0, 0.0))
		var hit := space.intersect_ray(q)
		var cy: float = (hit["position"] as Vector3).y if hit else p.y + 70.0
		ceil_y = minf(ceil_y, cy)
	return maxf(ceil_y - from.y - 1.3, 0.6)   # keep a margin so the shell clears the roof

func setup(from: Vector3, vel: Vector3, shooter: Node, impact: Vector3) -> void:
	global_position = from
	_vel = vel
	_arm = 0.3 if vel.y > 20.0 else 0.0     # (only a high arc: a low one, under a roof, collides from the tube)
	_shooter = shooter
	_impact_at = impact
	if shooter != null and shooter.has_method("called_in") and shooter.called_in():
		_hurt = Projectile.CALLED_DMG
		_tint = Projectile.CALLED_COL
		if _glow != null:
			_glow.material_override = Fx.round_mats(_tint)["halo"]
			_glow_l.light_color = _tint
	_ground_marker(impact)

func _ready() -> void:
	# a mortar bomb, flying nose-first: an olive teardrop on a tail boom with
	# four fins, a brass fuze, the propellant at its tail still burning
	_body = Node3D.new()
	add_child(_body)
	var olive := Build.mat({albedo_color = Color(0.22, 0.25, 0.16), roughness = 0.5, metallic = 0.4})
	var brass := Build.mat({albedo_color = Color(0.75, 0.58, 0.28), roughness = 0.35, metallic = 0.9})
	var band := Build.mat({albedo_color = Color(0.8, 0.68, 0.14), roughness = 0.5})
	var egg := MeshInstance3D.new()
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.12, height = 0.24, material = olive})
	egg.mesh = sm
	egg.scale = Vector3(1.0, 1.0, 1.7)
	_body.add_child(egg)
	_part(band, 0.122, 0.12, 0.025, -0.04)
	_part(olive, 0.04, 0.03, 0.24, 0.27)
	_part(brass, 0.045, 0.02, 0.05, -0.215)
	for k in 4:
		var f := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.006, 0.13, 0.11)
		bm.material = olive
		f.mesh = bm
		f.rotation.z = PI * 0.5 * float(k)
		f.position = Vector3(0.0, 0.0, 0.35) + Vector3(0.0, 0.065, 0.0).rotated(Vector3.BACK, PI * 0.5 * float(k))
		_body.add_child(f)
	var hm := Fx.round_mats(Color(1.0, 0.45, 0.15))
	var halo := MeshInstance3D.new()
	halo.mesh = Fx.shared_mesh("halo")
	halo.material_override = hm["halo"]
	Build.props(halo, {
		scale = Vector3.ONE * 0.6, position = Vector3(0.0, 0.0, 0.42),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	_body.add_child(halo)
	_glow = halo
	var l := OmniLight3D.new()
	Build.props(l, {
		light_color = Color(1.0, 0.5, 0.2), omni_range = 7.0, light_energy = 2.0,
		position = Vector3(0.0, 0.0, 0.42),
	})
	_body.add_child(l)
	_glow_l = l
	# a thick trail so the arc is readable and you can run from where it points
	_trail = CPUParticles3D.new()
	Build.props(_trail, {
		mesh = Fx._sprite("trail_smoke", "smoke", false, true),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 60, lifetime = 1.6,
		local_coords = false, gravity = Vector3(0.0, 0.6, 0.0), initial_velocity_max = 0.4, spread = 180.0,
		scale_amount_min = 0.42, scale_amount_max = 0.72,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.5), Vector2(1.0, 2.2)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.36, 0.32, 0.29, 0.85)], [0.5, Color(0.42, 0.4, 0.38, 0.5)], [1.0, Color(0.5, 0.5, 0.5, 0.0)]]),
	})
	add_child(_trail)

func _part(mat: Material, r0: float, r1: float, h: float, z: float) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {bottom_radius = r0, top_radius = r1, height = h, material = mat})
	m.mesh = cm
	m.rotation.x = -PI * 0.5
	m.position = Vector3(0.0, 0.0, z)
	_body.add_child(m)

# The impact ring: this is the whole contract with the player - the shell is
# slow and the ground is painted before it lands, so a hit is a positioning
# mistake. The ring pulses quicker as the shell comes down, and a disc inside
# it fills in to the rim at the moment it lands.
func _ground_marker(pos: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	_mark_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = Fx._tex("ring"), albedo_color = Color(1.0, 0.3, 0.12, 0.9),
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	_mark = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8.6, 8.6)
	pm.material = _mark_mat
	_mark.mesh = pm
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(_mark)
	_mark.global_position = pos + Vector3(0.0, 0.08, 0.0)
	_fill_mat = Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, transparency = BaseMaterial3D.TRANSPARENCY_ALPHA,
		albedo_texture = Fx._glow_tex(), albedo_color = Color(1.0, 0.25, 0.08, 0.35),
		cull_mode = BaseMaterial3D.CULL_DISABLED,
	})
	_fill = MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(9.0, 9.0)
	fm.material = _fill_mat
	_fill.mesh = fm
	_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.add_child(_fill)
	_fill.position = Vector3(0.0, 0.01, 0.0)
	_fill.scale = Vector3.ONE * 0.05

# Seconds until it comes down to the height of its impact point.
func _time_to_impact() -> float:
	var dy := global_position.y - _impact_at.y
	var disc := _vel.y * _vel.y + 2.0 * GRAVITY * dy
	if disc < 0.0:
		return 9.0
	return maxf((_vel.y + sqrt(disc)) / GRAVITY, 0.0)

func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		_burst(global_position)
		return
	_vel.y -= GRAVITY * delta
	var step := _vel * delta
	if _arm > 0.0:
		_arm -= delta
		global_position += step
		return
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * RADIUS)
	if _shooter != null and is_instance_valid(_shooter) and _shooter is CollisionObject3D:
		q.exclude = [(_shooter as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		_burst(hit["position"])
		return
	global_position += step
	if _vel.length() > 0.1:
		var d := _vel.normalized()
		_body.global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)
	var tti := _time_to_impact()
	# the whistle, timed to end as it lands
	if not _whistled and _vel.y < 0.0 and tti < 1.55:
		_whistled = true
		var w := AudioStreamPlayer3D.new()
		Build.props(w, {
			stream = Sfx._stream("whistle"), volume_db = -2.0, unit_size = 10.0, max_distance = 120.0,
			pitch_scale = clampf(1.6 / maxf(tti, 0.4), 1.0, 1.4),
		})
		add_child(w)
		w.play()
	if _mark != null and is_instance_valid(_mark):
		_pulse += delta * lerpf(3.0, 16.0, clampf(1.0 - tti / 3.0, 0.0, 1.0))
		_mark_mat.albedo_color.a = 0.55 + 0.4 * (0.5 + 0.5 * sin(_pulse))
		_fill.scale = Vector3.ONE * lerpf(0.05, 0.96, clampf(1.0 - tti / 2.5, 0.0, 1.0))

func _burst(pos: Vector3) -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("artillery_impact"):
		Main._hurt_by = Main.foe_name(_shooter)   # (RUN HISTORY: whose shell)
		game.artillery_impact(pos, 0.78, 5.2, _tint, _hurt)   # a common gunner hits softer than the Behemoth
		Main._hurt_by = ""
	else:
		Sfx.play_3d(self, pos, "explosion", 2.0, 1.0)
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
	var scene := get_tree().current_scene
	if scene != null and _trail != null:
		_trail.emitting = false
		_trail.reparent(scene)
		get_tree().create_timer(_trail.lifetime + 0.2, false).timeout.connect(_trail.queue_free)
	queue_free()

func _exit_tree() -> void:
	if _mark != null and is_instance_valid(_mark):
		_mark.queue_free()
