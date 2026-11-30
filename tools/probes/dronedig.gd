extends SceneTree
# Do drones end up inside Shoreline's hills? (env SECS, default 90; N drones
# added, default 12; HOP seconds between your spots, default 8; SPOTS=x,z;x,z;...
# to choose them.) Boots the
# Shoreline, adds N drones over the sea, then carries the unkillable you from
# one spot on the high ground to the next (the dune bench, the bluff, under
# the back cliff, the headland), so their orbit points keep landing in the
# slopes. Every tick each drone is checked against the ground under it
# (ShoreKit.h); the first time one is more than 0.4 m under it, prints where,
# how it was moving and what its flight thought (the ceilings over it and its
# goal, the hop), with its last few positions. At the end: how many are under.
const SPOTS := [Vector2(0, 40), Vector2(-40, 52), Vector2(40, 56), Vector2(0, 64), Vector2(-60, 22), Vector2(56, 12), Vector2(-20, 66), Vector2(24, 64)]
var _sk: Script
var _t0 := 0
var _added := false
var _spot := -1
var _next := 0.0
var _hist := {}
var _under := {}
var _out := {}
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 8)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_sk = load("res://scripts/shorekit.gd")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _ground(p: Vector3) -> float:
	if p.x < float(_sk.get("X0")) or p.x > float(_sk.get("X1")) or p.z < float(_sk.get("Z0")) or p.z > float(_sk.get("Z1")):
		return -INF
	return float(_sk.call("h", p.x, p.z))
func _drones() -> Array:
	return get_nodes_in_group("bots").filter(func(b: Node) -> bool: return b.get("is_gargoyle") and not b.get("_dead"))
func _physics_process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	p.set("_hp", 99999.0)
	if t < 3.0:
		return false
	if not _added:
		_added = true
		var g := get_first_node_in_group("game")
		var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 12
		for i in n:
			g.call("spawn_add", Vector3(-44.0 + 88.0 * float(i) / float(maxi(n - 1, 1)), 15.0, -16.0), "gargoyle")   # (over the sea, inside the headlands)
		print("DIG %d drones about" % _drones().size())
	var hop := float(OS.get_environment("HOP")) if OS.get_environment("HOP") != "" else 8.0
	if t >= _next:
		_next = t + hop
		_spot = (_spot + 1) % SPOTS.size()
	var spots: Array = SPOTS
	if OS.get_environment("SPOTS") != "":
		spots = []
		for e in OS.get_environment("SPOTS").split(";"):
			spots.append(Vector2(float(e.split(",")[0]), float(e.split(",")[1])))
	var s: Vector2 = spots[_spot % spots.size()]
	p.global_position = Vector3(s.x, float(_sk.call("h", s.x, s.y)) + 1.0, s.y)
	(p as CharacterBody3D).velocity = Vector3.ZERO
	for b in _drones():
		var nb := b as Node3D
		var id: int = b.get_instance_id()
		var h: Array = _hist.get(id, [])
		h.append(nb.global_position)
		if h.size() > 8:
			h.pop_front()
		_hist[id] = h
		var mid := nb.global_position + Vector3(0.0, 1.25 * 1.2, 0.0)    # its airframe (bot.gd DRONE_CENTRE x GARGOYLE_SCALE): the origin hangs under it
		var gy := _ground(mid)
		if gy == -INF and not _out.has(id):
			_out[id] = t
			print("DIG t %.1f: a drone is out past the ground's edge at (%.1f, %.1f, %.1f)" % [t, nb.global_position.x, nb.global_position.y, nb.global_position.z])
		if gy > -INF and mid.y < gy - 0.2 and not _under.has(id):
			_under[id] = t
			var v: Vector3 = b.get("velocity")
			var hop_at: Vector3 = b.get("_g_hop_at")
			var trail := PackedStringArray()
			for q: Vector3 in h:
				trail.append("(%.1f, %.1f, %.1f | g %.1f)" % [q.x, q.y, q.z, _ground(q)])
			print("DIG t %.1f: drone at (%.1f, %.1f, %.1f) airframe is %.1f m under the ground (%.1f); vel (%.1f, %.1f, %.1f); ceil here %.1f, ceil goal %.1f, hop %s; you at (%.0f, %.0f, %.0f)" % [
				t, nb.global_position.x, nb.global_position.y, nb.global_position.z, gy - mid.y, gy, v.x, v.y, v.z,
				float(b.get("_g_ceil_here")), float(b.get("_g_ceil_goal")), str(hop_at) if hop_at != Vector3.INF else "none", p.global_position.x, p.global_position.y, p.global_position.z])
			print("      last: %s" % " ".join(trail))
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 90.0
	if t > secs:
		var now := 0
		for b in _drones():
			var mid := (b as Node3D).global_position + Vector3(0.0, 1.5, 0.0)
			var gy := _ground(mid)
			if gy > -INF and mid.y < gy - 0.2:
				now += 1
		print("DIG done: %d of %d drones under the ground now, %d went under at some point" % [now, _drones().size(), _under.size()])
		quit()
		return true
	return false
