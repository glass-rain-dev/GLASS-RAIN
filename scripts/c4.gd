extends Node3D
# C4 (2026-11-17, asked for: "a grenade-esque item"). A tap of G tosses a
# charge: it flies a short way, comes down and stands where it lands, a light on
# it blinking. It goes off when it is shot, when a blast reaches it (another
# charge's too: they chain), or every one of them at once when G is held
# (player.gd _c4_update). You carry at most MAX and have at most MAX down at
# once; a run starts with MAX, and one more comes for every PER_AMMO ammo cans
# picked up (player.gd ammo_found; until 2026-12-07 only from a rare brick a
# dead man dropped, cut, asked for: "completely remove the C4 drop"). It hurts the garrison, DMG at its
# heart down to DMG_EDGE at REACH, and never you (as your grenades never do);
# it throws you (LAUNCH_*): a rocket jump.
#
# Its two mods (2026-12-08, asked for), in the shop like a gun's: DEMOLITIONIST
# (wu_c4_demo) carries DEMO_EXTRA more and has as many more down at once (cap());
# SHELLSHOCK (wu_c4_shock) rocks whoever a blast leaves alive within SHOCK_REACH
# times REACH: slowed, no lock on you, and wild for SHOCK_TIME (bot.gd shellshock).

const Sfx = preload("res://scripts/sfx.gd")
const Fx = preload("res://scripts/fx.gd")
const Main = preload("res://scripts/main.gd")
const Creep = preload("res://scripts/creep.gd")
const Build = preload("res://scripts/build.gd")
const Loot = preload("res://scripts/loot.gd")

const MAX := 3
const DEMO_EXTRA := 2              # DEMOLITIONIST
const SHOCK_REACH := 2.0           # SHELLSHOCK: out to twice the blast's reach
const SHOCK_TIME := 10.0
const PER_AMMO := 6                # ammo cans picked up for a charge (asked for 2026-12-07)
const DMG := 420.0                 # (a launcher round: 176)
const DMG_EDGE := 80.0             # (33)
const REACH := 7.5                 # (6.5)
const GRAVITY := 24.0
const HIT_LAYER := 1 << 9          # a round finds it (the layer of the enemies' hitboxes), nothing walks into it
const CHAIN := 0.12                # a blast reaching it sets it off this long after
const BLINK := 0.9                 # its light's beat, once it is down
# It throws you (2026-11-17, asked for: "a bit of a skill movement tool"):
# within LAUNCH_REACH, away from it, LAUNCH_MOST up close down to LAUNCH_LEAST at
# the edge, always with some lift, unless a wall is between (player.gd blast_push).
const LAUNCH_REACH := 6.0
const LAUNCH_MOST := 24.0          # (straight up from your feet: about 11 m)
const LAUNCH_LEAST := 7.0
const LAUNCH_LIFT := 0.45          # the least of it that is up

var _vel := Vector3.ZERO
var _spin := Vector3.ZERO
var _life := 5.0                   # in the air: a throw that never lands is set down where it is
var _planted := false
var _done := false
var _t := 0.0
var _led: MeshInstance3D
var _glow: OmniLight3D
var _thrower: Node

# Thrown from `from` at `vel` by `who` (it never stops on its thrower).
func throw(from: Vector3, vel: Vector3, who: Node) -> void:
	global_position = from
	_vel = vel
	_thrower = who
	_spin = Vector3(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0), randf_range(-6.0, 6.0))

func _ready() -> void:
	add_to_group("c4")
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = Loot.c4(), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	add_child(mi)
	var sm := SphereMesh.new()
	Build.props(sm, {radius = 0.02, height = 0.04, radial_segments = 8, rings = 4})
	_led = MeshInstance3D.new()
	Build.props(_led, {mesh = sm, position = Loot.C4_LED, visible = false,
		material_override = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color(1.0, 0.16, 0.08)})})
	add_child(_led)
	_glow = OmniLight3D.new()
	Build.props(_glow, {light_color = Color(1.0, 0.2, 0.1), omni_range = 1.6, light_energy = 1.2, position = Loot.C4_LED, visible = false})
	add_child(_glow)

func _physics_process(delta: float) -> void:
	if _done:
		return
	delta *= Main.mine                   # (REMEMBRANCE: yours keep your speed)
	if _planted:
		_t += delta
		var on := fmod(_t, BLINK) < 0.14
		_led.visible = on
		_glow.visible = on
		return
	_life -= delta
	_vel.y -= GRAVITY * delta
	var step := _vel * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + step + step.normalized() * 0.12, 1)
	if _thrower is CollisionObject3D:
		q.exclude = [(_thrower as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var n: Vector3 = hit["normal"]
		if n.y > 0.6 and not (hit["collider"] is CharacterBody3D):
			_plant(hit["position"], n)
			return
		# off a wall, or a man: it drops
		global_position = (hit["position"] as Vector3) + n * 0.1
		_vel = _vel.bounce(n) * 0.3
		return
	global_position += step
	rotation += _spin * delta
	if _life <= 0.0:
		_plant(global_position, Vector3.UP)

# Down: stood on the ground the way it was going, armed, and something a round
# can find.
func _plant(at: Vector3, n: Vector3) -> void:
	_planted = true
	var fwd := Vector3(_vel.x, 0.0, _vel.z)
	if fwd.length() < 0.1:
		fwd = Vector3.FORWARD
	var x := n.cross(fwd.normalized()).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	global_transform = Transform3D(Basis(x, n, x.cross(n)), at)
	var body := Hit.new()
	body.c4 = self
	Build.props(body, {collision_layer = HIT_LAYER, collision_mask = 0})
	body.add_to_group("c4hit")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.46, 0.2, 0.34)
	cs.shape = box
	cs.position = Vector3(0.0, 0.1, 0.0)
	body.add_child(cs)
	add_child(body)
	Sfx.play_3d(self, at, "c4_plant", -2.0, randf_range(0.96, 1.04))

# A blast at `pos` throws you (player.gd blast_push): within `reach`, away from
# it, `most` up close down to `least` at the edge, never less than LAUNCH_LIFT
# of it up, unless a wall is between. C4 with its own numbers, the launcher's
# grenades danger close with much smaller ones (grenade.gd).
static func push_player(from: Node, pos: Vector3, reach: float, most: float, least: float) -> void:
	var pl := from.get_tree().get_first_node_in_group("player")
	if not (pl is CharacterBody3D) or not pl.has_method("blast_push"):
		return
	var mid := (pl as Node3D).global_position + Vector3(0.0, 0.9, 0.0)
	var to := mid - pos
	var d := to.length()
	if d >= reach:
		return
	var q := PhysicsRayQueryParameters3D.create(pos, mid, 1)
	q.exclude = [(pl as CollisionObject3D).get_rid()]
	if not (pl as Node3D).get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return                                 # (a wall between takes it)
	var dir := to / d if d > 0.05 else Vector3.UP
	dir.y = maxf(dir.y, LAUNCH_LIFT)
	pl.call("blast_push", dir.normalized() * lerpf(most, least, d / reach))

# How many you may carry, and have down at once.
static func cap() -> int:
	return MAX + (DEMO_EXTRA if Main._upgrades.get("wu_c4_demo", false) else 0)

func is_planted() -> bool:
	return _planted and not _done

# A blast went off at `at`, reaching `reach`: if that is here, it takes this
# with it (Fx.explosion asks every charge).
func blast_near(at: Vector3, reach: float) -> void:
	if not _done and global_position.distance_to(at) <= reach + 0.5:
		detonate(CHAIN)

func detonate(delay := 0.0) -> void:
	if _done:
		return
	_done = true
	if delay > 0.0:
		get_tree().create_timer(delay, false, false, true).timeout.connect(_explode)
	else:
		_explode()

func _explode() -> void:
	if not is_inside_tree():
		return
	var up := global_basis.y if _planted else Vector3.UP
	var pos := global_position + up * 0.12
	if Creep.live != null and is_instance_valid(Creep.live):
		Creep.live.scorch(pos, REACH * 0.8)    # it burns the Host's creep off
	var outer := Main._blast_depth
	var outer_at := Main._blast_at
	Main._blast_at = pos                     # (the dead are thrown away from it)
	Main._blast_depth = 0                    # DEAD MAN'S FUSE III: what this kills was killed by a blast
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and is_instance_valid(b) and b.has_method("take_damage"):
			var d := pos.distance_to((b as Node3D).global_position)
			if d < REACH:
				Main._src = "c4"
				b.take_damage(lerpf(DMG, DMG_EDGE, d / REACH), (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0))
				Main._src = ""
	Main._blast_depth = outer
	Main._blast_at = outer_at
	get_tree().call_group("mine", "blast_near", pos, REACH)   # (a minelayer's mines in its reach: mine.gd)
	# SHELLSHOCK: whoever it left alive, and anyone out to twice its reach
	if Main._upgrades.get("wu_c4_shock", false):
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and is_instance_valid(b) and b.has_method("shellshock") and pos.distance_to((b as Node3D).global_position) < REACH * SHOCK_REACH:
				b.shellshock(SHOCK_TIME)
	push_player(self, pos, LAUNCH_REACH, LAUNCH_MOST, LAUNCH_LEAST)
	var pl := get_tree().get_first_node_in_group("player")
	if pl != null and pl.has_method("add_shake"):
		pl.add_shake(clampf(1.0 - pos.distance_to((pl as Node3D).global_position) / 50.0, 0.0, 1.0) * 0.32)
	var scene := get_tree().current_scene
	Sfx.play_3d(scene, pos, "explosion", 5.0, randf_range(0.74, 0.82))
	Sfx.play_3d(scene, pos, "explosion", 0.0, randf_range(0.5, 0.56))   # (the deep half of it)
	Fx.decal(scene, "scorch", pos, up, 3.2, 0.45, 45.0)
	queue_free()
	Fx.explosion(scene, pos, 2.6, Color(1.0, 0.6, 0.22), up, REACH, DMG_EDGE / DMG)   # (last: it sets off the charges it reaches)

# What a round finds: the charge's own body, which hands the hit on as the
# order to go off.
class Hit extends StaticBody3D:
	var c4: Node

	func take_damage(_amount: float, _point: Vector3, _attacker: Node = null) -> void:
		if c4 != null and is_instance_valid(c4):
			c4.detonate()

	func is_head_point(_point: Vector3) -> bool:
		return false
