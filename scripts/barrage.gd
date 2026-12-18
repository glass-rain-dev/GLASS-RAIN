extends Node
# Egret's guns (2026-11-27, asked for: "artillery shelling of gradually
# increasing pace as a level hazard anywhere that is outside or not roofed", in
# the waves "after wynard but before the behemoth": "the shelling that daybreak
# references later", in the Behemoth's scene: "I'm going to assume that you were
# bombarding Redoubt's forces on the way in, and I merely happened to be in the
# way?"; it "should generally track the player but with varying accuracy, and
# should be capable of doing damage to enemies as well"). Egret is shelling
# you, not the Redoubt: its men under the shells are only collateral (the user,
# 2026-11-27).
#
# Waves 11 to 14 (main.gd SHELL_STAGES), any fight map, added by main `_ready`.
# Shells come down out of the sky from one bearing a map (where Egret is), each
# run of them walked in on you as a gunner brackets a target: wide, closer, on
# you (BRACKET), then the next run starts wide again, and now and then one goes
# wild (WILD). Each lands on whatever is highest under its fall: open ground, a
# deck, a roof. A roof is shelter: one aimed at you under a roof goes into the
# open nearby if there is any (REDIRECT), or bursts on the roof over you. The
# pace quickens through the wave (a shell every GAP0 s at its start to GAP1 by
# RAMP s) and wave on wave (WAVE_PACE), and as it does they begin to come in
# pairs. Each one is seen the last FALL s (a streak down the sky) and bursts with DMG at
# its centre to you and DMG_MEN to the garrison, falling off to nothing at REACH;
# a wall (or a man) between it and someone shelters him. It sets off C4 (Fx) and
# throws the dead (Main._blast_at).

const Main = preload("res://scripts/main.gd")
const Fx = preload("res://scripts/fx.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")

const START := 7.0                    # seconds after the hatch opens before the first
const GAP0 := 9.0                     # a shell every GAP0 s as the wave starts...
const GAP1 := 2.6                     # ...quickening to GAP1
const RAMP := 150.0                   # ...over this long
const WAVE_PACE := [1.0, 0.88, 0.76, 0.66]   # the gaps, wave 11 to 14
const PAIR := 0.4                     # the chance at the full pace that a second follows close (less as it builds)
const BRACKET := [18.0, 9.0, 4.0, 1.5]   # a run's errors, metres off where it is aimed, shell by shell
const WILD := 0.12                    # the chance one goes 18 to 32 m off
const LEAD := 0.7                     # at most this many seconds of your movement led
const WARN := 1.55                    # how long before it lands a shell is on its way (its whistle went, 2026-11-29: asked for, it grated)
const FALL := 0.9                     # the streak's last seconds down
const DMG := 45.0                     # to you at its centre (to 6 at REACH)
const DMG_MEN := 100.0                # to the garrison at its centre (to 20 at REACH; at 220 one shell killed five to ten of the men closing on you)
const REACH := 7.0
const REDIRECT := 0.7                 # the chance one aimed at you under a roof goes into the open near you
const ELEVATION := 62.0               # degrees: how steep they come in

var _t := 0.0                         # the barrage's own clock (it stands still while paused)
var _next := START
var _run_k := 99                      # how far into its run the bracket is (99: start a new run)
var _run_at := Vector3.INF            # where the run was laid
var _in := []                         # shells on their way: [land, time left, streak, whistled]
var _bearing := 0.0
var _wave := 0
var _rng := RandomNumberGenerator.new()
var _streak_mesh: Mesh = null
var _log := OS.get_environment("SHELL_LOG") == "1"   # (the probes: every shell and burst printed)

func _ready() -> void:
	_rng.randomize()
	_wave = clampi(Main._stage - int(Main.SHELL_STAGES[0]), 0, WAVE_PACE.size() - 1)
	var b := RandomNumberGenerator.new()
	b.seed = 7700 + Main._level
	_bearing = b.randf() * TAU
	var m := BoxMesh.new()
	m.size = Vector3(0.14, 0.14, 4.0)
	m.material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.82, 0.55),
		emission_enabled = true, emission = Color(1.0, 0.6, 0.25), emission_energy_multiplier = 3.0})
	_streak_mesh = m

func _process(delta: float) -> void:
	var game := get_tree().get_first_node_in_group("game")
	if game == null or bool(game.get("_ending")) or bool(game.get("_cleared")):
		_clear_streaks()
		return
	if Main.enemies_held():
		return
	_t += delta
	_fly(delta)
	if _t < _next:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	var pace := smoothstep(0.0, RAMP, _t)
	_next = _t + lerpf(GAP0, GAP1, pace) * float(WAVE_PACE[_wave]) * _rng.randf_range(0.75, 1.25)
	_fire(pl)
	if _rng.randf() < PAIR * pace:
		_fire(pl)

# One shell: where it is aimed (the bracket, the lead, a wild one), where it
# will come down (the top of whatever is under it), on its way.
func _fire(pl: Node3D) -> void:
	var p := pl.global_position
	var vel: Vector3 = pl.get("velocity") if pl.get("velocity") is Vector3 else Vector3.ZERO
	var aim := p + Vector3(vel.x, 0.0, vel.z) * LEAD * _rng.randf()
	if _run_k >= BRACKET.size() or _run_at.distance_to(p) > 14.0:
		_run_k = 0
		_run_at = p
	var err: float = float(BRACKET[_run_k]) * _rng.randf_range(0.6, 1.4)
	_run_k += 1
	if _rng.randf() < WILD:
		err = _rng.randf_range(18.0, 32.0)
	var a := _rng.randf() * TAU
	aim += Vector3(cos(a), 0.0, sin(a)) * err
	var land := _top(aim, p.y)
	if land == Vector3.INF:
		return
	# under a roof, out of its reach: most of them look for the open near you
	if land.y > p.y + 2.5 and land.distance_to(p) < 20.0 and _rng.randf() < REDIRECT:
		for k in 8:
			var b := a + TAU * float(k) / 8.0
			var q := _top(p + Vector3(cos(b), 0.0, sin(b)) * _rng.randf_range(6.0, 16.0), p.y)
			if q != Vector3.INF and absf(q.y - p.y) < 2.5:
				land = q
				break
	if _log:
		print("SHELL %5.1f s: aimed %4.1f m off, lands %4.1f m from you, %4.1f m over your feet" % [_t, err, Vector2(land.x - p.x, land.z - p.z).length(), land.y - p.y])
	_in.append([land, WARN, null])

# The top of whatever stands at x, z (the first thing a fall from high over it
# meets), or INF where nothing does (off the map).
func _top(at: Vector3, near_y: float) -> Vector3:
	var space := get_viewport().get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, near_y + 90.0, at.z), Vector3(at.x, near_y - 40.0, at.z))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position if not hit.is_empty() else Vector3.INF

func _dir() -> Vector3:
	var e := deg_to_rad(ELEVATION)
	return Vector3(cos(_bearing) * cos(e), -sin(e), sin(_bearing) * cos(e)).normalized()

# The shells on their way: the streak down the sky for the last FALL s, then the burst.
func _fly(delta: float) -> void:
	var d := _dir()
	var keep := []
	for s: Array in _in:
		s[1] = float(s[1]) - delta
		var land: Vector3 = s[0]
		if float(s[1]) <= FALL and s[2] == null:
			var mi := MeshInstance3D.new()
			Build.props(mi, {mesh = _streak_mesh, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
			get_tree().current_scene.add_child(mi)
			s[2] = mi
		if s[2] != null and is_instance_valid(s[2]):
			var at := land - d * 210.0 * maxf(float(s[1]), 0.0)          # (about 210 m/s down its line)
			(s[2] as MeshInstance3D).global_transform = Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD), at)
		if float(s[1]) <= 0.0:
			if s[2] != null and is_instance_valid(s[2]):
				(s[2] as Node).queue_free()
			_burst(land)
		else:
			keep.append(s)
	_in = keep

func _clear_streaks() -> void:
	for s: Array in _in:
		if s[2] != null and is_instance_valid(s[2]):
			(s[2] as Node).queue_free()
	_in = []

# The burst: you and the garrison alike, each by how near and whether anything
# solid stands between; C4 in reach goes too (Fx.explosion), the dead are thrown.
func _burst(at: Vector3) -> void:
	var space := get_viewport().get_world_3d().direct_space_state
	var origin := at + Vector3(0.0, 0.4, 0.0)
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl != null:
		var dd := origin.distance_to(pl.global_position + Vector3(0.0, 0.9, 0.0))
		if dd < REACH and pl.has_method("take_damage") and _clear(space, origin, pl.global_position + Vector3(0.0, 0.9, 0.0), (pl as CollisionObject3D).get_rid()):
			Main._hurt_by = "SHELLING"   # (RUN HISTORY)
			pl.take_damage(lerpf(DMG, 6.0, dd / REACH), at)
			Main._hurt_by = ""
			if _log:
				print("SHELL burst %.1f m from you: %.0f to you" % [dd, lerpf(DMG, 6.0, dd / REACH)])
		if pl.has_method("add_shake"):
			pl.add_shake(clampf(1.0 - dd / 34.0, 0.0, 1.0) * 0.2)
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	Main._blast_at = at
	Main._blast_depth = 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and is_instance_valid(b) and b.has_method("take_damage") and not bool(b.get("_dead")):
			var chest := (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0)
			var dm := origin.distance_to(chest)
			if dm < REACH and _clear(space, origin, chest, (b as CollisionObject3D).get_rid()):
				b.take_damage(lerpf(DMG_MEN, 20.0, dm / REACH), chest)
				if _log:
					print("SHELL burst hit a man %.1f m off: %.0f, %s" % [dm, lerpf(DMG_MEN, 20.0, dm / REACH), "dead" if bool(b.get("_dead")) else "alive"])
	Main._blast_depth = outer
	Main._blast_at = outer_at
	Sfx.play_3d(self, at, "explosion", 4.0, _rng.randf_range(0.78, 0.9), 12.0)
	Fx.explosion(get_tree().current_scene, at + Vector3(0.0, 0.2, 0.0), 1.3, Color(1.0, 0.55, 0.18), Vector3.UP, REACH, 6.0 / DMG)

# Nothing between a and b but `who` himself (walls, and a man standing in the
# way, shelter whoever is behind them).
func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, who: RID) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collision_mask = 1
	var ex: Array[RID] = [who]
	q.exclude = ex
	return space.intersect_ray(q).is_empty()
