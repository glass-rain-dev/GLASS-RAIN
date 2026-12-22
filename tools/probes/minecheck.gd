extends SceneTree
# THE MINELAYER and its mines, checked (headless; LVL default 8 (13, the City, for
# MODE=unit: it wants level ground), the Shoreline's
# open ground). MODE=unit (default) clears the garrison and, mine by mine:
#  1. a mine dropped 5 m ahead, armed, and you walked onto it through the real
#     move key: when it clicked, when it went, what you took;
#  2. a mine struck by a garrison round (Main._src empty): it must stay; then by
#     one of yours (Main._src "rifle"): it must go;
#  3. a mine beside a charge of yours set off (c4.gd): it must go with it;
#  4. a mine with three riflemen round it at 1, 2.5 and 4 m, shot: their health;
#  5. a mine disarmed (the map cleared) and walked over: it must stay.
# MODE=lay: MINELAYERS (default 2) minelayers set down LAYFAR m off, you walked
# in a ring (RING m across) for SECS; every mine laid (where, how far from you,
# from the navmesh and from your trail), every one that went off and what you
# took; whether any minelayer ever fired.
# MODE=behe: the Behemoth's fight on LVL (use 2), its first minelayers brought
# forward to FIRST s; every 2 s the hunters, minelayers and mines alive.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _mode := "unit"
var _step := 0
var _st := 0.0
var _held := {}
var _mine: Node3D
var _men: Array = []
var _hp0 := {}
var _taken := 0.0
var _known := {}
var _log_t := 0.0
var _fired := 0
var _boss: Node

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_mode = _env("MODE", "unit")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "13" if _mode == "unit" else "8")))
	ms.set("_stage", int(_env("STG", "13" if _mode == "behe" else "5")))
	ms.set("_dbg_boss", "behemoth" if _mode == "behe" else "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _hold(action: String, on: bool) -> void:
	if bool(_held.get(action, false)) == on:
		return
	_held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p + Vector3(0, -10, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _new_mine(at: Vector3) -> Node3D:
	var m := Node3D.new()
	m.set_script(load("res://scripts/mine.gd"))
	_m.add_child(m)
	m.call("drop", _floor(at) + Vector3.UP * 1.2)
	return m

func _hit_body(m: Node) -> Node:
	for c in m.get_children():
		if c is StaticBody3D:
			return c
	return null

func _face(at: Vector3) -> void:
	var d := at - _p.global_position
	_p.rotation.y = atan2(-d.x, -d.z)

# your health held up, what you took counted
func _hp_tick() -> void:
	var hp := float(_p.get("_hp"))
	if hp < 9999.0:
		_taken += 9999.0 - hp
	_p.set("_hp", 9999.0)

func _physics_process(delta: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _s() < 7.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	_hp_tick()
	match _mode:
		"unit": return _unit(delta)
		"lay": return _lay(delta)
		"behe": return _behe(delta)
	return true

func _unit(_d: float) -> bool:
	_st += _d
	match _step:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_mine = _new_mine(_p.global_position + _fwd() * 5.0)
			_face(_mine.global_position)
			_taken = 0.0
			_step = 1
			_st = 0.0
		1:
			if _st > 2.0 and not bool(_mine.get("_armed")):
				print("MINE 1: not armed 2 s after it was dropped (landed %s)" % str(_mine.get("_landed")))
			if _st > 2.0:
				_face(_mine.global_position)
				_hold("move_fwd", true)
				_step = 2
				_st = 0.0
		2:
			if not is_instance_valid(_mine):
				_hold("move_fwd", false)
				print("MINE 1: walked onto: gone %.2f s after starting to walk; you took %.0f" % [_st, _taken])
				_step = 3
				_st = 0.0
			elif bool(_mine.get("_done")) and not _held.has("clicked"):
				_held["clicked"] = true
				print("MINE 1: clicked at %.2f s, %.2f m across from you" % [_st, Vector2(_mine.global_position.x - _p.global_position.x, _mine.global_position.z - _p.global_position.z).length()])
			elif _st > 6.0:
				_hold("move_fwd", false)
				print("MINE 1: FAILED, walked 6 s and it never went (at %.2f m)" % _mine.global_position.distance_to(_p.global_position))
				_step = 3
				_st = 0.0
		3:
			if _st > 1.0:
				_taken = 0.0
				_mine = _new_mine(_p.global_position + _fwd() * 14.0)
				_step = 4
				_st = 0.0
		4:
			if _st > 2.0:
				var body := _hit_body(_mine)
				var main_s: Script = load("res://scripts/main.gd")
				main_s.set("_src", "")
				body.call("take_damage", 20.0, _mine.global_position)
				print("MINE 2: a garrison round: %s" % ("still there (right)" if not bool(_mine.get("_done")) else "WENT OFF (wrong)"))
				main_s.set("_src", "rifle")
				body.call("take_damage", 20.0, _mine.global_position)
				main_s.set("_src", "")
				_step = 5
				_st = 0.0
		5:
			if _st > 0.3:
				print("MINE 2: a round of yours: %s; you took %.0f at %.1f m" % ["gone (right)" if not is_instance_valid(_mine) else "STILL THERE (wrong)", _taken, 14.0])
				_taken = 0.0
				_mine = _new_mine(_p.global_position + _fwd() * 12.0)
				_step = 6
				_st = 0.0
		6:
			if _st > 2.0:
				var c4 := Node3D.new()
				c4.set_script(load("res://scripts/c4.gd"))
				_m.add_child(c4)
				var at := _floor(_mine.global_position + _fwd().cross(Vector3.UP) * 3.0)
				c4.global_position = at
				c4.call("_plant", at, Vector3.UP)
				c4.call("detonate")
				_step = 7
				_st = 0.0
		7:
			if _st > 0.5:
				print("MINE 3: a charge of yours 3 m off: %s" % ["gone with it (right)" if not is_instance_valid(_mine) else "STILL THERE (wrong)"])
				_mine = _new_mine(_p.global_position + _fwd() * 16.0)
				for i in 3:
					var r := [1.0, 2.5, 4.0][i] as float
					_m.call("_spawn_bot", _floor(_mine.global_position + _fwd().cross(Vector3.UP) * r) + Vector3.UP * 0.2, false)
				_step = 8
				_st = 0.0
		8:
			if _st > 2.0:
				_men = get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
				for b in _men:
					b.set("process_mode", Node.PROCESS_MODE_DISABLED)    # (stood still)
					_hp0[b] = float(b.get("_hp"))
				var main_s: Script = load("res://scripts/main.gd")
				main_s.set("_src", "rifle")
				_hit_body(_mine).call("take_damage", 20.0, _mine.global_position)
				main_s.set("_src", "")
				_step = 9
				_st = 0.0
		9:
			if _st > 0.4:
				for b in _men:
					if is_instance_valid(b):
						print("MINE 4: a rifleman %.1f m off: %.0f -> %.0f%s" % [(b as Node3D).global_position.distance_to(_floor(_p.global_position + _fwd() * 16.0)), _hp0[b], float(b.get("_hp")), " (dead)" if bool(b.get("_dead")) else ""])
						b.queue_free()
				_mine = _new_mine(_p.global_position + _fwd() * 5.0)
				_step = 10
				_st = 0.0
		10:
			if _st > 2.0:
				get_nodes_in_group("mine").map(func(m): m.call("disarm"))
				_face(_mine.global_position)
				_hold("move_fwd", true)
				_step = 11
				_st = 0.0
		11:
			if _st > 2.5:
				_hold("move_fwd", false)
				print("MINE 5: disarmed and walked over: %s" % ["still there, dark (right)" if is_instance_valid(_mine) and not bool(_mine.get("_done")) else "WENT OFF (wrong)"])
				print("MINE done")
				return true
	return false

# The minelayers at work, you walked round a ring.
func _lay(delta: float) -> bool:
	if _step == 0:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var far := float(_env("LAYFAR", "30"))
		for i in int(_env("MINELAYERS", "2")):
			var a := TAU * float(i) / 2.0 + 0.7
			_m.call("spawn_add", _p.global_position + Vector3(cos(a) * far, 10.0, sin(a) * far), "minelayer")
		_step = 1
		_st = 0.0
		_taken = 0.0
		return false
	_st += delta
	var ring := float(_env("RING", "24"))
	_hold("move_fwd", true)
	_p.rotation.y += delta * 9.98 / (ring * 0.5)
	for b in get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("is_minelayer") == true and int(b.get("_burst_left")) > 0:
			_fired += 1
	var main_s: Script = load("res://scripts/main.gd")
	var trail: Array = main_s.get("_trail")
	var map := _p.get_world_3d().navigation_map
	var now := {}
	for m in get_nodes_in_group("mine"):
		if not is_instance_valid(m):
			continue
		now[m] = true
		if not _known.has(m) and bool(m.get("_landed")):
			_known[m] = (m as Node3D).global_position
			var at := (m as Node3D).global_position
			var near_t := 999.0
			for p: Vector3 in trail:
				near_t = minf(near_t, p.distance_to(at))
			print("MINE laid at %.1f s: %s, %.1f m from you, %.2f off the navmesh, %.1f m from your trail (%d down)" % [_st, str(at.snapped(Vector3.ONE * 0.1)), at.distance_to(_p.global_position), at.distance_to(NavigationServer3D.map_get_closest_point(map, at)), near_t, get_nodes_in_group("mine").size()])
	for m in _known.keys():
		if not now.has(m) and _known[m] != null:
			print("MINE went off at %.1f s at %s, %.1f m from you; you have taken %.0f" % [_st, str((_known[m] as Vector3).snapped(Vector3.ONE * 0.1)), (_known[m] as Vector3).distance_to(_p.global_position), _taken])
			_known[m] = null
	_log_t -= delta
	if _log_t <= 0.0:
		_log_t = 5.0
		var s := ""
		for b in get_nodes_in_group("bots"):
			if is_instance_valid(b) and b.get("is_minelayer") == true:
				var g: Vector3 = b.get("_ml_goal")
				s += " [%.0f m off, %.0f up%s]" % [Vector2(b.global_position.x - _p.global_position.x, b.global_position.z - _p.global_position.z).length(), (b as Node3D).global_position.y - _p.global_position.y, "" if g == Vector3.INF else ", going to lay %.0f m from you" % g.distance_to(_p.global_position)]
		print("MINE %.0f s: minelayers%s" % [_st, s])
	if _st > float(_env("SECS", "60")):
		_hold("move_fwd", false)
		print("MINE end: %d laid, %d went off, you took %.0f, ticks a minelayer had a burst on: %d" % [_known.size(), _known.values().filter(func(v): return v == null).size(), _taken, _fired])
		return true
	return false

# The Behemoth's fight: its hunters and its minelayers counted apart.
func _behe(delta: float) -> bool:
	_st += delta
	if _boss == null and fmod(_st, 1.0) < delta:
		for n in get_root().find_children("*", "", true, false):
			if n.get("DRONE_CAP") != null:
				_boss = n
				break
	var behe := _boss
	if behe != null and _step == 0:
		behe.set("_ml_t", float(_env("FIRST", "4")))
		_step = 1
	_log_t -= delta
	if _log_t <= 0.0:
		_log_t = 2.0
		var hunters := 0
		var layers := 0
		for b in get_nodes_in_group("bots"):
			if is_instance_valid(b) and b.get("is_gargoyle") == true and b.get("_dead") != true:
				if b.get("is_minelayer") == true:
					layers += 1
				else:
					hunters += 1
		print("MINE behe %.0f s: hunters %d, minelayers %d, mines %d%s" % [_st, hunters, layers, get_nodes_in_group("mine").size(), "" if behe != null else " (no Behemoth found)"])
	return _st > float(_env("SECS", "70"))
