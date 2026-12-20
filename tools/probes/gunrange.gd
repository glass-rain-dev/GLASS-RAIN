extends SceneTree
# What an automatic does at range (headless; add --fixed-fps 60 to run it
# faster than the clock): you and one rifleman stood on a bare deck over LVL
# (default 8), he held still, your sights held on his chest every tick (so no
# recoil: it is the gun's own cone, rate and damage that are measured). Each of
# GUNS (default lmg,rifle,smg) is fired from cold through the real key for SECS
# (4) at each of DISTS (10,20,30,45,60 m), N (4) times over, with a magazine
# that never runs out. AIM=0 from the hip; UPG=key,... run perks and mods held;
# CROUCH=1 crouched (DUG IN's bipod). Prints the share of rounds that hit and
# the damage done by 1, 2 and SECS s in, and a second's damage at the end.
const DECK := 300.0
var _m: Node
var _p: Node3D
var _g: Node
var _man: Node3D
var _guns: PackedStringArray
var _dists: Array[float] = []
var _secs := 4.0
var _n := 4
var _t := 0.0
var _st := 0
var _gi := 0
var _di := 0
var _k := 0
var _hp0 := 0.0
var _mag0 := 0
var _sum := [0.0, 0.0, 0.0, 0.0]   # by 1 s, by 2 s, by SECS, the last second
var _marks := [0.0, 0.0, 0.0]
var _shots := 0
var _hits := 0
var _last := 0.0

func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var own: Dictionary = ms.get("_owned")
	for k in own:
		own[k] = true
	var up: Dictionary = ms.get("_upgrades")
	for k in _env("UPG", "").split(",", false):
		up[k] = true
	_guns = _env("GUNS", "lmg,rifle,smg").split(",", false)
	for s in _env("DISTS", "10,20,30,45,60").split(",", false):
		_dists.append(float(s))
	_secs = float(_env("SECS", "4"))
	_n = int(_env("N", "4"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m

func _setup() -> bool:
	_p = get_first_node_in_group("player") as Node3D
	if _p == null or _t < 5.0:
		return false
	_m.call("hold_enemies", 600000)
	for b in get_nodes_in_group("bots"):
		if _man == null and b.get("_kind") == "rifle" and not bool(b.get("is_elite")):
			_man = b
		else:
			b.queue_free()
	if _man == null:
		print("GUNRANGE no rifleman")
		quit()
		return false
	_man.set_physics_process(false)
	_man.set_process(false)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(20.0, 1.0, 300.0)
	cs.shape = bs
	sb.add_child(cs)
	_m.add_child(sb)
	sb.global_position = Vector3(0.0, DECK - 0.5, 0.0)
	_p.global_position = Vector3(0.0, DECK + 0.1, 100.0)
	print("GUNRANGE %s%s" % ["from the hip" if _env("AIM", "1") == "0" else "aimed", ", UPG " + _env("UPG", "") if _env("UPG", "") != "" else ""])
	return true

func _hold() -> void:
	_man.global_position = Vector3(0.0, DECK, 100.0 - _dists[_di])
	_p.set("_hp", 99999.0)
	var cam: Camera3D = _p.get("_cam")
	var to := _man.global_position + Vector3(0.0, 1.3, 0.0) - cam.global_position
	_p.rotation = Vector3(0.0, atan2(-to.x, -to.z), 0.0)
	cam.rotation = Vector3(atan2(to.y, Vector2(to.x, to.z).length()), 0.0, 0.0)

func _took() -> float:
	return _hp0 - float(_man.get("_hp"))

func _physics_process(d: float) -> bool:
	_t += d
	if _st == 0:
		if _setup():
			_st = 1
			_t = 0.0
		return false
	_hold()
	match _st:
		1:   # the gun up, cold and settled
			if _t <= d:
				_p.call("_set_weapon_key", _guns[_gi])
				_g = (_p.get("_weapons") as Array)[int(_p.get("_weapon_idx"))]
				if _env("AIM", "1") != "0":
					Input.action_press("aim")
				if _env("CROUCH", "0") == "1":
					Input.action_press("crouch")
			_g.set("_mag", 900)
			if _t > 2.5:
				_mag0 = 900
				_man.set("_hp", 1.0e6)
				_hp0 = 1.0e6
				_last = 0.0
				_t = 0.0
				_marks = [0.0, 0.0, 0.0]
				Input.action_press("fire")
				_st = 2
		2:   # the trigger down
			var took := _took()
			if took > _last:
				_hits += 1            # (a tick with a hit in it: no gun here fires two in one)
				_last = took
			if _t <= 1.0: _marks[0] = took
			if _t <= 2.0: _marks[1] = took
			if _t <= _secs - 1.0: _marks[2] = took
			if _t >= _secs:
				Input.action_release("fire")
				_shots += _mag0 - int(_g.get("_mag"))
				_sum[0] += _marks[0]
				_sum[1] += _marks[1]
				_sum[2] += took
				_sum[3] += took - _marks[2]
				_k += 1
				_t = 0.0
				_st = 1
				if _k >= _n:
					_report()
	return false

func _report() -> void:
	var n := float(_n)
	print("GUNRANGE %-6s %3.0f m: %3.0f%% hit   by 1 s %4.0f   2 s %4.0f   %.0f s %4.0f   the last second %4.0f" % [_guns[_gi], _dists[_di],
		100.0 * float(_hits) / maxf(1.0, float(_shots)), _sum[0] / n, _sum[1] / n, _secs, _sum[2] / n, _sum[3] / n])
	_k = 0
	_hits = 0
	_shots = 0
	_sum = [0.0, 0.0, 0.0, 0.0]
	_di += 1
	if _di >= _dists.size():
		_di = 0
		_gi += 1
		if _gi >= _guns.size():
			quit()
