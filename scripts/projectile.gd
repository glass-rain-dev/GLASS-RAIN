extends Node3D
# Straight-flying projectile (no homing) so it's Doom-style dodgeable. Sweeps a
# short raycast each step so it can't tunnel. Used for both enemy bolts (default:
# only damages the "player") and the player's shotgun pellets (damage "bots").
# Whatever isn't a valid target just stops the projectile.

const Sfx = preload("res://scripts/sfx.gd")
const Main = preload("res://scripts/main.gd")   # the storm's drift, and your rounds' ray (WALLHACKS)
const Fx = preload("res://scripts/fx.gd")       # shared meaty impact burst
const Shield = preload("res://scripts/shield.gd")
const Build = preload("res://scripts/build.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const Hitbox = preload("res://scripts/hitbox.gd")

const SPEED := 45.0
const LIFETIME := 4.0
const DAMAGE := 7.2
const CALLED_DMG := 1.3                       # a round fired under a signalman's call (2026-12-16)
const CALLED_COL := Color(1.0, 0.42, 0.44)    # ...and its light red
const DROWNED_COL := Color(0.45, 0.75, 1.0)   # ACT II's drowned: every round of theirs burns cold (bot.gd cold_rounds)

var _vel := Vector3.ZERO
var _shooter: Node
var _yours := false
var _life := LIFETIME
var _dmg := DAMAGE
var _speed := SPEED
var _targets := PackedStringArray(["player"])
var _burn := false     # DRAGON'S BREATH: ignites bots
var _col := Color(1.0, 0.6, 0.25)
var _core: MeshInstance3D      # the white-hot round, drawn long along its path
var _halo: MeshInstance3D      # the glow round it
var _tails: Array[MeshInstance3D] = []   # the streak behind it, a crossed pair of cards
var _glow: OmniLight3D
var _heavy_checked := false    # a scaled-up round (a brute's shell, a boss bolt) trails smoke too
# A shotgun pellet: set before it enters the tree. A thin hot streak with no
# light of its own (the muzzle flash lights the room), and a smaller, mostly
# silent strike, because a dozen of them land together.
var pellet := false
# Shared only by pellets from one shell. Each target can track that shell
# across physics ticks without keeping a list of past shots on the enemy.
class Shell:
	var damage_by_target := {}

var shell: Shell
var falloff := Vector3.ZERO    # (the shotgun's pellets) x: full damage out to here, y: down to z of it by here and beyond; none while y is 0
var _from := Vector3.ZERO      # where it was fired from

func setup(from: Vector3, dir: Vector3, shooter: Node, dmg := DAMAGE, spd := SPEED,
		targets := PackedStringArray(["player"]), color := Color(1.0, 0.6, 0.25),
		burn := false) -> void:
	global_position = from
	_from = from
	_dmg = dmg
	# A soldier under a signalman's call (bot.gd called_in, BUFF_*): his rounds
	# hit CALLED_DMG harder and burn light red, so you can see who has it.
	if shooter != null and shooter.has_method("called_in") and shooter.called_in():
		_dmg = dmg * CALLED_DMG
		color = CALLED_COL
	elif shooter != null and shooter.has_method("cold_rounds") and shooter.cold_rounds():
		color = DROWNED_COL
	_speed = spd
	_targets = targets
	_burn = burn
	_vel = dir.normalized() * _speed
	_shooter = shooter
	_yours = shooter != null and shooter.is_in_group("player")
	_paint(color)
	if _vel.length_squared() > 0.001:
		var up := Vector3.UP
		if absf(_vel.normalized().dot(up)) > 0.99:
			up = Vector3.FORWARD
		look_at(from + _vel, up)

func _ready() -> void:
	# a round: a white-hot slug drawn long down its path, a glow round it, and
	# a streak fading out behind it (a crossed pair of cards, so it reads from
	# any side). A pellet is a thin hot streak and nothing else; anything else
	# carries a little light of its own.
	var r := 0.013 if pellet else 0.042
	var length := 0.9 if pellet else 1.5
	var width := 0.035 if pellet else 0.12
	_core = MeshInstance3D.new()
	Build.props(_core, {
		mesh = Fx.shared_mesh("core"), scale = Vector3(r, r, r * 3.6),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
	})
	add_child(_core)
	for k in 2:
		var t := MeshInstance3D.new()
		Build.props(t, {
			mesh = Fx.shared_mesh("tail"), scale = Vector3(width, 1.0, length),
			position = Vector3(0.0, 0.0, length * 0.5 - r),
		})
		t.rotation.z = PI * 0.5 * float(k)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		_tails.append(t)
	if not pellet:
		_halo = MeshInstance3D.new()
		Build.props(_halo, {
			mesh = Fx.shared_mesh("halo"), scale = Vector3.ONE * 0.55,
			cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		})
		add_child(_halo)
		_glow = OmniLight3D.new()
		_glow.omni_range = 3.5
		_glow.light_energy = 1.6
		add_child(_glow)
	_paint(_col)

func _paint(col: Color) -> void:
	_col = col
	if _core == null:
		return                         # set up before it entered the tree: _ready paints it
	var m := Fx.round_mats(col)
	_core.material_override = m["core"]
	for t in _tails:
		t.material_override = m["tail"]
	if _halo != null:
		_halo.material_override = m["halo"]
	if _glow != null:
		_glow.light_color = col

# A heavy round (scaled up by whoever fired it) drags a smoke trail as well.
func _heavy_trail() -> void:
	var s := CPUParticles3D.new()
	Build.props(s, {
		mesh = Fx._sprite("trail_smoke", "smoke", false, true),
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, amount = 30, lifetime = 0.8,
		local_coords = false, gravity = Vector3(0.0, 0.6, 0.0), initial_velocity_max = 0.3, spread = 180.0,
		scale_amount_min = 0.08, scale_amount_max = 0.16,
		scale_amount_curve = Fx._curve([Vector2(0.0, 0.6), Vector2(1.0, 2.2)]), angle_max = 360.0,
		color_ramp = Fx._ramp([[0.0, Color(0.42, 0.38, 0.36, 0.55)], [1.0, Color(0.5, 0.5, 0.5, 0.0)]]),
	})
	add_child(s)

func _physics_process(delta: float) -> void:
	if not _heavy_checked:
		_heavy_checked = true
		if scale.x > 1.5:
			_heavy_trail()
	if _yours:
		delta *= Main.mine                 # (REMEMBRANCE: yours keep your speed)
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if Main._wind_drift != Vector3.ZERO:
		_vel += Main._wind_drift * delta     # THE STORM blows a slow round off its line
	var from := global_position
	var to := from + _vel * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	if _shooter != null and _shooter is CollisionObject3D:
		q.exclude = [(_shooter as CollisionObject3D).get_rid()]
	if not _targets.has("bots"):
		q.collision_mask = 0xFFFFFFFF & ~Shield.LAYER   # the garrison's fire passes its own shields
	var hit := Main.shot_ray(space, q) if _targets.has("bots") else Main.seen_ray(space, q)   # (yours: WALLHACKS)
	if _yours:
		Main.shoot_dead(space, from, to if hit.is_empty() else hit.position, _dmg)
	if not hit.is_empty():
		global_position = hit.position
		_impact(hit.collider, hit.position, hit.normal, hit.shape)
		return
	global_position = to

func _impact(col: Object, pos: Vector3, nrm := Vector3.ZERO, shape_index := -1) -> void:
	var dealt := false
	if falloff.y > 0.0:
		# spent with the distance it has come (asked for 2026-11-29: the shotgun's
		# pellets hit as hard at 30 m as at 3, and it out-fought every gun to 20)
		_dmg *= lerpf(1.0, falloff.z, clampf((pos.distance_to(_from) - falloff.x) / (falloff.y - falloff.x), 0.0, 1.0))
		falloff = Vector3.ZERO
	if col != null and col is Node and col.has_method("take_damage"):
		var node := col as Node
		if node.is_in_group("shield") and _targets.has("bots"):
			col.take_damage(_dmg, pos)          # a warden's plate soaks the player's pellets
			dealt = true
		elif _in_targets(node):
			if node.is_in_group("player"):
				# the attacker tag aims the damage indicator — unless the shooter died while this was in
				# the air: a freed object fails the typed parameter and the hit is lost
				col.take_damage(_dmg, pos, _shooter if is_instance_valid(_shooter) else null)
			else:
				# (your pellets: the shotgun struck him, Main._src)
				Main._src = "shotgun" if is_instance_valid(_shooter) and _shooter.is_in_group("player") else ("garrison" if _targets.has("host_foe") else "")   # (the garrison's at THE HOST: bot.gd _fight_host)
				var body: Node = node.body if node is Hitbox else node
				if shell != null and is_instance_valid(body) and body.has_method("take_pellet"):
					body.take_pellet(_dmg, pos, shell)
				else:
					col.take_damage(_dmg, pos)
				Main._src = ""
			dealt = true
			if _targets.has("bots") and (node.is_in_group("bots") or node.is_in_group("bot_part")):   # (yours only: the garrison's rounds into THE HOST or the infected are no hit of yours)
				if _burn and node.has_method("ignite"):
					node.ignite(4.5)                   # DRAGON'S BREATH: set them alight
				get_tree().call_group("game", "flash_hitmarker", false)
	var water := Main.water_height(pos) if not dealt and nrm.y > 0.48 else -INF
	var finish := Surfaces.contact(col, shape_index, nrm, pos, water)
	if not dealt and (not pellet or randf() < 0.3):
		Sfx.play_3d(self, finish.point, Surfaces.impact_sound(finish.kind), -11.0 if pellet else -6.0, randf_range(0.92, 1.08))
	# a hard surface: the player's rounds get the full burst; the enemy's, which
	# come in numbers, sparks and a hole without the light. A heavy round leaves
	# a scorch and a small blast of grit.
	var soft := col is Node and ((col as Node).is_in_group("bots") or (col as Node).is_in_group("bot_part") or (col as Node).is_in_group("player"))
	if not soft:
		var face := nrm if nrm.length() > 0.5 else (-_vel.normalized() if _vel.length_squared() > 0.01 else Vector3.UP)
		var scene := get_tree().current_scene
		if scale.x > 1.5:
			Fx.impact(scene, pos, face, _col, 1.8, false, true)
			Fx.decal(scene, "scorch", pos, face, 0.9 * scale.x, 0.4, 30.0)
		else:
			var lit := _targets.has("bots")
			var power := (0.6 if pellet else 1.25) if lit else 0.55
			Fx.impact(scene, finish.point, face, _col, power, finish.mark, lit, finish.kind)
	queue_free()

func _in_targets(col: Node) -> bool:
	for g in _targets:
		if col.is_in_group(g):
			return true
		# a body's hitbox (THE RAIN, the Mangler's torso and head) is part of
		# that body: what can hit the garrison can hit it
		if g == "bots" and (col.is_in_group("bot_part") or col.is_in_group("c4hit")):   # (and your own C4: c4.gd)
			return true
	return false
