extends SceneTree
# The shotgun's pellets losing damage with distance (headless): boots LVL
# (default 8, open ground), holds the garrison and keeps one rifleman, then at
# each of DISTS (default 5,12,20,30,40 m) fires one pellet from that far off
# straight at his chest with the shotgun's own damage and FALLOFF, and prints
# what it took off him against a whole pellet.
const Projectile = preload("res://scripts/projectile.gd")
var _t0 := 0
var _m: Node
var _man: Node3D
var _dists: Array = []
var _i := -1
var _hp0 := 0.0
var _wait := 0.0
var _pdmg := 0.0
var _fall := Vector3.ZERO

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	var sg: Script = load("res://scripts/shotgun.gd")
	_pdmg = float(sg.get_script_constant_map()["PELLET_DAMAGE"])
	_fall = sg.get_script_constant_map()["FALLOFF"]
	for s in (OS.get_environment("DISTS") if OS.get_environment("DISTS") != "" else "5,12,20,30,40").split(","):
		_dists.append(float(s))

func _process(d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t < 4.0:
		return false
	p.set("_hp", 99999.0)
	if _man == null:
		_m.call("hold_enemies", 600000)
		for b in get_nodes_in_group("bots"):
			if _man == null and b.get("is_runner") == false and b.get("is_brute") == false and b.get("is_gargoyle") == false and b.get("is_sniper") == false:
				_man = b
			else:
				b.queue_free()
		if _man == null:
			print("PELLET no rifleman to shoot")
			quit()
		print("PELLET a pellet is %.1f; falloff whole to %.0f m, %.0f%% by %.0f m" % [_pdmg, _fall.x, _fall.z * 100.0, _fall.y])
		return false
	_wait -= d
	if _wait > 0.0:
		return false
	if _i >= 0:
		var took := _hp0 - float(_man.get("_hp"))
		print("PELLET %4.0f m: took %5.1f (%3.0f%% of a whole pellet)" % [_dists[_i], took, took / _pdmg * 100.0])
	_i += 1
	if _i >= _dists.size():
		quit()
		return true
	var chest := _man.global_position + Vector3(0.0, 1.4, 0.0)
	_man.set("_hp", 100000.0)
	_hp0 = 100000.0
	var from := chest + Vector3(0.0, 0.6, 1.0).normalized() * float(_dists[_i])   # (down onto him: clear of the ground)
	var pel: Node3D = Projectile.new()
	pel.set("pellet", true)
	pel.set("falloff", _fall)
	get_root().add_child(pel)
	pel.call("setup", from, chest - from, p, _pdmg, 160.0, PackedStringArray(["bots", "bot_part"]))
	_wait = 1.0
	return false
