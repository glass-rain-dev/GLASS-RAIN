extends SceneTree
# A reload carried through a map load (headless, LVL default 8, a minute or so):
# each gun in turn (GUNS=key,...), its magazine run down, the reload begun and
# taken to AT (default 0.5) of its way, the state saved and the guns made again
# as a new map makes them; then whether it goes on from there, when it ends and
# what is in the gun and carried.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _p: Node
var _guns: PackedStringArray
var _i := 0
var _st := 0
var _g: Node
var _t := 0.0
var _was := []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	Main._level = int(_env("LVL", "8"))
	Main._stage = 3
	Main._dbg_boss = "none"
	Main._debug_run = true
	_guns = _env("GUNS", "pistol,smg,rifle,shotgun,lmg,launcher,atrifle").split(",")
	for k in Main._owned:
		Main._owned[k] = true
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _physics_process(d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 5000:
		return false
	_p = get_first_node_in_group("player")
	_p.set("_hp", 9999.0)
	for b in get_nodes_in_group("bots"):
		b.set_physics_process(false)
	_t += d
	match _st:
		0:
			_p.call("_set_weapon_key", _guns[_i])
			_g = _p.get("_weapons")[_p.get("_weapon_idx")]
			_g.set("_mag", 0)
			_g.set("_reserve", 30)
			_t = 0.0
			_st = 1
		1:
			if _t > 1.2:
				if not _g.get("_reloading"):
					_g.call("_start_reload")
				_st = 2
		2:
			var u: float = _g.call("reload_at")
			if u >= float(_env("AT", "0.5")) or (_t > 8.0):
				_was = [u, _g.get("_mag"), _g.get("_reserve")]
				_p.call("refresh_weapons")
				_g = _p.get("_weapons")[_p.get("_weapon_idx")]
				print("%-9s at %.2f of it, %d / %d  ->  %s at %.2f" % [_guns[_i], u, _was[1], _was[2], "reloading" if _g.get("_reloading") else "NOT RELOADING", _g.call("reload_at")])
				_t = 0.0
				_st = 3
		3:
			if not _g.get("_reloading") or _t > 8.0:
				print("          over %.2f s on (its whole time %.2f): %d / %d" % [_t, _g.get("_reload_time"), _g.get("_mag"), _g.get("_reserve")])
				_i += 1
				_st = 0
				return _i >= _guns.size()
	return false
