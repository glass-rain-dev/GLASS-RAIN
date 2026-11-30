extends SceneTree
# Do drones find their way out of a room to you? (headless) Boots LVL (default
# 1, the Catacombs), sets drones down at DRONES (x,y,z;x,y,z;... default: about
# the Catacombs' sepulchre: over its canopied tomb, over two of its side tombs,
# high in the middle, in a corner, by the east door), clears the rest of the
# garrison and stands the unkillable you at AT (x,y,z, default the gravediggers'
# lodge north of it). Every second for SECS (default 30): each drone's place,
# how far it is from you, whether it sees you, and what its flight thought (the
# hop, the ceiling over it, the navmesh point its road starts from). At the end
# each drone's start, end and nearest to you; any that never came within NEAR
# (default 30) m of you is called STUCK.
var _t0 := 0
var _added := false
var _next := 1.0
var _drones: Array = []
var _start := {}
var _best := {}

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 1)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _physics_process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var at := _vec(OS.get_environment("AT")) if OS.get_environment("AT") != "" else Vector3(0.0, 1.0, -259.0)
	p.set("_hp", 99999.0)
	p.global_position = at
	(p as CharacterBody3D).velocity = Vector3.ZERO
	var map := p.get_world_3d().navigation_map
	if t < 3.0 or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	if not _added:
		_added = true
		var g := get_first_node_in_group("game")
		var spots := "0,6,-318;17.5,5,-307.5;-17.5,5,-291.5;0,9,-300;-22,6,-322;20,4,-296"
		if OS.get_environment("DRONES") != "":
			spots = OS.get_environment("DRONES")
		var before := get_nodes_in_group("bots")
		for s in spots.split(";"):
			g.call("spawn_add", _vec(s), "gargoyle")
		for b in get_nodes_in_group("bots"):
			if b in before:
				b.queue_free()
			else:
				_drones.append(b)
				_start[b.get_instance_id()] = (b as Node3D).global_position
				_best[b.get_instance_id()] = INF
		print("STUCK %d drones set down, you at %s" % [_drones.size(), at])
		_t0 = Time.get_ticks_msec()
		_next = 1.0
		return false
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 30.0
	for b in _drones:
		if is_instance_valid(b):
			var id: int = b.get_instance_id()
			_best[id] = minf(float(_best[id]), (b as Node3D).global_position.distance_to(at))
	if t >= _next:
		_next = t + 1.0
		var line := "STUCK t %4.1f |" % t
		for i in _drones.size():
			var b: Node = _drones[i]
			if not is_instance_valid(b):
				line += " %d gone |" % i
				continue
			var q := (b as Node3D).global_position
			var hop: Vector3 = b.get("_g_hop_at")
			var from := NavigationServer3D.map_get_closest_point(map, q + Vector3.DOWN * 2.0)
			line += " %d (%.1f, %.1f, %.1f) %.0fm %s hop %s ceil %.1f nav (%.1f, %.1f, %.1f) |" % [i, q.x, q.y, q.z, q.distance_to(at), "SEES" if b.get("_can_see") else "-", "none" if hop == Vector3.INF else "(%.1f, %.1f, %.1f)" % [hop.x, hop.y, hop.z], float(b.get("_g_ceil_here")), from.x, from.y, from.z]
		print(line)
	if t >= secs:
		var near := float(OS.get_environment("NEAR")) if OS.get_environment("NEAR") != "" else 30.0
		var stuck := 0
		for i in _drones.size():
			var b: Node = _drones[i]
			if not is_instance_valid(b):
				continue
			var id: int = b.get_instance_id()
			var s: Vector3 = _start[id]
			var e := (b as Node3D).global_position
			var bad := float(_best[id]) > near
			stuck += 1 if bad else 0
			print("STUCK drone %d: from (%.1f, %.1f, %.1f) to (%.1f, %.1f, %.1f), nearest you %.1f m%s" % [i, s.x, s.y, s.z, e.x, e.y, e.z, float(_best[id]), "  STUCK" if bad else ""])
		print("STUCK done: %d of %d never came within %.0f m" % [stuck, _drones.size(), near])
		quit()
	return false
