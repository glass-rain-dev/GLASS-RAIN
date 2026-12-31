extends "res://scripts/giant.gd"
# What THE HOST's two forms share (host.gd, the first; hostqueen.gd, MISSION,
# the second): the spines they feed through (hostspine.gd) and the bodies they
# take with them, the garrison kept coming and fighting them, the blows they
# land on those men, and the INFESTED / GARRISON tally on the boss bar. (Pulled
# out of the two 2026-12-10: the second was written as a copy of the first.)
const Main = preload("res://scripts/main.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Build = preload("res://scripts/build.gd")
const HostSpine = preload("res://scripts/hostspine.gd")
const COL_GLOW := Color(0.72, 1.0, 0.3)   # her light
const CROWD := 20                  # the garrison keeps coming while fewer stand (its own count among them)
const ON_THE_WAY := 18             # ...and this many more in shells or waiting for one: they have the yard to cross, and set down out of sight they had not
const ADD_CD := 2.5

var raised := 0                    # bodies raised (probes count them; the second form carries the first's on)
var _home := Vector3.ZERO          # where it was set down: fallen out of the world with nowhere better, back here
var _mats := {}
var _feeds: Array = []             # its spines (hostspine.gd)
var _feed_cd := 0.0
var _add_t := 4.0
# Its own numbers, set in its _ready:
var _feeds_n := 3                  # spines at once
var _feed_every := 0.35            # between one spine setting out and the next
var _infested_max := 30            # its risen and the bodies on its spines, at most
var _retake := false               # its own fallen are bodies to it too (the second form's)
var _spine_snd := [2.5, 4.0, 0.92, 1.08]   # a spine setting out: how high off it, dB, pitch from and to

# ------------------------------------------------------------- what it is to us --

# Fallen out of the world: back onto ground that reaches you.
func _vanish() -> void:
	if not _relocate():
		global_position = _home
	velocity = Vector3.ZERO

func _facing() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))

func _face(dir: Vector3, rate: float, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.05:
		return
	var want := atan2(-dir.x, -dir.z)
	rotation.y += clampf(angle_difference(rotation.y, want), -rate * delta, rate * delta)

# The ground under a point (or the point itself if there is none).
func _floor_at(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 3.0, 0.0), at + Vector3(0.0, -8.0, 0.0), 1)
	var ex: Array[RID] = [get_rid()]
	if _player is CollisionObject3D:
		ex.append((_player as CollisionObject3D).get_rid())
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else at

# A line clear of the world. What walks (the garrison, its own risen, the
# dead) is looked past: a crowd of its risen round you hid you from it, and it
# stood idle beside you (2026-12-09, the Plant).
func _clear_line(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, ex: Array[RID]) -> bool:
	var skip: Array[RID] = ex.duplicate()
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	for i in 8:
		q.exclude = skip
		var h := space.intersect_ray(q)
		if h.is_empty():
			return true
		var c: Object = h["collider"]
		if not (c is CharacterBody3D or (c is Node and ((c as Node).is_in_group("bots") or (c as Node).is_in_group("bot_part")))):
			return false
		skip.append(h["rid"])
	return false

# A ring on the ground where something is coming, filling in over `t`.
const Strike = preload("res://scripts/boss_fx.gd")
const BILE := Color(.65,.79,.18,.91)
static var _sac: StandardMaterial3D

# Wet, translucent skin over the bright centre. The same look on both
# forms, from the knots on the crown down to the drops on the ground.
static func _membrane() -> StandardMaterial3D:
	if not _sac:
		var tex:=preload("res://scripts/tex.gd").skin(801)
		_sac=Build.mat({albedo_color=Color(.65,.79,.19),albedo_texture=tex["albedo"],
			roughness=.24,normal_enabled=true,normal_texture=tex["normal"],normal_scale=.6,
			emission_enabled=true,emission=COL_GLOW,emission_energy_multiplier=.58,
			rim_enabled=true,rim=.64,rim_tint=.44,clearcoat_enabled=true,clearcoat=.8})
	return _sac

# A heavy leading bulb stretches a string of smaller drops behind it.
# Both forms fire the same two sizes of projectile.
static var _drops := {}

static func _bile_mesh(radius: float) -> ArrayMesh:
	if _drops.has(radius):
		return _drops[radius]
	const Shape = preload("res://scripts/boss_art.gd")
	var st := Shape.surface()
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * radius), Vector3.ZERO)
	Shape.shell(st, [[-1.79,.03,.03,0,-.18], [-1.05,.23,.18,.05,-.13],
		[-.46,.7,.62,.02,-.09], [.16,.92,.87,0], [.55,.77,.79,.04],
		[.89,.42,.39,.04],[.97,.16,.16,.02]], 1.0, 14, xf)
	for d in [Vector3(.71,-1.12,.1), Vector3(-.26,-2.18,.17), Vector3(-.91,-.71,-.42)]:
		var drop := xf
		drop.origin = d * radius
		Shape.shell(st, [[-.34,.02,.02,0], [.01,.15,.15,0], [.17,.07,.07,0]], 1.0, 8, drop)
	st.index()
	var mesh := st.commit()
	var skin := _membrane().duplicate() as StandardMaterial3D
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3.ONE * 1.5
	skin.emission_energy_multiplier = .38
	mesh.surface_set_material(0, skin)
	_drops[radius] = mesh
	return mesh

func _glob(from: Vector3, radius: float) -> MeshInstance3D:
	var glob := MeshInstance3D.new()
	glob.mesh = _bile_mesh(radius)
	var lt:=OmniLight3D.new()
	Build.props(lt,{light_color=COL_GLOW,light_energy=1.4,omni_range=5.0})
	glob.add_child(lt)
	var scene:=get_tree().current_scene
	scene.add_child(glob)
	glob.global_position=from
	Strike.spray(scene,from,Vector3.UP,BILE,.128,3.4,9)
	return glob

static func _glob_pose(node: Node3D, tangent: Vector3, u: float) -> void:
	if tangent.length_squared()<.001:return
	var stretch:=1.0+.37*absf(1.0-2.0*u)
	var y:=tangent.normalized()
	var x:=y.cross(Vector3.UP if absf(y.y)<.96 else Vector3.RIGHT).normalized()
	var w:=1.0/sqrt(stretch)
	node.basis=Basis(x*w,y*stretch,x.cross(y)*w)

func _splat(at: Vector3) -> void:
	var scene:=get_tree().current_scene
	Strike.spray(scene, at + Vector3.UP * .1, Vector3.UP, BILE, .34, 6.1, 22)
	Strike.spray(scene, at + Vector3.UP * .12, Vector3.UP, Color(.79, .89, .32), .51, 4.6, 8)
	Strike.plume(scene, at, Vector3.UP, Color(.64, .73, .29, .4), .95, 3.7, .34, 6)
	Strike.ground(scene,at,Color(.43,.51,.18,.36),.68)

func _mark_ring(at: Vector3, radius: float, t: float) -> MeshInstance3D:
	var mk := Strike.zone(get_tree().current_scene, at, radius, COL_GLOW, Color(.91, 1.0, .64))
	var tw := mk.create_tween()
	tw.tween_property(mk.mesh.surface_get_material(0), "shader_parameter/left", 0.0, t)
	tw.tween_callback(mk.queue_free)
	return mk

# -------------------------------------------------------------- the garrison --

# What its blows do to the garrison round it (2026-12-09, QUEEN OF CORPSES: they
# fight it now, bot.gd _fight_host): every man of the living within `reach` of
# `at` (and within `arc` of `dir`, given one) takes `dmg`, in Main._src "host" so
# his death is nobody's kill of yours (bot.gd _die). What it kills, it raises.
func _hit_men(at: Vector3, reach: float, dir: Vector3, arc: float, dmg: float) -> void:
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") == true or b.is_in_group("infested"):
			continue
		var d := (b as Node3D).global_position - at
		var flat := Vector3(d.x, 0.0, d.z)
		if flat.length() > reach or absf(d.y) > 3.0:
			continue
		if dir != Vector3.ZERO and flat.length() > 1.0 and dir.angle_to(flat.normalized()) > arc:
			continue
		Main._src = "host"
		b.call("take_damage", dmg, (b as Node3D).global_position + Vector3(0.0, 1.2, 0.0))
		Main._src = ""

# The Redoubt keeps flooding in while it lives, down in drop shells (main
# reinforce): up to three more every ADD_CD while fewer than CROWD stand and
# ON_THE_WAY are coming. They are not its men: near it they turn on it (bot.gd
# _fight_host), and dead they are what it raises.
func _garrison(delta: float) -> void:
	_add_t -= delta
	if _add_t > 0.0:
		return
	_add_t = ADD_CD
	var alive := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b != self and b.get("_dead") != true:
			alive += 1
	var main := get_tree().get_first_node_in_group("game")
	if main == null:
		return
	for i in mini(3, mini(CROWD - alive, ON_THE_WAY - int(main.call("coming")))):
		var r := _rng.randf()
		main.call("reinforce", "brute" if r < 0.1 else ("runner" if r < 0.4 else "rifle"))

# The boss bar's INFESTED / GARRISON line.
func _send_tally() -> void:
	var inf := 0
	var live := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if b == self or b.get("_dead") == true:
			continue
		if b.is_in_group("infested"):
			inf += 1
		else:
			live += 1
	get_tree().call_group("game", "boss_tally", inf, live)

func _infested() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("infested"):
		if b.get("_dead") != true:
			n += 1
	return n

# ---------------------------------------------------------------- its spines --

# A body it can use: one of the garrison's dead (not a drone), not taken or
# denied, and not already its own unless `_retake`. (Torn bodies and fallen
# sentries are its too: a ragdoll leaves the body lying there.)
func _usable(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") != true:
		return false
	if (b.is_in_group("infested") and not _retake) or b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return b.get("is_gargoyle") != true

# One of the living it can take when no dead are in reach: a man of the
# garrison on his feet (no drone, nothing of its own, no boss, none getting up).
func _usable_living(b: Node) -> bool:
	if b == self or not (b is Node3D) or not b.has_method("ally_down") or b.get("_dead") == true:
		return false
	if b.is_in_group("infested") or b.has_meta("host_taken") or b.has_meta("host_denied") or not (b as Node3D).visible:
		return false
	return not (b.get("is_gargoyle") == true or b.get("is_subop") == true or b.get("ambient") == true or float(b.get("rising")) > 0.0)

# Its spines' own numbers (hostspine.gd's out_time, spasm, hp_max and so on).
func _spine_props() -> Dictionary:
	return {}

# How far it reaches for the dead, and for the living when no dead are in that.
func _feed_reach() -> float:
	return 0.0

func _living_reach() -> float:
	return _feed_reach()

func _make_feeds() -> void:
	for i in _feeds_n:
		var f := Node3D.new()
		f.set_script(HostSpine)
		Build.props(f, _spine_props().merged({boss = self, mats = _mats, glow = COL_GLOW}))
		get_tree().current_scene.add_child(f)
		_feeds.append(f)

# How many are on its spines now.
func _feeding() -> int:
	var n := 0
	for f: Node in _feeds:
		if f.get("phase") == 1 or f.get("phase") == 2:
			n += 1
	return n

# The nearest body in reach: reach for it with spine `f` (true when it does).
func _try_feed(f: Node) -> bool:
	_feed_cd = _feed_every
	if _infested() + _feeding() >= _infested_max:
		return false
	var best := _nearest(_usable, _feed_reach())
	var alive := best == null
	if alive:
		best = _nearest(_usable_living, _living_reach())    # no dead in reach: the living
	if best == null:
		return false
	f.call("take", best, alive)
	Sfx.play_3d(self, global_position + Vector3(0.0, _spine_snd[0], 0.0), "host_spine", _spine_snd[1], _rng.randf_range(_spine_snd[2], _spine_snd[3]))
	return true

# The nearest of the garrison within `reach` that `ok` takes.
func _nearest(ok: Callable, reach: float) -> Node3D:
	var best: Node3D = null
	var bd := reach
	for b in get_tree().get_nodes_in_group("bots"):
		if not ok.call(b):
			continue
		var d := global_position.distance_to((b as Node3D).global_position)
		if d < bd:
			bd = d
			best = b
	return best

# (hostspine.gd) one of them got up
func feed_raised(_f: Node) -> void:
	raised += 1

# Every spine let go and drawn back in at once, and put away (it is dying).
func _drop_feeds() -> void:
	for f: Node in _feeds:
		if is_instance_valid(f):
			f.call("end")
			f.queue_free()
	_feeds.clear()
