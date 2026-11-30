extends SceneTree
# A map's ALIVE_CAP (main.gd), checked (headless; LVL default 10, STG default 14):
# what the muster put on the field and held back, then every KILL_EVERY s
# (default 3) KILL of the field (default 25) die at once, and each second the
# field, the waiting, and where the newcomers came in (how far from you); on
# to the wave's end, which must come only when nobody is left anywhere.
var _t0 := 0
var _m: Node
var _p: Node3D
var _last_kill := 0.0
var _last_print := 0.0
var _known := {}
var _came: Array = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "10")))
	ms.set("_stage", int(_env("STG", "14")) - 1)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _field() -> Array:
	var out: Array = []
	for b in get_nodes_in_group("bots"):
		if not bool(b.get("_dead")):
			out.append(b)
	return out

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		if _p != null:
			for b in _field():
				_known[b] = true
			var plan: Dictionary = _m.get("_muster_plan")
			print("CAP mustered: on the field %d, held behind the cap %d, in the reserve %d (cap %s)" % [_field().size(), (_m.get("_capped") as Array).size(), (_m.get("_reserve") as Array).size(), str((load("res://scripts/main.gd") as GDScript).get("ALIVE_CAP").get(int(_env("LVL", "10")), "none"))])
		return false
	_p.set("_hp", 99999.0)
	if t < 12.0:
		return false
	for b in _field():
		if not _known.has(b):
			_known[b] = true
			_came.append((b as Node3D).global_position.distance_to(_p.global_position))
	if t - _last_kill >= float(_env("KILL_EVERY", "3")):
		_last_kill = t
		var f := _field()
		for i in mini(int(_env("KILL", "25")), f.size()):
			(f[i] as Node).call("take_damage", 999999.0, (f[i] as Node3D).global_position + Vector3(0, 1, 0))
	if t - _last_print >= 1.0:
		_last_print = t
		var near := 0.0
		for d in _came:
			near = minf(near if near > 0.0 else 9999.0, float(d))
		print("CAP %5.1f s  field %3d  waiting %3d  alive count %3d  came in %3d (nearest %.0f m)  cleared %s" % [t, _field().size(), (_m.get("_capped") as Array).size() + (_m.get("_reserve") as Array).size(), int(_m.get("_bots_alive")), _came.size(), near, str(_m.get("_cleared"))])
	if bool(_m.get("_cleared")) or t > 150.0:
		print("CAP done: cleared %s with %d on the field and %d waiting" % [str(_m.get("_cleared")), _field().size(), (_m.get("_capped") as Array).size() + (_m.get("_reserve") as Array).size()])
		quit()
		return true
	return false
