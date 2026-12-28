extends SceneTree
# The way runners come at you (bot.gd _runner_line), headless: N of them (6) set
# down AWAY (45) m off on LVL (default 8), everyone else cleared, you stood still
# and kept alive. AIM=1 keeps your sights on the nearest, AIM=0 looks well away.
# A line each: how readily he dodges (_nerve), how far he was off the straight line
# to you every quarter second (tenths of a metre, + his left), how many times he turned across it,
# and how long he took to come within 4 m. Then what the player's own body costs.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _men: Array = []
var _go := -1.0
var _next := 0.0
var _rows := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	Main._level = int(_env("LVL", "8"))
	Main._stage = 6
	Main._dbg_boss = "none"
	Main._debug_run = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _physics_process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as CharacterBody3D
	if p == null or bool(current_scene.get("_nav_baking")) or s < 10.0:
		return false
	p.set("_hp", 100000.0)
	var map := p.get_world_3d().navigation_map
	if _go < 0.0:
		# (the navmesh there to be asked)
		if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_closest_point(map, p.global_position).distance_to(p.global_position) > 4.0:
			return s > 45.0
		_go = s
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var n := int(_env("N", "6"))
		# the headings with ground that far off, and only those
		var good: Array = []
		for h in 48:
			var a := TAU * h / 48.0
			var want := p.global_position + Vector3(sin(a), 0.0, cos(a)) * float(_env("AWAY", "45"))
			var got := NavigationServer3D.map_get_closest_point(map, want)
			var road := NavigationServer3D.map_get_path(map, got, p.global_position, true)
			var long := 0.0
			for k in range(1, road.size()):
				long += road[k].distance_to(road[k - 1])
			if Vector2(got.x - want.x, got.z - want.z).length() < 3.0 and long > 20.0 and long < 1.25 * float(_env("AWAY", "45")):
				good.append(got)
		print("open headings ", good.size())
		for i in n:
			if not good.is_empty():
				current_scene.call("spawn_add", good[i * good.size() / n] + Vector3.UP * 0.2, "runner")
		return false
	if _men.is_empty():
		if s - _go < 0.3:
			return false
		for b in get_nodes_in_group("bots"):
			if b.get("is_runner") and not b.is_queued_for_deletion():
				b.set("_alerted", true)
				_men.append(b)
				_rows[b] = {"from": b.global_position, "off": [], "in": -1.0}
		_go = s
	var near: Node3D = null
	for b in _men:
		if is_instance_valid(b) and float(_rows[b]["in"]) < 0.0 and (near == null or p.global_position.distance_to(b.global_position) < p.global_position.distance_to(near.global_position)):
			near = b
	if near != null:
		if _env("AIM", "1") == "1":
			p.call("look_toward", near.global_position + Vector3.UP * 1.3, 200.0, 0.1)
		else:
			p.rotation.y = 0.0
	if s >= _next:
		_next = s + 0.25
		for b in _men:
			var r: Dictionary = _rows[b]
			if not is_instance_valid(b) or float(r["in"]) >= 0.0:
				continue
			var way: Vector3 = p.global_position - r["from"]
			way.y = 0.0
			var gone: Vector3 = b.global_position - r["from"]
			(r["off"] as Array).append(gone.dot(Vector3(way.z, 0.0, -way.x).normalized()))
			if p.global_position.distance_to(b.global_position) < 4.0:
				r["in"] = s - _go
	if s - _go < float(_env("SECS", "14")):
		return false
	for b in _men:
		var r: Dictionary = _rows[b]
		var off: Array = r["off"]
		var line := ""
		var turns := 0
		var was := 0.0
		for i in off.size():
			line += " %d" % int(round(float(off[i]) * 10.0))
			if i > 0:
				var v: float = float(off[i]) - float(off[i - 1])
				if absf(v) > 0.25:
					if was != 0.0 and signf(v) != signf(was):
						turns += 1
					was = v
		print("RUNNER nerve %.2f  in %.1f s  turns %d |%s" % [float(b.get("_nerve")) if is_instance_valid(b) and b.get("_nerve") != null else -1.0, r["in"], turns, line])
	var body = p.get("_body")
	if body != null and body.has_method("_cast"):
		var t := Time.get_ticks_usec()
		for i in 200:
			body.pose(0.016, p, true, 0.0, 0.0, 0.0, false, 0.0, false)
		print("BODY %.0f us a tick" % (float(Time.get_ticks_usec() - t) / 200.0))
	return true
