extends SceneTree
# The men who trickle into the Bad Man's fight (headless; LVL default 6, the
# Penthouse): how near you each is set down, and whether you could have seen it.
# You are carried to a new place on the map every MOVE s (default 2.5), looking a
# new way, unkillable; each man is taken off half a second after he comes.
# FAST=1 (the default) sends for them every 0.4 s, FAST=0 as the fight does; SECS
# (default 30) of it. Prints the nearest, how many came by how far, how many in
# sight and on your screen, and WRONG for one nearer than NEAR (18) or for any
# drop shell or anyone waiting for one: his fight is the one without them.
var _t0 := 0
var _m: Node
var _p: Node3D
var _b: Node
var _on := -1.0
var _move_t := 0.0
var _seen := {}
var _d: Array[float] = []
var _open := 0
var _screen := 0
var _shells := 0
var _hist := {}

func _env(k: String, v: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else v

func _init() -> void:
	seed(int(_env("SEED", 1.0)))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", 6.0))); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _physics_process(dt: float) -> bool:
	var t := (Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 9999.0)
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return t > 60.0
	if _on < 0.0:
		if str(_b.get("_state")) == "hiding":
			_on = t
			_p.set_physics_process(false)
			for n in get_nodes_in_group("bots"):
				_seen[n.get_instance_id()] = true
		return t > 60.0
	_b.set("_state", "hiding")
	_b.set("_calm_t", 0.0)
	for n in get_nodes_in_group("bots"):
		var id := (n as Node).get_instance_id()
		if _seen.has(id):
			continue
		_seen[id] = true
		var at := (n as Node3D).global_position
		var d := at.distance_to(_p.global_position)
		_d.append(d)
		_hist[int(d / 5.0) * 5] = int(_hist.get(int(d / 5.0) * 5, 0)) + 1
		if bool(_b.call("_in_sight", at)):
			_open += 1
			if get_root().get_camera_3d().is_position_in_frustum(at + Vector3.UP * 1.2):
				_screen += 1
		if d < _env("NEAR", 18.0):
			print("WRONG: set down %.1f m from you, at %s with you at %s" % [d, at, _p.global_position])
		create_timer(0.5).timeout.connect((n as Node).queue_free)
	_shells = maxi(_shells, get_nodes_in_group("drop_shell").size() + int(_m.call("coming")))
	if _env("FAST", 1.0) > 0.0:
		_b.set("_add_t", minf(float(_b.get("_add_t")), 0.4))
	_move_t -= dt
	if _move_t <= 0.0:
		_move_t = _env("MOVE", 2.5)
		var p := NavigationServer3D.map_get_random_point(_p.get_world_3d().navigation_map, 1, true)
		if p.length_squared() > 0.01:
			_p.global_position = p + Vector3(0.0, 0.1, 0.0)
			_p.rotation.y = randf() * TAU
	if t - _on < _env("SECS", 30.0):
		return false
	_d.sort()
	var ks := _hist.keys()
	ks.sort()
	print("BMADDS map %d: %d men in %.0f s, nearest %s m; by distance %s; in sight %d, of them on your screen %d%s" % [int(_env("LVL", 6.0)), _d.size(), t - _on,
		"%.1f" % _d[0] if not _d.is_empty() else "-", ", ".join(ks.map(func(k: int) -> String: return "%d m+: %d" % [k, _hist[k]])), _open, _screen,
		"; WRONG: %d shells or men waiting for one" % _shells if _shells > 0 else "; no shells"])
	return true
