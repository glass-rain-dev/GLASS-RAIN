extends SceneTree
# WADING (player.gd) in the Slums' typhoon (headless, with --fixed-fps 60: a
# frame is then one physics tick). The garrison is cleared, and with the real
# keys, first on dry ground at the top and then up to your chest in the street
# (AT=x,y,z another place): walk, sprint, let go of a sprint, a jump, a double
# jump, a melee, a slide, a blast under you, a fall into it from 6 m: how fast,
# how soon, how far you slid on, how high your feet came and how long you were
# up. UPG=key,... perks held.
# SHOTS=sprint@70,jump@20,fall@40,... (windowed): the picture that many ticks into
# each in the water, out/wade_<what>_<n>.png; PITCH the look (default -0.35).
# OUT=n (default 24): then set down at n places under it and walked along the
# navmesh to the first dry floor, sprinting: how long each took, and any still
# in it after 40 s (STUCK).
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _t0 := 0
var _k := -1
var _tick := 0
var _did := []
var _dry := true
var _acts := ["walk", "sprint", "stop", "jump", "double", "melee", "slide", "blast", "fall"]
var _home := Vector3.ZERO
var _a := {}
var _rng := RandomNumberGenerator.new()
var _outs := -1
var _path := PackedVector3Array()
var _pi := 0
var _times: Array = []
var _stuck := 0
var _from := Vector3.ZERO
var _lost := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", 19)
	_ms.set("_typhoon", true)
	_ms.set("_stage", 1)
	_ms.set("_dbg_boss", "none")
	_ms.set("_debug_run", true)
	for k: String in _env("UPG", "").split(",", false):
		(_ms.get("_upgrades") as Dictionary)[k] = true
	_rng.seed = int(_env("SEED", "4"))
	_t0 = Time.get_ticks_msec()
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m

func _let_go() -> void:
	for k in ["move_fwd", "sprint", "jump", "crouch", "melee"]:
		Input.action_release(k)

func _physics_process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player")
		return false
	var map := get_root().get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or bool(_m.get("_nav_baking")) or Time.get_ticks_msec() - _t0 < 4000:
		return false
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	_p.set("_hp", 150.0)
	if _outs >= 0:
		return _walk_out(map)
	if _k < 0 or _done(_acts[_k]):
		_let_go()
		_k += 1
		_tick = 0
		if _k >= _acts.size():
			if not _dry:
				_outs = 0
				return _outs >= int(_env("OUT", "24"))
			_dry = false
			_k = 0
		_home = Vector3(-16.0, 8.1, -37.0) if _dry else Vector3(-20.0, 0.1, 32.0)
		if not _dry and _env("AT", "") != "":
			var s := _env("AT", "").split(",")
			_home = Vector3(float(s[0]), float(s[1]), float(s[2]))
		_p.global_position = _home + (Vector3.UP * 6.0 if _acts[_k] == "fall" else Vector3.ZERO)
		_p.velocity = Vector3.ZERO
		_p.rotation.y = -PI * 0.5
		_a = {"most": 0.0, "at90": -1, "high": 0.0, "up": 0, "left": -1, "stop": -1, "go": Vector3.ZERO, "slid": 0.0, "low": 0.0}
		return false
	_act(_acts[_k])
	_tick += 1
	if not _dry and "%s@%d" % [_acts[_k], _tick] in _env("SHOTS", "").split(","):
		_snap.call_deferred("wade_%s_%d" % [_acts[_k], _tick])
	if _env("SHOTS", "") != "":
		(_p.get("_cam") as Camera3D).rotation.x = float(_env("PITCH", "-0.35"))
	return false

func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("res://tools/probes/out/%s.png" % n)
	print("WADE shot ", n)

func _act(what: String) -> void:
	var v := Vector2(_p.velocity.x, _p.velocity.z).length()
	var at := _p.global_position
	if _tick < 30 and what != "fall":
		_a["floor"] = at.y
		_a["go"] = at
		return
	var t := _tick - 30
	match what:
		"walk", "sprint":
			Input.action_press("move_fwd")
			if what == "sprint":
				Input.action_press("sprint")
			if v > float(_a["most"]):
				_a["most"] = v
			(_a.get_or_add("v", []) as Array).append(v)
		"stop":
			if t < (45 if _dry else 90):
				Input.action_press("move_fwd")
				Input.action_press("sprint")
				_a["go"] = at
				_a["most"] = v
			else:
				_let_go()
				_a["slid"] = at.distance_to(_a["go"])
				if v < 0.4 and int(_a["stop"]) < 0:
					_a["stop"] = t - (45 if _dry else 90)
		"jump", "double":
			if t == 0:
				Input.action_press("jump")
			_a["high"] = maxf(_a["high"], at.y - float(_a["floor"]))
			if what == "double":
				if t == 12:
					Input.action_release("jump")
				if t > 12 and _p.velocity.y < 0.3 and not _a.has("again"):
					_a["again"] = true
					Input.action_press("jump")
			if t > 4 and _p.is_on_floor() and int(_a["left"]) < 0:
				_a["left"] = t
		"melee":
			if t == 0:
				Input.action_press("melee")
			_a["slid"] = maxf(_a["slid"], Vector2(at.x - _a["go"].x, at.z - _a["go"].z).length())
		"slide":
			Input.action_press("move_fwd")
			Input.action_press("sprint")
			if t == 60:
				Input.action_press("crouch")
				_a["go"] = at
			if t > 61:
				_a["did"] = bool(_a.get("did", false)) or bool(_p.get("_sliding"))
				_a["slid"] = at.distance_to(_a["go"])
		"blast":
			if t == 0:
				_p.call("blast_push", Vector3(8.0, 18.0, 0.0))
			_a["high"] = maxf(_a["high"], at.y - float(_a["floor"]))
			_a["slid"] = maxf(_a["slid"], Vector2(at.x - _a["go"].x, at.z - _a["go"].z).length())
			if t > 4 and _p.is_on_floor() and int(_a["left"]) < 0:
				_a["left"] = t
		"fall":
			_a["low"] = minf(_a["low"], _p.velocity.y)
			if at.y > 0.4:
				_a["last"] = _p.velocity.y
			if _p.is_on_floor() and int(_a["left"]) < 0 and _tick > 3:
				_a["left"] = _tick

func _done(what: String) -> bool:
	var n := {"walk": 150, "sprint": 150, "stop": 300, "jump": 220, "double": 300, "melee": 70, "slide": 160, "blast": 330, "fall": 200}
	if _tick < int(n[what]):
		return false
	var s := ""
	match what:
		"walk", "sprint":
			var at90 := 0
			for v: float in _a["v"]:
				if v >= float(_a["most"]) * 0.9:
					break
				at90 += 1
			s = "%.2f m/s, nine tenths of it in %.2f s" % [_a["most"], at90 / 60.0]
		"stop":
			s = "from %.2f m/s slid on %.2f m, still after %.2f s" % [_a["most"], _a["slid"], float(_a["stop"]) / 60.0]
		"jump", "double":
			s = "feet %.2f m up, down again after %.2f s" % [_a["high"], float(_a["left"]) / 60.0]
		"melee":
			s = "carried %.2f m" % _a["slid"]
		"slide":
			s = "slid: %s, %.2f m in the second after" % [_a.get("did", false), _a["slid"]]
		"blast":
			s = "feet %.2f m up, %.2f m along, down after %.2f s" % [_a["high"], _a["slid"], float(_a["left"]) / 60.0]
		"fall":
			s = "%.1f m/s at the most, %.1f near the bottom, down after %.2f s" % [_a["low"], _a.get("last", 0.0), float(_a["left"]) / 60.0]
	print("WADE %s %-7s %s" % ["dry" if _dry else "wet", what, s])
	return true

func _walk_out(map: RID) -> bool:
	if _path.is_empty():
		if _outs >= int(_env("OUT", "24")):
			_times.sort()
			if not _times.is_empty():
				print("WADE out: %d places, %d STUCK, quickest %.1f s, middle %.1f, slowest %.1f" % [_outs, _stuck, _times[0], _times[_times.size() / 2], _times[-1]])
			print("WADE done")
			return true
		for i in 60:
			var q := Vector3(_rng.randf_range(-40.0, 40.0), 0.2, _rng.randf_range(-20.0, 38.0))
			var n := NavigationServer3D.map_get_closest_point(map, q)
			if n.distance_to(q) < 1.0 and n.y < 0.9:
				_path = NavigationServer3D.map_get_path(map, n, Vector3(-2.5, 8.5, -37.0), true)
				_from = n
				_lost = _path.is_empty() or _path[-1].distance_to(Vector3(-2.5, 8.0, -37.0)) > 2.5
				if _lost:          # (a scrap of floor with no road off it: he wades for the middle of the street, jumping)
					_path = PackedVector3Array([Vector3(clampf(n.x, -30.0, 30.0) * 0.8, 0.5, 32.0)])
				break
		_pi = 0
		_tick = 0
		_outs += 1
		_p.global_position = _from + Vector3.UP * 0.1
		_p.velocity = Vector3.ZERO
		return false
	_tick += 1
	var at := _p.global_position
	while _pi < _path.size() - 1 and Vector2(_path[_pi].x - at.x, _path[_pi].z - at.z).length() < 0.8:
		_pi += 1
	if _lost and Vector2(_path[0].x - at.x, _path[0].z - at.z).length() < 1.5:
		_lost = false
		_pi = 0
		_path = NavigationServer3D.map_get_path(map, at, Vector3(-2.5, 8.5, -37.0), true)
	var to := _path[_pi] - at
	_p.rotation.y = atan2(-to.x, -to.z)
	Input.action_press("move_fwd")
	Input.action_press("sprint")
	if _tick % 90 == 0 and Vector2(_p.velocity.x, _p.velocity.z).length() < 0.8:
		Input.action_press("jump")
	elif _tick % 90 == 10:
		Input.action_release("jump")
	if at.y > 1.45 and _p.is_on_floor() or _tick > 2400:
		if _tick > 2400:
			_stuck += 1
			print("WADE STUCK from ", _from, " now at ", at, " for ", _path[_pi])
		else:
			_times.append(_tick / 60.0)
		_let_go()
		_path = PackedVector3Array()
	return false
