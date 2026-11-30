extends SceneTree
# The anti-tank rifle through a real map's cover (headless; LVL default 0): the
# garrison held where it stands, then a real round out of the gun (its _fire,
# aimed) at each man you cannot see from the spawn, one at a time, nearest
# first, up to N (default 10). For each: how far, what the line meets first, and
# whether he died. Every one should, unless the line runs into the ground or a
# hill (a concave shape or a heightmap: shape type 7 or 8), which stops it.
# Shape types: 2 ball, 3 box, 4 capsule, 5 cylinder, 6 hull, 7 concave, 8 heightmap.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _g: Node
var _men: Array = []
var _i := 0
var _t_shot := 0.0
var _hp0 := 0.0
var _dead := 0
var _stopped := 0
var _n := 0
var _most := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", int(_env("STG", "6")))
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	_n = int(_env("N", "10"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _chest(b: Node3D) -> Vector3:
	return b.global_position + Vector3(0, 1.1, 0)

func _eye() -> Vector3:
	return (_p.get("_cam") as Camera3D).global_position

func _first(to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(_eye(), to, 0xFFFFFFFF ^ (1 << 14), [_p.get_rid()])
	return get_root().get_world_3d().direct_space_state.intersect_ray(q)

func _aim_at(p: Vector3) -> void:
	var cam: Camera3D = _p.get("_cam")
	var to := p - cam.global_position
	_p.rotation.y = atan2(-to.x, -to.z)
	cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 9.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	_p.set("_hp", 9999.0)
	_p.velocity = Vector3.ZERO
	if _g == null:
		for w in get_nodes_in_group("weapon"):
			if w.get("active"):
				_g = w
		for b in get_nodes_in_group("bots"):
			if b.get("is_boss") == true or bool(b.get("_dead")):
				continue
			b.set_physics_process(false)
			var fh := _first(_chest(b))
			if not fh.is_empty() and fh["collider"] != b:
				_men.append(b)
		var me := _p.global_position
		_men.sort_custom(func(a, c): return me.distance_to(a.global_position) < me.distance_to(c.global_position))
		_men = _men.slice(0, _n)
		print("ATW LVL %s: %d men out of sight, shooting %d" % [_env("LVL", "0"), get_nodes_in_group("bots").size(), _men.size()])
		return false
	if _i >= _men.size():
		print("ATW %d of %d dead; %d lines stopped by the ground; at most %d passes of the round's 160" % [_dead, _men.size(), _stopped, _most])
		quit()
		return true
	var b: Node3D = _men[_i]
	var now := float(Time.get_ticks_msec()) / 1000.0
	if _t_shot == 0.0:
		if not is_instance_valid(b) or bool(b.get("_dead")):
			_dead += 1
			print("ATW %2d. already dead: an earlier round went through him" % _i)
			_i += 1
			return false
		_aim_at(_chest(b))
		var fh := _first(_chest(b))
		var ty := -1
		if not fh.is_empty():
			ty = PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(fh["rid"], int(fh["shape"])))
		if ty == 7 or ty == 8:
			_stopped += 1
		_hp0 = float(b.get("_hp"))
		b.set_meta("atw", "%5.1f m, meets %s %.1f m off (shape %d)" % [_p.global_position.distance_to(b.global_position), str(fh["collider"].name) if not fh.is_empty() else "-", _eye().distance_to(fh["position"]) if not fh.is_empty() else -1.0, ty])
		_g.set("_mag", 1)
		_g.set("_reserve", 9)
		_g.set("_reloading", false)
		_g.set("_kick_open", false)
		_g.set("_aim", 1.0)
		_g.call("_fire")
		_t_shot = now
		return false
	if now - _t_shot < 0.15:
		return false
	var died := not is_instance_valid(b) or bool(b.get("_dead"))
	if died:
		_dead += 1
	var np := int((load("res://scripts/atrifle.gd") as GDScript).get("last_passes"))
	_most = maxi(_most, np)
	print("ATW %2d. %s: %s" % [_i, str(b.get_meta("atw")) if is_instance_valid(b) else "?", "dead" if died else "ALIVE (%.0f of %.0f)" % [float(b.get("_hp")), _hp0]] + ", %d passes" % np)
	_t_shot = 0.0
	_i += 1
	return false
