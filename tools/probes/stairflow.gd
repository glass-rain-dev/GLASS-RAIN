extends SceneTree
# Traffic on Breachsite's service stair (headless; env STG default 13, SECS
# default 70, AT=x,y,z where you stand, unkillable and still, default the
# shaft's floor; EVERY s between lines, default 3). Every EVERY s: how many men
# are in the stair tower (z under the tower's edge), how many of those are
# crawling blind (under 0.6 m/s over the last second, and not seeing you: a man who sees you stands and fights), the biggest clump (men within
# 1.6 m of each other, chained) and where. At the end, each man who spent time
# in the tower: how long, and how much of it crawling; and the men in the
# tower who never left it, and how many used the east stair.
var _t0 := 0
var _p: Node3D = null
var _last := {}           # man -> position a second ago
var _speed := {}          # man -> speed over the last second
var _in_t := {}           # man -> seconds in the tower
var _crawl_t := {}        # man -> seconds crawling in it
var _tick := 0.0
var _print := 0.0
var _at := Vector3(0.0, 1.0, 4.0)
var _done := false
var _worst := 0
var _east := {}           # man -> seconds in the east stair (2026-12-15)

func _initialize() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 12)
	ms.set("_stage", int(_env("STG", "13")))
	ms.set("_dbg_boss", "none")
	var a := _env("AT", "").split(",", false)
	if a.size() == 3:
		_at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _in_tower(p: Vector3) -> bool:
	return p.z < -6.9 and p.z > -12.0 and absf(p.x) < 12.0

func _process(delta: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	_p.global_position = _at
	(_p as CharacterBody3D).velocity = Vector3.ZERO
	if t < 8.0:
		return false
	var men: Array = []
	for b in get_nodes_in_group("bots"):
		if b.get("_dead") != true and b.get("is_gargoyle") != true and b.get("is_boss") != true:
			men.append(b)
	_tick += delta
	if _tick >= 1.0:
		for b in men:
			var pos := (b as Node3D).global_position
			if _last.has(b):
				_speed[b] = pos.distance_to(_last[b]) / _tick
			_last[b] = pos
			if pos.x > 12.0 and pos.x < 35.2 and pos.z > 9.8 and pos.z < 16.4 and pos.y < 60.5:
				_east[b] = float(_east.get(b, 0.0)) + _tick
			if _in_tower(pos):
				_in_t[b] = float(_in_t.get(b, 0.0)) + _tick
				if float(_speed.get(b, 9.0)) < 0.6 and b.get("_can_see") != true:
					_crawl_t[b] = float(_crawl_t.get(b, 0.0)) + _tick
		_tick = 0.0
	_print += delta
	if _print >= float(_env("EVERY", "3")):
		_print = 0.0
		var tower: Array = []
		var crawl := 0
		for b in men:
			if _in_tower((b as Node3D).global_position):
				tower.append(b)
				if float(_speed.get(b, 9.0)) < 0.6 and b.get("_can_see") != true:
					crawl += 1
		# the biggest clump: men within 1.6 m of each other, chained
		var best: Array = []
		var seen := {}
		for b in tower:
			if seen.has(b):
				continue
			var group: Array = [b]
			seen[b] = true
			var i := 0
			while i < group.size():
				for c in tower:
					if not seen.has(c) and (c as Node3D).global_position.distance_to((group[i] as Node3D).global_position) < 1.6:
						seen[c] = true
						group.append(c)
				i += 1
			if group.size() > best.size():
				best = group
		var where := Vector3.ZERO
		for b in best:
			where += (b as Node3D).global_position / float(best.size())
		_worst = maxi(_worst, best.size())
		print("FLOW t %.0f: %d alive, %d in the tower, %d crawling; biggest clump %d at (%.1f, %.1f, %.1f)" % [t, men.size(), tower.size(), crawl, best.size(), where.x, where.y, where.z])
	if t > float(_env("SECS", "70")):
		var tot := 0.0
		var crawl_tot := 0.0
		for b in _in_t:
			tot += float(_in_t[b])
			crawl_tot += float(_crawl_t.get(b, 0.0))
		print("FLOWEND %d men used the tower, %.0f man-seconds in it, %.0f of them crawling (%.0f%%); biggest clump %d" % [_in_t.size(), tot, crawl_tot, 100.0 * crawl_tot / maxf(tot, 1.0), _worst])
		var et := 0.0
		for b in _east:
			et += float(_east[b])
		print("FLOWEND %d men used the east stair, %.0f man-seconds in it" % [_east.size(), et])
		var stuck: Array = []
		for b in _in_t:
			if is_instance_valid(b) and b.get("_dead") != true and _in_tower((b as Node3D).global_position) and float(_crawl_t.get(b, 0.0)) > 20.0:
				var pos := (b as Node3D).global_position
				stuck.append("%s (%.1f, %.1f, %.1f) %.0f s crawling" % [str(b.get("_kind")), pos.x, pos.y, pos.z, float(_crawl_t[b])])
		_clump_detail()
		print("FLOWEND crawling 20 s or more and still there: %d%s" % [stuck.size(), (": " + "; ".join(stuck)) if not stuck.is_empty() else ""])
		return true
	return false

# The biggest clump in the tower now, man by man (called at the end).
func _clump_detail() -> void:
	var tower: Array = []
	for b in get_nodes_in_group("bots"):
		if b.get("_dead") != true and b.get("is_gargoyle") != true and _in_tower((b as Node3D).global_position):
			tower.append(b)
	var best: Array = []
	var seen := {}
	for b in tower:
		if seen.has(b):
			continue
		var group: Array = [b]
		seen[b] = true
		var i := 0
		while i < group.size():
			for c in tower:
				if not seen.has(c) and (c as Node3D).global_position.distance_to((group[i] as Node3D).global_position) < 1.6:
					seen[c] = true
					group.append(c)
			i += 1
		if group.size() > best.size():
			best = group
	for b in best:
		var pos := (b as Node3D).global_position
		var ag: NavigationAgent3D = b.get("_agent")
		var nx := ag.get_next_path_position() if ag != null else Vector3.ZERO
		print("CLUMP %s%s at (%.1f, %.1f, %.1f): sees %s, %.0f m from you, speed %.2f, nav finished %s, next %.1f m off (%.1f, %.1f, %.1f), side step %.2f; want %s safe %s (%d ticks ago) floor %s" % [
			str(b.get("_kind")), " elite" if b.get("is_elite") == true else "", pos.x, pos.y, pos.z, str(b.get("_can_see")), pos.distance_to(_p.global_position),
			float(_speed.get(b, -1.0)), str(ag.is_navigation_finished()) if ag != null else "-", nx.distance_to(pos), nx.x, nx.y, nx.z, float(b.get("_side_t")), str((b.get("_want_v") as Vector3).snapped(Vector3.ONE * 0.1)) if b.get("_want_v") != null else "-", str((b.get("_safe_v") as Vector3).snapped(Vector3.ONE * 0.1)) if b.get("_safe_v") != null else "-", Engine.get_physics_frames() - int(b.get("_safe_f")) if b.get("_safe_f") != null else -1, str((b as CharacterBody3D).is_on_floor()) if b is CharacterBody3D else "-"])
