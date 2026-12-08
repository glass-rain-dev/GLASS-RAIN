extends SceneTree
# The reserve by drop shell (headless): boots map LVL (default 0), clears the
# garrison, then hands main a reserve of RIFLES (default 12) riflemen and DRONES
# (default 2) drones and sets it off at once. Every quarter second: each shell
# (where, its state, how far up its line it is, the men still aboard), the men
# out of them, the hostile count, and the longest frame since the last line (a
# shell being built mid-fight must not hitch). At the end, each shell's line in
# and how far each petal swung, and every man's distance from the nearest shell
# (none should stand inside one). It ends 6 s after every shell is empty, or
# after SECS (default 25). POD=1 then calls your pod down (main _drop_pod) and
# prints where it comes down against each shell (it keeps off them, or clears
# one off the only site it has).
const DropShell = preload("res://scripts/dropshell.gd")
var _t0 := 0
var _m: Node
var _go := -1.0
var _next := 0.0
var _worst := 0.0
var _last := 0
var _seen := {}
var _empty_at := -1.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_last = _t0

func _process(_d: float) -> bool:
	var tick := Time.get_ticks_msec()
	_worst = maxf(_worst, float(tick - _last))
	_last = tick
	var now := float(tick - _t0) / 1000.0
	var map := get_root().get_world_3d().navigation_map
	if _go < 0.0:
		if now < 5.0 or get_first_node_in_group("player") == null or NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		var n := 0
		for b in get_nodes_in_group("bots"):
			b.queue_free()
			n += 1
		var res: Array = []
		for i in int(OS.get_environment("RIFLES")) if OS.get_environment("RIFLES") != "" else 12:
			res.append("rifle")
		for i in int(OS.get_environment("DRONES")) if OS.get_environment("DRONES") != "" else 2:
			res.append("gargoyle")
		_m.set("_reserve", res)
		_m.set("_reserve_at", [])
		_m.set("_reserve_t", 0.0)
		_m.set("_bots_alive", res.size())
		_go = now
		_next = now
		print("RES reserve of %d set off at %.1f s (cleared %d)" % [res.size(), now, n])
		return false
	var t := now - _go
	if not is_instance_valid(_m):
		print("RES the map went (t %.1f s)" % t)
		quit()
		return true
	var you := get_first_node_in_group("player")
	if you != null:
		you.set("_hp", 99999.0)        # (on foot they reach you: dead, the map is left)
	if now >= _next:
		_next = now + 0.25
		var line := "RES %5.2f s  worst frame %4.0f ms  hostiles %d  bots %d |" % [t, _worst, int(_m.get("_bots_alive")), get_nodes_in_group("bots").size()]
		_worst = 0.0
		var aboard := 0
		var shells: Array = []
		for c in _m.get_children():
			if c is DropShell:
				shells.append(c)
				var st: String = ["IDLE", "FLYING", "DOWN"][int(c.get("state"))]
				var n := (c.get("cargo") as Array).size()
				aboard += n
				var body := c.get("_body") as Node3D
				line += " shell (%.0f, %.0f, %.0f) %s up %.0f aboard %d |" % [c.global_position.x, c.global_position.y, c.global_position.z, st, body.position.length() if body != null else -1.0, n]
				_seen[c.get_instance_id()] = true
		print(line)
		if aboard == 0 and _seen.size() > 0 and _empty_at < 0.0:
			_empty_at = t
		if (_empty_at > 0.0 and t > _empty_at + 6.0) or t > float(OS.get_environment("SECS") if OS.get_environment("SECS") != "" else "25"):
			for c in shells:
				var body := c.get("_body") as Node3D
				var tilt := rad_to_deg(body.global_basis.y.angle_to(Vector3.UP))
				var th := []
				for pd: Dictionary in c.get("_petals"):
					th.append("%.0f%s" % [rad_to_deg(float(pd["theta"])), "g" if bool(pd["grounded"]) else ""])
				print("RES shell at (%.1f, %.1f, %.1f): tilt %.0f deg, petals %s (g: on the ground), exit (%.1f, %.1f, %.1f)" % [c.global_position.x, c.global_position.y, c.global_position.z, tilt, str(th), c.get("_exit").x, c.get("_exit").y, c.get("_exit").z])
			for b in get_nodes_in_group("bots"):
				var p: Vector3 = (b as Node3D).global_position
				var best := 1e9
				for c in shells:
					best = minf(best, Vector2(p.x - c.global_position.x, p.z - c.global_position.z).length())
				print("RES man %s at (%.1f, %.1f, %.1f): %.1f m from the nearest shell" % [str(b.get("_kind")), p.x, p.y, p.z, best])
			print("RES done: %d shells seen, %d men on the field" % [_seen.size(), get_nodes_in_group("bots").size()])
			if OS.get_environment("POD") == "1":
				_m.call("_drop_pod")
				var pod := _m.get("_pod_node") as Node3D
				var at: Vector3 = (pod.get("site") as Transform3D).origin if pod != null else Vector3.INF
				for c in shells:
					print("RES your pod comes down at (%.1f, %.1f, %.1f): %.1f m from the shell at (%.1f, %.1f, %.1f)%s" % [at.x, at.y, at.z, at.distance_to(c.global_position), c.global_position.x, c.global_position.y, c.global_position.z, ", cleared off" if c.is_queued_for_deletion() else ""])
			quit()
	return false
