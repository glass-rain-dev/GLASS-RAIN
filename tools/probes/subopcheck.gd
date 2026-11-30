extends SceneTree
# The SubOperatives, checked (headless): boots map LVL (default 0) at stage STG
# (default 18: wave 19, free play; its wave 18 is a boss's), SUBOPS=n of them
# (default the wave's own count), SUBOPS_DROWNED=n of those drowned; ALONE=1
# clears the rest of the garrison. You are kept alive (your health put back
# every frame, what was taken added up). CHASE=1 walks you (SPRINT=1 runs
# you) on your own legs at the nearest of them, so you can see whether they give
# ground; STAND=x,y,z puts you there first. For SECS (default 40) it prints,
# once a second, each one: drowned or not, health, how far from you, how high
# over you, whether he sees you, where his place is from you, his speed, in the
# air or in the thrust; and every jump, landing, burst, bayonet thrust, what you
# took from each kind, and any who stood still 8 s or fell under the map. At
# the end, a tally of each one's time in his band (SUBOP_RANGE), seeing you.
var _t0 := 0
var _m: Node
var _p: Node3D
var _ready := false
var _so: Array = []
var _st := {}          # id -> {air, rounds, cut, still_at, still_t, band, seen, n, jumps, hops, cuts, bursts}
var _took := 0.0
var _hp0 := 0.0
var _next := 1.0
var _start := -1.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", int(_env("STG", "18")))
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(delta: float) -> bool:
	var now := _s()
	if not _ready:
		_p = get_first_node_in_group("player") as Node3D
		if _p == null or now < 4.0:
			return false
		var map: RID = _p.get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		_ready = true
		_start = now
		var stand := _env("STAND", "")
		if stand != "":
			var v := stand.split(",")
			_p.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		for b in get_nodes_in_group("bots"):
			if b.get("is_subop") == true:
				_so.append(b)
			elif _env("ALONE", "0") == "1":
				b.queue_free()
		_hp0 = float(_p.get("_hp"))
		print("SUBOPS %d on L%s at stage %s (wave %d); you at %s" % [_so.size(), _env("LVL", "0"), _env("STG", "18"), int(_env("STG", "18")) + 1, _p.global_position])
		for b: Node3D in _so:
			print("  #%d %s hp %.0f at %s, %.1f m off" % [b.get_instance_id() % 1000, "drowned" if b.get("drowned") else "living", float(b.get("_hp")), b.global_position, b.global_position.distance_to(_p.global_position)])
			_st[b.get_instance_id()] = {"air": false, "rounds": int(b.get("_rounds")), "cut": false, "still_at": b.global_position,
				"still_t": 0.0, "band": 0.0, "seen": 0.0, "n": 0.0, "jumps": 0, "cuts": 0, "bursts": 0, "fell": false}
		return false
	var t := now - _start
	# you, kept alive; what was taken counted
	var hp := float(_p.get("_hp"))
	if hp < _hp0:
		_took += _hp0 - hp
		_p.set("_hp", _hp0)
	if _env("CHASE", "0") == "1":
		var near: Node3D = null
		for b in _so:
			if is_instance_valid(b) and not bool(b.get("_dead")) and (near == null or b.global_position.distance_to(_p.global_position) < near.global_position.distance_to(_p.global_position)):
				near = b
		if near != null:
			# turned onto him and walked (or with SPRINT=1 run) at him on your own legs
			var go := near.global_position - _p.global_position
			go.y = 0.0
			if go.length() > 0.5:
				_p.rotation.y = atan2(-go.x, -go.z)
			Input.action_press("move_fwd")
			if _env("SPRINT", "0") == "1":
				Input.action_press("sprint")
	for b in _so:
		if not is_instance_valid(b) or bool(b.get("_dead")):
			continue
		var s: Dictionary = _st[b.get_instance_id()]
		var id: int = b.get_instance_id() % 1000
		var air: bool = bool(b.get("_so_air"))
		if air and not s["air"]:
			s["jumps"] += 1
			print("%5.1f #%d jumps: %.1f m off you, %s up %.1f across %.1f" % [t, id, b.global_position.distance_to(_p.global_position),
				"second owed" if float(b.get("_so_second")) > 0.0 else "", (b.get("velocity") as Vector3).y, Vector2((b.get("velocity") as Vector3).x, (b.get("velocity") as Vector3).z).length()])
		if not air and s["air"]:
			print("%5.1f #%d lands %.1f m off you, %.1f over you" % [t, id, b.global_position.distance_to(_p.global_position), b.global_position.y - _p.global_position.y])
		s["air"] = air
		var cut := float(b.get("_so_cut_t")) > 0.0
		if cut and not s["cut"]:
			s["cuts"] += 1
			print("%5.1f #%d drives the bayonet in, %.1f m off" % [t, id, b.global_position.distance_to(_p.global_position)])
		s["cut"] = cut
		var r := int(b.get("_rounds"))
		if r < int(s["rounds"]) and int(s["rounds"]) - r >= 1 and int(b.get("_burst_left")) == 2:
			s["bursts"] += 1
		s["rounds"] = r
		if b.global_position.distance_to(s["still_at"]) > 1.0:
			s["still_at"] = b.global_position
			s["still_t"] = 0.0
		else:
			s["still_t"] += delta
			if float(s["still_t"]) > 8.0 and float(s["still_t"]) - delta <= 8.0:
				print("%5.1f #%d STILL 8 s at %s" % [t, id, b.global_position])
		# the last second of him, kept, and printed if he drops FALL (default 4) m
		# under the floor he last stood on outside a leap
		var trail: Array = s.get("trail", [])
		var ag: NavigationAgent3D = null
		for c in b.get_children():
			if c is NavigationAgent3D:
				ag = c
		trail.append("%5.2f at (%.1f,%.1f,%.1f) v(%.1f,%.1f,%.1f) %s%s goal %s next %s" % [t, b.global_position.x, b.global_position.y, b.global_position.z,
			b.velocity.x, b.velocity.y, b.velocity.z, "AIR " if air else "", "floor" if b.is_on_floor() else "", b.get("_so_goal"),
			ag.get_next_path_position() if ag != null else Vector3.ZERO])
		if trail.size() > 40:
			trail.pop_front()
		s["trail"] = trail
		if b.is_on_floor():
			s["floor_y"] = b.global_position.y
		if not s["fell"] and b.global_position.y < float(s.get("floor_y", b.global_position.y)) - float(_env("FALL", "4")):
			s["fell"] = true
			print("%5.1f #%d FELL from %.1f to %s; his last moments:" % [t, id, float(s.get("floor_y", 0.0)), b.global_position])
			for line in trail:
				print("      " + line)
		var d := Vector2(b.global_position.x - _p.global_position.x, b.global_position.z - _p.global_position.z).length()
		var band: Vector2 = b.get("SUBOP_RANGE")
		s["n"] += delta
		if d >= band.x and d <= band.y:
			s["band"] += delta
		if bool(b.get("_can_see")):
			s["seen"] += delta
	if t >= _next:
		_next += 1.0
		var line := "%5.1f took %.0f you (%.0f,%.0f,%.0f) |" % [t, _took, _p.global_position.x, _p.global_position.y, _p.global_position.z]
		for b in _so:
			if not is_instance_valid(b):
				continue
			if bool(b.get("_dead")):
				line += " #%d dead |" % [b.get_instance_id() % 1000]
				continue
			var g: Vector3 = b.get("_so_goal")
			var v: Vector3 = b.get("velocity")
			line += " #%d %s %3.0fhp %4.1fm %+4.1fup %s goal %s v%4.1f%s%s |" % [b.get_instance_id() % 1000, "D" if b.get("drowned") else "L",
				float(b.get("_hp")), b.global_position.distance_to(_p.global_position), b.global_position.y - _p.global_position.y,
				"sees" if b.get("_can_see") else "blind", ("%.0fm" % Vector2(g.x - _p.global_position.x, g.z - _p.global_position.z).length()) if g.is_finite() else "-",
				Vector2(v.x, v.z).length(), " AIR" if b.get("_so_air") else "", " CUT" if float(b.get("_so_cut_t")) > 0.0 else ""]
		print(line)
	if t >= float(_env("SECS", "40")):
		print("TALLY (took %.0f in %.0f s):" % [_took, t])
		for b in _so:
			if not is_instance_valid(b):
				continue
			var s: Dictionary = _st[b.get_instance_id()]
			print("  #%d %s: in his band %.0f%%, seeing you %.0f%%, jumps %d, bursts %d, thrusts %d%s" % [b.get_instance_id() % 1000,
				"drowned" if b.get("drowned") else "living", 100.0 * float(s["band"]) / maxf(float(s["n"]), 0.01), 100.0 * float(s["seen"]) / maxf(float(s["n"]), 0.01),
				s["jumps"], s["bursts"], s["cuts"], ", FELL" if s["fell"] else ""])
		quit()
	return false
