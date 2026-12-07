extends SceneTree
# Can the garrison use the Mire's flights of steps (headless)? Boots the Mire,
# clears it, and for the flight at FLIGHT (its [s, across, back] as main.gd's
# _mire_steps has them; default the first) stands you UP=1 on the deck past its
# head with N (default 4) runners down in the swamp a few metres before its
# foot, or UP=0 down in the swamp before its foot with them up on the deck
# behind its head. Runners close on you whatever (they fight hand to hand), so
# each must take the flight. Every second it prints how many are up on the
# deck, and at the end how long each took and where any still are. SECS
# (default 25).
# PLAT=s,across,edge,back: the flight _mire_steps_off lays off the platform at
# s, across instead (the second clearing's: 160,-13,5,1 and 160,13,5,0).
# ON: how far from the foot you (or they) stand up on the deck (default 12.5;
# 11.2 for the east one, whose shack stands 1.9 m in from its head).
# WALK=1: no runners; a soldier's bare capsule walked up and down it (_walk_test).
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _m: Node
var _p: Node3D
var _men: Array = []
var _start := -1.0
var _done := {}
var _gone := {}
var _next := 1.0
var _up := true
var _deck_y := 5.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 10)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_up = _env("UP", "1") != "0"

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p + Vector3(0, -12, 0))
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3) + Vector3(0, 1.0, 0) if not hit.is_empty() else p

func _process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	var map := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var now := _s()
	if _start < 0.0:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := _env("FLIGHT", "9,8,0").split(",")
		var s := float(f[0])
		var across := float(f[1])
		var yaw := Main.mire_yaw(s) + (PI if f[2] == "1" else 0.0)
		var basis := Basis(Vector3.UP, yaw)
		var fwd := basis * Vector3(0, 0, 1)
		var side := basis * Vector3(1, 0, 0)
		var foot := Main.mire_pt(s, across, 0.0)
		if _env("PLAT", "") != "":          # (PLAT=s,across,edge,back: a flight laid off its platform, as _mire_steps_off lays it)
			var q := _env("PLAT", "").split(",")
			var back := q[3] == "1"
			var pb := Basis(Vector3.UP, Main.mire_yaw(float(q[0])))
			f = PackedStringArray([q[0], q[1], q[3]])
			foot = Main.mire_pt(float(q[0]), float(q[1]), 0.0) + pb * Vector3(0, 0, (float(q[2]) + float(Main._mire_treads())) * (1.0 if back else -1.0))
			basis = Basis(Vector3.UP, Main.mire_yaw(float(q[0])) + (PI if back else 0.0))
			fwd = basis * Vector3(0, 0, 1)
			side = basis * Vector3(1, 0, 0)
		var below := _floor(foot - fwd * 5.0)
		var above := foot + fwd * float(_env("ON", "12.5")) + Vector3(0, _deck_y + 1.0, 0)
		_p.global_position = above if _up else below
		_p.set("_hp", 999999.0)
		_p.set_physics_process(false)
		for i in (0 if _env("WALK", "") != "" else int(_env("N", "4"))):
			var at := (_floor(foot - fwd * (5.0 + float(i % 2) * 2.5) + side * (float(i) - 1.5) * 1.4)) if _up \
				else (above + side * (float(i) - 1.5) * 0.9 + fwd * float(i % 2) * 1.2)
			_m.call("_spawn_bot", at, false, false, true)
		if _env("WALK", "") != "":
			_start = now
			_men = [null]                  # (nothing to watch: the walk quits when it is done)
			_walk_test(foot, fwd)
			return false
		_start = now
		print("STAIRS flight %s, you %s at %s" % [str(f), "on the deck" if _up else "in the swamp", str(_p.global_position.snapped(Vector3.ONE * 0.1))])
		return false
	if _env("WALK", "") != "" and _start >= 0.0:
		return false
	if _men.is_empty():
		for b in get_nodes_in_group("bots"):
			if not b.is_queued_for_deletion():
				_men.append(b)
				print("STAIRS a man starts at %s" % str((b as Node3D).global_position.snapped(Vector3.ONE * 0.1)))
		return false
	var t := now - _start
	var there := 0
	for b in _men:
		if not is_instance_valid(b):
			if not _done.has(b) and not _gone.has(b):
				_gone[b] = true
				print("STAIRS a man was freed at %.1f s" % (now - _start))
			continue
		var y := (b as Node3D).global_position.y
		var arrived := y > _deck_y - 0.5 if _up else y < 2.0
		if arrived:
			there += 1
			if not _done.has(b):
				_done[b] = t
	if t >= _next:
		_next += 1.0
		print("STAIRS %4.0f s  %d of %d %s" % [t, there, _men.size(), "up on the deck" if _up else "down in the swamp"])
	if t < float(_env("SECS", "25")):
		return false
	var times := []
	for b in _done:
		times.append("%.1f" % float(_done[b]))
	print("STAIRS done: %d of %d made it, at %s s" % [_done.size(), _men.size(), str(times)])
	for b in _men:
		if is_instance_valid(b) and not _done.has(b):
			print("STAIRS still at %s" % str((b as Node3D).global_position.snapped(Vector3.ONE * 0.1)))
	quit()
	return true

# WALK=1 instead: a soldier's capsule (a rifleman's 2.4 m, as bot.gd makes
# it, nothing to step it up a riser) walked straight at the flight from the
# swamp for 6 s, then straight down it from the deck: where it got to.
func _walk_test(foot: Vector3, fwd: Vector3) -> void:
	var prof := ""
	for h in range(-6, 26):
		var d := float(h) * 0.5
		prof += " %.1f:%.2f" % [d, _floor(foot + fwd * d + Vector3(0, 7.0, 0)).y - 1.0]
	print("STAIRS foot %s fwd %s, surface along it:%s" % [str(foot.snapped(Vector3.ONE * 0.1)), str(fwd.snapped(Vector3.ONE * 0.01)), prof])
	for dir: float in [1.0, -1.0]:
		var c := CharacterBody3D.new()
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.48
		cap.height = 2.4
		cs.shape = cap
		cs.position.y = 1.2
		c.add_child(cs)
		Build_props(c)
		_m.add_child(c)
		c.global_position = (_floor(foot - fwd * 3.0) - Vector3(0, 1.0, 0)) if dir > 0.0 else (foot + fwd * 12.0 + Vector3(0, _deck_y + 0.05, 0))
		var top := c.global_position.y
		var low := c.global_position.y
		for i in 360:
			c.velocity.x = fwd.x * 4.6 * dir
			c.velocity.z = fwd.z * 4.6 * dir
			c.velocity.y = 0.0 if c.is_on_floor() else c.velocity.y - 24.0 / 60.0
			c.move_and_slide()
			await physics_frame
			top = maxf(top, c.global_position.y)
			low = minf(low, c.global_position.y)
		print("STAIRS walk %s: from y %.1f, highest %.1f, lowest %.1f, ended %s" % ["up" if dir > 0.0 else "down", (_floor(foot - fwd * 3.0) - Vector3(0, 1.0, 0)).y if dir > 0.0 else _deck_y, top, low, str(c.global_position.snapped(Vector3.ONE * 0.1))])
		c.queue_free()
	quit()

func Build_props(c: CharacterBody3D) -> void:
	c.floor_snap_length = 0.6
	c.floor_max_angle = deg_to_rad(46.0)
	c.collision_mask = 1
