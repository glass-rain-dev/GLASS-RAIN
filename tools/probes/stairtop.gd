extends SceneTree
# Can you run onto every flight from its top, and up it from its foot?
# (headless) Boots LVL (default 4, the Homestead), clears the garrison, then for
# each flight the builders recorded (main.gd `flights`: `_stair`, `_est_ramp`,
# `_city_flight`, `_city_ramp`; a map's own stairs built otherwise are not in
# it) stands you on the landing AWAY (default 1.4) m past its top, facing down
# it, and holds forward and sprint for RUN (default 1.4) s; then the same from
# its foot, up. Prints each run: how far you got past the edge, where you
# stopped, and STUCK when you got under half a metre over it. ONLY=i,j runs
# just those flights; UP=0 skips the runs up.
var _ms: Script
var _t0 := 0
var _p: CharacterBody3D
var _cases: Array = []
var _c := -1
var _phase := 0
var _mark := 0.0
var _start := Vector3.ZERO
var _dir := Vector3.ZERO
var _best := -INF
var _stuck := 0

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	_ms.set("_stage", 0)
	_ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _floor_at(p: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 1.2, 1, [_p.get_rid()])
	var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return null if h.is_empty() else (h.position as Vector3)

func _keys(on: bool) -> void:
	for a in ["move_fwd", "sprint"]:
		if on:
			Input.action_press(a)
		else:
			Input.action_release(a)

func _physics_process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		if _p == null:
			return false
		_t0 = Time.get_ticks_msec()
	_p.set("_hp", 99999.0)
	if _c < 0:
		if _s() < 4.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var only: Array = []
		if OS.get_environment("ONLY") != "":
			for s in OS.get_environment("ONLY").split(","):
				only.append(int(s))
		var fl: Array = _ms.get("flights")
		for i in fl.size():
			if only.is_empty() or i in only:
				_cases.append([i, true])
				if OS.get_environment("UP") != "0":
					_cases.append([i, false])
		print("STAIR %d flights recorded, %d runs" % [fl.size(), _cases.size()])
		_c = 0
		_phase = 0
	if _c >= _cases.size():
		print("STAIR done: %d of %d runs stuck" % [_stuck, _cases.size()])
		quit()
		return true
	var fl: Array = _ms.get("flights")
	var i: int = _cases[_c][0]
	var down: bool = _cases[_c][1]
	var f: Array = fl[i]
	var foot: Vector3 = f[0]
	var top: Vector3 = f[1]
	var h := Vector3(top.x - foot.x, 0.0, top.z - foot.z).normalized()
	var away := float(OS.get_environment("AWAY")) if OS.get_environment("AWAY") != "" else 1.4
	var edge := top if down else foot
	match _phase:
		0:
			_dir = -h if down else h
			if OS.get_environment("PROFILE") == "1":
				# the surface along the flight's line, from 1 m on the flight to 2.5 m past its end
				var line := "STAIR %2d %s profile (m past the %s: height over it):" % [i, "top " if down else "foot", "top" if down else "foot"]
				for k in 15:
					var o := -1.0 + 0.25 * float(k)
					var fq := PhysicsRayQueryParameters3D.create(edge - _dir * o + Vector3.UP * 4.0, edge - _dir * o + Vector3.DOWN * 3.0, 1, [_p.get_rid()])
					var fh := _p.get_world_3d().direct_space_state.intersect_ray(fq)
					var fp = null if fh.is_empty() else fh.position
					line += " %.2f:%s" % [o, "-" if fp == null else "%.2f" % ((fp as Vector3).y - edge.y)]
				print(line)
			var at = _floor_at(edge - _dir * away)
			if at == null or absf((at as Vector3).y - edge.y) > 0.6:
				print("STAIR %2d %-11s %s from (%.1f, %.1f, %.1f) to (%.1f, %.1f, %.1f): no floor %.1f m past its %s" % [i, f[3], "down" if down else "up  ", foot.x, foot.y, foot.z, top.x, top.y, top.z, away, "top" if down else "foot"])
				_c += 1
				return false
			_start = (at as Vector3) + Vector3.UP * 0.05
			_p.global_position = _start
			_p.velocity = Vector3.ZERO
			_p.rotation.y = atan2(-_dir.x, -_dir.z)
			_mark = _s()
			_phase = 1
		1:
			_p.global_position = Vector3(_start.x, _p.global_position.y, _start.z)
			_p.velocity = Vector3(0.0, _p.velocity.y, 0.0)
			_p.rotation.y = atan2(-_dir.x, -_dir.z)
			if _s() - _mark >= 0.35:
				_keys(true)
				_best = -INF
				_mark = _s()
				_phase = 2
		2:
			_p.rotation.y = atan2(-_dir.x, -_dir.z)
			var past := (_p.global_position - edge).dot(_dir)
			_best = maxf(_best, past)
			var run := float(OS.get_environment("RUN")) if OS.get_environment("RUN") != "" else 1.4
			if _s() - _mark >= run:
				_keys(false)
				var q := _p.global_position
				var bad := _best < 0.5
				_stuck += 1 if bad else 0
				print("STAIR %2d %-11s %s from (%.1f, %.1f, %.1f) to (%.1f, %.1f, %.1f) w %.1f: %.2f m past the %s, stopped at (%.2f, %.2f, %.2f)%s" % [i, f[3], "down" if down else "up  ", foot.x, foot.y, foot.z, top.x, top.y, top.z, float(f[2]), _best, "top" if down else "foot", q.x, q.y, q.z, "  STUCK" if bad else ""])
				_mark = _s()
				_phase = 3
		3:
			if _s() - _mark >= 0.15:
				_c += 1
				_phase = 0
	return false
