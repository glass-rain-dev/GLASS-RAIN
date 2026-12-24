extends Node3D
# Grenade-launcher round: arcs under gravity nose-first, trails smoke, and explodes
# on the first surface it hits (after a short arming delay) or when its fuse runs
# out. The blast damages bots (radial falloff).

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")   # run perks (HIGH EXPLOSIVE)
const Creep = preload("res://scripts/creep.gd")
const Fx = preload("res://scripts/fx.gd")
const C4 = preload("res://scripts/c4.gd")
# Danger close, your own round throws you, much less than C4 does (asked for
# 2026-11-17: "C4 is the real launcher"): within PUSH_REACH, PUSH_MOST up close
# down to PUSH_LEAST (c4.gd push_player; C4's is 6 m, 24 to 7 m/s).
const PUSH_REACH := 3.5
const PUSH_MOST := 11.0
const PUSH_LEAST := 4.0
const Build = preload("res://scripts/build.gd")

const SPEED := 36.0
const GRAVITY := 26.0
const FUSE := 4.0
const ARM_TIME := 0.04
const DMG_RADIUS := 6.5      # bot damage radius
const MAX_DMG := 176.0
const MIN_DMG := 33.0

var _vel := Vector3.ZERO
var _shooter: Node
var _life := FUSE
var _armed := 0.0
var _done := false
var _mult := 1.0   # outgoing damage scale from the player's perks
var _bomblet := false   # CLUSTER: one of the three a blast throws out (set before add_child)

# CLUSTER: what a bomblet's blast is, against the round's
const BOMBLET_DMG := 0.45
const BOMBLET_REACH := 0.6
const BOMBLETS := 3

func setup(from: Vector3, dir: Vector3, shooter: Node, dmg_mult := 1.0) -> void:
	global_position = from
	_vel = dir.normalized() * SPEED
	_shooter = shooter
	_mult = dmg_mult

var _shape: Node3D   # the round itself, spun about its own axis
var _trail: CPUParticles3D

func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := Build.mat({albedo_color = col, roughness = rough, metallic = metal})
	return m

func _part(mat: Material, r: float, h: float, z: float, r_top := -1.0) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	Build.props(cm, {
		bottom_radius = r, top_radius = r if r_top < 0.0 else r_top, height = h, radial_segments = 16,
		rings = 1, material = mat,
	})
	mi.mesh = cm
	mi.rotation.x = -PI * 0.5            # its top toward -z, the way it flies
	mi.position = Vector3(0.0, 0.0, z)
	_shape.add_child(mi)

func _ready() -> void:
	# a 40 mm round (drawn a touch large, so a lob can be followed), flying
	# nose-first and spinning off the rifling: an olive body with its yellow HE
	# band, a copper driving band, a grey fuze, and a tracer pellet burning in
	# its base
	_shape = Node3D.new()
	add_child(_shape)
	var body := _mat(Color(0.24, 0.27, 0.17), 0.5, 0.3)
	_part(body, 0.029, 0.05, 0.0)
	_part(_mat(Color(0.66, 0.36, 0.2), 0.35, 0.9), 0.0302, 0.009, 0.03)
	_part(_mat(Color(0.78, 0.66, 0.12), 0.5, 0.0), 0.0293, 0.009, -0.018)
	_part(body, 0.029, 0.03, -0.038, 0.012)
	_part(_mat(Color(0.3, 0.3, 0.32), 0.4, 0.7), 0.012, 0.012, -0.058, 0.006)
	var tipmat := Build.mat({
		shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, emission_enabled = true,
		emission = Color(1.0, 0.5, 0.15), emission_energy_multiplier = 5.0,
		albedo_color = Color(1.0, 0.55, 0.2),
	})
	var tip := MeshInstance3D.new()
	var tsm := SphereMesh.new()
	Build.props(tsm, {radius = 0.02, height = 0.04, material = tipmat})
	tip.mesh = tsm
	tip.position = Vector3(0.0, 0.0, 0.03)
	_shape.add_child(tip)
	# the smoke it trails: soft billows swelling and thinning behind it, left
	# hanging in the air along the arc when it goes off
	_trail = CPUParticles3D.new()
	Build.props(_trail, {
		mesh = Fx._sprite("trail_smoke", "smoke", false, true),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 40, lifetime = 1.1,
		local_coords = false, gravity = Vector3(0.0, 0.4, 0.0), initial_velocity_min = 0.0,
		initial_velocity_max = 0.25, spread = 180.0, scale_amount_min = 0.12, scale_amount_max = 0.24,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.6), Vector2(1.0, 2.4)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.75, 0.72, 0.68, 0.5)], [1.0, Color(0.6, 0.6, 0.6, 0.0)]]),
	})
	add_child(_trail)
	if _bomblet:
		_shape.scale = Vector3.ONE * 0.6
		_trail.amount = 16

func _physics_process(delta: float) -> void:
	if _done:
		return
	if _shooter != null and is_instance_valid(_shooter) and _shooter.is_in_group("player"):
		delta *= Main.mine                         # (REMEMBRANCE: yours keep your speed)
	_life -= delta
	_armed += delta
	_vel.y -= GRAVITY * delta
	_shape.rotation.z += 40.0 * delta              # spun by the rifling
	var from := global_position
	var to := from + _vel * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	if _shooter != null and _shooter is CollisionObject3D:
		q.exclude = [(_shooter as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and _armed > ARM_TIME:
		global_position = hit.position
		_explode(hit.normal)
		return
	global_position = to
	if _vel.length() > 0.1:
		var d := _vel.normalized()
		global_basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)   # nose down the arc
	if _life <= 0.0:
		_explode()

func _explode(nrm := Vector3.ZERO) -> void:
	if _done:
		return
	_done = true
	var pos := global_position
	var mine := _shooter != null and _shooter.is_in_group("player")
	# HIGH EXPLOSIVE (the launcher's upgrade): the whole blast 60% larger
	var big := 1.6 if mine and Main._upgrades.get("wu_launcher_blast", false) else 1.0
	var size := BOMBLET_REACH if _bomblet else 1.0
	var reach := DMG_RADIUS * big * size
	var hurt := _mult * (BOMBLET_DMG if _bomblet else 1.0)
	if mine and Creep.live != null and is_instance_valid(Creep.live):
		Creep.live.scorch(pos, reach * 0.8)   # it burns the Host's creep off
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	Main._blast_at = pos              # (the dead are thrown away from it)
	Main._blast_depth = 0                 # DEAD MAN'S FUSE III: what this kills was killed by a blast
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and is_instance_valid(b) and b.has_method("take_damage"):
			var d := pos.distance_to((b as Node3D).global_position)
			if d < reach:
				# a blast hurts the body, never "the head": report the chest, not the burst
				Main._src = "launcher" if mine else ""
				b.take_damage(lerpf(MAX_DMG, MIN_DMG, d / reach) * hurt, (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0))
				Main._src = ""
	Main._blast_depth = outer
	Main._blast_at = outer_at
	if mine:
		get_tree().call_group("mine", "blast_near", pos, reach)   # (a minelayer's mines in its reach: mine.gd)
	if mine and not _bomblet:
		C4.push_player(self, pos, PUSH_REACH, PUSH_MOST, PUSH_LEAST)
	var pl := get_tree().get_first_node_in_group("player")
	if pl != null and pl.has_method("add_shake"):
		pl.add_shake(clampf(1.0 - pos.distance_to((pl as Node3D).global_position) / 40.0, 0.0, 1.0) * 0.2 * big * size)
	var scene := get_tree().current_scene
	Fx.explosion(scene, pos + nrm * 0.2, big * size, Color(1.0, 0.55, 0.18), nrm, reach, MIN_DMG / MAX_DMG)
	Sfx.play_3d(self, pos, "explosion", -3.0 if _bomblet else 2.0, randf_range(1.25, 1.45) if _bomblet else randf_range(0.9, 1.05))
	# CLUSTER: the round throws three bomblets up and out of its blast, which
	# go off where they land (a bomblet's own blast throws nothing)
	if mine and not _bomblet and Main._upgrades.get("wu_launcher_cluster", false) and scene != null:
		var up := nrm if nrm.length() > 0.1 else Vector3.UP
		var a0 := randf() * TAU
		for k in BOMBLETS:
			var a := a0 + float(k) * TAU / float(BOMBLETS) + randf_range(-0.3, 0.3)
			var dir := (up * 0.8 + Vector3(cos(a), 0.0, sin(a)) * 0.9 + Vector3.UP * 0.7).normalized()
			var g: Node3D = (get_script() as Script).new()
			g.set("_bomblet", true)
			scene.add_child(g)
			g.call("setup", pos + up * 0.35, dir, _shooter, _mult)
			g.set("_vel", dir * randf_range(8.0, 11.0))
			g.set("_life", randf_range(0.9, 1.4))
	# the trail stays hanging where it was laid, and thins away
	if scene != null and _trail != null:
		_trail.emitting = false
		_trail.reparent(scene)
		get_tree().create_timer(_trail.lifetime + 0.2, false).timeout.connect(_trail.queue_free)
	queue_free()
