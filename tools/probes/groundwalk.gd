extends SceneTree
# Whether the ground itself can hold a man (headless: LVL default 0, STG 15,
# TYPHOON, PX, PY, PZ where you are held, unkillable). The map's own garrison is
# cleared and a man of KIND (brute, runner, rifle, signalman, warden, artillery,
# default brute) set down at each of AT=x,y,z;... or on every STEP (2) metres of
# GRID=x0,x1,z0,z1 (on the floor under TOP, default 9, wherever he fits), each
# passing through the rest, so that nothing but the ground can stop him. One who
# gets AWAY (12) metres from where he was put, or within 6 of you, is off it and
# taken away; one who stays inside a metre's circle for HOLD (5) s with no sight
# of you is STUCK, and one not away after SECS (45) is STILL THERE. LOG=1 where
# each went, TRACE=n where the first n of them are every half second. One who
# jams JAMS (5) times running on one spot is told too, with his last ten seconds.
# Set TOP under any ledge nobody gets up to, or men are put on it.
# Prints how many got off and how long they took, and each stuck one: where he
# was put, where he stands, his next point, what is in his way. And of the navmesh
# at every place of the GRID, how far it lies over the floor there: the most of
# it, and how many are over a metre (a point over a man's head, bot.gd _next_point).
var _m: Node
var _ms: Script
var _p: Node3D
var _t0 := 0
var _start := 0.0
var _next := 0.0
var _men := []              # [node, put at, still since, still at, off at, stuck?]
var _off := 0
var _took := []
var _put := 0
var _skipped := 0
var _lines: Array[String] = []
var _mesh := ""
var _tr := 0.0
var _hist := {}
var _told := {}

func _e(k: String, d: float) -> float:
	var s := OS.get_environment(k)
	return float(s) if s != "" else d

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(_e("LVL", 0)))
	_ms.set("_stage", int(_e("STG", 15)))
	_ms.set("_dbg_boss", "none")
	if OS.get_environment("TYPHOON") != "":
		_ms.set("_typhoon", OS.get_environment("TYPHOON") == "1")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _places() -> Array:
	var out := []
	var at := OS.get_environment("AT")
	if at != "":
		for s in at.split(";"):
			var f := s.split(",")
			out.append(Vector3(float(f[0]), float(f[1]), float(f[2])))
		return out
	var g := OS.get_environment("GRID").split(",")
	if g.size() < 4:
		return out
	var ss := _p.get_world_3d().direct_space_state
	var brute := OS.get_environment("KIND") in ["", "brute"]
	var cap := CapsuleShape3D.new()
	cap.radius = 0.77 if brute else 0.48
	cap.height = 3.7 if brute else 2.4
	var map := _p.get_world_3d().navigation_map
	var high := 0
	var most := 0.0
	var where := Vector3.ZERO
	var x := float(g[0])
	while x <= float(g[1]) + 0.01:
		var z := float(g[2])
		while z <= float(g[3]) + 0.01:
			var top := _e("TOP", 9.0)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 40.0, z), 1)
			var r := ss.intersect_ray(q)
			if not r.is_empty():
				var fl: Vector3 = r.position
				var on := NavigationServer3D.map_get_closest_point_to_segment(map, fl + Vector3.UP * 2.6, fl + Vector3.DOWN * 0.3, true)
				if Vector2(on.x - fl.x, on.z - fl.z).length() < 0.02:
					high += 1 if on.y - fl.y > 1.0 else 0
					if on.y - fl.y > most:
						most = on.y - fl.y
						where = fl
				var sq := PhysicsShapeQueryParameters3D.new()
				sq.shape = cap
				sq.collision_mask = 1
				sq.transform = Transform3D(Basis.IDENTITY, (r.position as Vector3) + Vector3.UP * (cap.height * 0.5 + 0.45))
				if ss.intersect_shape(sq, 1).is_empty():
					out.append(r.position)
				else:
					_skipped += 1
			z += _e("STEP", 2.0)
		x += _e("STEP", 2.0)
	_mesh = "; the navmesh over the floor: %.2f m at the most, at (%.1f, %.1f, %.1f), over a metre at %d places" % [most, where.x, where.y, where.z, high]
	return out

func _tell(b: CharacterBody3D, put: Vector3, held: float) -> String:
	var g := b.global_position
	var ag: NavigationAgent3D = b.get("_agent")
	var nx: Vector3 = b.call("_next_point") if b.has_method("_next_point") else ag.get_next_path_position()
	var raw := ag.get_next_path_position()
	var dir := raw - g
	dir.y = 0.0
	var hits := []
	if dir.length() > 0.02:
		var kc := KinematicCollision3D.new()
		if b.test_move(b.global_transform, dir.normalized() * 0.5, kc, 0.001, false, 4):
			for c in kc.get_collision_count():
				hits.append("%s n(%.2f, %.2f, %.2f) %.2f up" % [(kc.get_collider(c) as Node).name, kc.get_normal(c).x, kc.get_normal(c).y, kc.get_normal(c).z, kc.get_position(c).y - g.y])
	var on := NavigationServer3D.map_get_closest_point(b.get_world_3d().navigation_map, g)
	return "put (%.1f, %.1f, %.1f), stands (%.2f, %.2f, %.2f) %.0f s, floor %s, v %s | agent's next (%.2f, %.2f, %.2f) %.2f across %.2f up, taken (%.2f, %.2f, %.2f), finished %s, reachable %s, mesh %.2f across %.2f up | jam_n %s, goal %s, road %s | in his way %s" % [
		put.x, put.y, put.z, g.x, g.y, g.z, held, str(b.is_on_floor()), str((b.velocity as Vector3).snapped(Vector3.ONE * 0.01)),
		raw.x, raw.y, raw.z, dir.length(), raw.y - g.y, nx.x, nx.y, nx.z, str(ag.is_navigation_finished()), str(ag.is_target_reachable()),
		Vector2(on.x - g.x, on.z - g.z).length(), on.y - g.y, str(b.get("_jam_n")), str(ag.target_position.snapped(Vector3.ONE * 0.1)),
		str(Array(ag.get_current_navigation_path()).slice(maxi(0, ag.get_current_navigation_path_index() - 1), ag.get_current_navigation_path_index() + 4).map(func(v: Vector3) -> Vector3: return v.snapped(Vector3.ONE * 0.1))), str(hits)]

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	if OS.get_environment("PX") != "":
		_p.global_position = Vector3(_e("PX", 0), _e("PY", 1), _e("PZ", 0))
	if NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	if _start == 0.0:
		_start = t + 2.0
		return false
	if t < _start:
		return false
	var kind := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "brute"
	if _put == 0:
		for b in get_nodes_in_group("bots"):
			b.free()
		var at := _places()
		for p: Vector3 in at:
			_m.call("_spawn_kind", kind, p)
		var all := []
		for b in get_nodes_in_group("bots"):
			if b is CharacterBody3D and b.get("_agent") != null:
				all.append(b)
		for i in mini(all.size(), at.size()):
			var b: CharacterBody3D = all[i]
			b.global_position = (at[i] as Vector3) + Vector3.UP * 0.08
			for j in i:
				b.add_collision_exception_with(all[j])
				(all[j] as CharacterBody3D).add_collision_exception_with(b)
			_men.append([b, at[i], t, at[i], 0.0, false])
		_put = _men.size()
		_start = t
		if _put == 0:
			print("GROUNDWALK nowhere to put anyone (%d places he does not fit)" % _skipped)
			quit()
			return true
		return false
	if t < _next:
		return false
	_next = t + 0.2
	var s := t - _start
	var left := 0
	if s >= _tr:
		_tr += 0.5
		for i in mini(int(_e("TRACE", 0)), _men.size()):
			if float(_men[i][4]) == 0.0 and is_instance_valid(_men[i][0]):
				var c: CharacterBody3D = _men[i][0]
				var ca: NavigationAgent3D = c.get("_agent")
				print("  %5.1f #%d (%.2f, %.2f, %.2f) v %s want %s next %s goal %s side_t %.1f jam %s sees %s" % [s, i, c.global_position.x, c.global_position.y, c.global_position.z,
					str(c.velocity.snapped(Vector3.ONE * 0.1)), str((c.get("_want_v") as Vector3).snapped(Vector3.ONE * 0.1)) if c.get("_want_v") != null else "-", str(ca.get_next_path_position().snapped(Vector3.ONE * 0.1)),
					str(ca.target_position.snapped(Vector3.ONE * 0.1)), float(c.get("_side_t")), str(c.get("_jam_n")), str(c.get("_can_see"))])
	for w: Array in _men:
		if float(w[4]) > 0.0 or not is_instance_valid(w[0]):
			continue
		var b: CharacterBody3D = w[0]
		var g := b.global_position
		if b.get("_dead") == true or Vector2(g.x - w[1].x, g.z - w[1].z).length() > _e("AWAY", 12.0) or g.distance_to(_p.global_position) < 6.0:
			w[4] = s
			_off += 1
			_took.append(s)
			if OS.get_environment("LOG") != "":
				print("  off  %s in %.1f s, at %s" % [str((w[1] as Vector3).snapped(Vector3.ONE * 0.1)), s, str(g.snapped(Vector3.ONE * 0.1))])
			b.queue_free()
			continue
		left += 1
		var id := b.get_instance_id()
		var h: Array = _hist.get(id, [])
		h.append("%.1f (%.1f, %.1f, %.1f) to %s" % [s, g.x, g.y, g.z, str((b.get("_agent") as NavigationAgent3D).get_next_path_position().snapped(Vector3.ONE * 0.1))])
		if h.size() > 50:
			h.remove_at(0)
		_hist[id] = h
		if b.get("_jam_n") != null and int(b.get("_jam_n")) >= int(_e("JAMS", 5)) and not _told.has(id):
			_told[id] = true
			var few := []
			for i in range(0, h.size(), 4):
				few.append(h[i])
			_lines.append("  JAMMED %d times at %.0f s: %s\n      his road here: %s" % [int(b.get("_jam_n")), s, _tell(b, w[1], t - float(w[2])), " | ".join(PackedStringArray(few))])
		if g.distance_to(w[3]) > 1.0 or b.get("_can_see") == true:
			w[2] = t
			w[3] = g
		elif t - float(w[2]) > _e("HOLD", 5.0) and not w[5]:
			w[5] = true
			w.append(_tell(b, w[1], t - float(w[2])))
	if left > 0 and s < _e("SECS", 45.0):
		return false
	var stuck := 0
	var for_good := 0
	for w: Array in _men:
		if w[5]:
			stuck += 1
			if float(w[4]) == 0.0:
				for_good += 1
			_lines.append("  STUCK%s %s" % [" (got off at %.0f s)" % float(w[4]) if float(w[4]) > 0.0 else "", w[6]])
		elif float(w[4]) == 0.0 and is_instance_valid(w[0]):
			_lines.append("  STILL THERE, sees you %s: %s" % [str(w[0].get("_can_see")), _tell(w[0], w[1], t - float(w[2]))])
	_took.sort()
	print("GROUNDWALK L%d %s: %d put down (%d places he does not fit), %d off it (median %.1f s, slowest %.1f), %d stuck a while, %d of them for good, %.0f s%s" % [
		int(_e("LVL", 0)), kind, _put, _skipped, _off, _took[_took.size() / 2] if not _took.is_empty() else 0.0, _took[-1] if not _took.is_empty() else 0.0, stuck, for_good, s, _mesh])
	for l in _lines:
		print(l)
	quit()
	return true
