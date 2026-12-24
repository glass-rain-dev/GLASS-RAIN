extends SceneTree
# THE SWORD (ACT II; player.gd THE SWORD, blade_arm.gd). Windowed (--resolution
# 1280x720 --audio-driver Dummy --fixed-fps 60): on LVL (default 8) a man stood
# DIST (2.6) m in front of you, GUN (default rifle) in your hands, MELEE pressed
# through the real key twice, a picture every frame of both cuts tiled by
# sheet.gd as out/sword_<n>.png (N of them, default 18); prints when each blow
# landed and what it took. Headless with CRITS=n: n blows at a man of 1e9 HP: how
# many went all the way through, what each kind took, the furthest he can stand
# and be struck, and the swings a second with the key hammered (UPG=ravaging).
const OUT := "res://tools/probes/out/"
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _p: CharacterBody3D
var _man: Node3D
var _f := 0
var _st := 0
var _hp := 0.0
var _n := 18
var _swings := 0
var _was := -1.0
var _at := Vector3.ZERO

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	OS.set_environment("ACT", "2")
	OS.set_environment("DROWNED_SHARE", "0")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	for u in _env("UPG", "").split(",", false):
		(ms.get("_upgrades") as Array).append(u) if ms.get("_upgrades") is Array else (ms.get("_upgrades") as Dictionary).set(u, 1)
	_n = int(_env("N", "18"))
	change_scene_to_file("res://main.tscn")
	_t0 = Time.get_ticks_msec()

func _key(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = "melee"
	e.pressed = down
	Input.parse_input_event(e)

func _stand(d: float) -> void:
	var fwd := -_p.global_transform.basis.z
	_man.global_position = _at + fwd * d
	_man.rotation.y = atan2(fwd.x, fwd.z)
	_man.set("velocity", Vector3.ZERO)

func _gun() -> Node:
	return (_p.get("_weapons") as Array)[_p.get("_weapon_idx")]

func _process(_d: float) -> bool:
	if _p == null or not is_instance_valid(_p):
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if Time.get_ticks_msec() - _t0 < 7000:
		return false
	_f += 1
	if _st == 0:
		for b in get_nodes_in_group("bots"):
			b.free()
		_at = _p.global_position
		var fwd := -_p.global_transform.basis.z
		current_scene.call("_spawn_bot", _at + fwd * 6.0, false)
		_man = get_nodes_in_group("bots")[0]
		Main._godmode = true
		_man.set("_hp", 1e9)
		_p.call("_set_weapon_key", _env("GUN", "rifle"))
		_st = 1
		_f = 0
		return false
	if _st == 1:
		_stand(float(_env("DIST", "2.6")))
		_man.set_physics_process(false)
		if _f < 90:
			return false
		_st = 2
		_f = 0
		_hp = _man.get("_hp")
		if int(_env("CRITS", "0")) > 0:
			_crits(int(_env("CRITS", "0")))
			_st = 3
			_t0 = Time.get_ticks_msec() - 7000
			_swings = 0
		return false
	if _st == 3:
		# hammered
		_key(_f % 2 == 0)
		var t := float(_p.get("_melee_t"))
		if t >= 0.0 and (t < _was or _was < 0.0):
			_swings += 1
		_was = t
		if _f >= 240:
			print("SWORD hammered: %d swings in %d ticks (%.1f a second)" % [_swings, _f, _swings / (_f / 60.0)])
			quit()
			return true
		return false
	if _f == 1 or _f == 1 + int(float(_n) * 0.5):
		_key(true)
	elif _f == 3 or _f == 3 + int(float(_n) * 0.5):
		_key(false)
	_man.global_position = _at + -_p.global_transform.basis.z * maxf(float(_env("DIST", "2.6")), 0.0) if float(_env("PIN", "0")) > 0.0 else _man.global_position
	if float(_man.get("_hp")) < _hp:
		print("SWORD frame %d: %.0f, crit %s" % [_f, _hp - float(_man.get("_hp")), _gun().get("melee_crit")])
		_hp = _man.get("_hp")
	if _f >= 2 and _f < 2 + _n:
		get_root().get_texture().get_image().save_png(OUT + "sword_%02d.png" % (_f - 2))
	if _f > 2 + _n:
		quit()
		return true
	return false

func _crits(n: int) -> void:
	var w := _gun()
	var got := {}
	for i in n:
		var before := float(_man.get("_hp"))
		_man.set("_hp", 1000000.0)
		w.call("melee_strike", _man.global_position + Vector3.UP * 1.1)
		var took := roundi(1000000.0 - float(_man.get("_hp")))
		var k := "%d%s" % [took, " crit" if w.get("melee_crit") else ""]
		got[k] = int(got.get(k, 0)) + 1
		_man.set("_hp", 1000000.0)
	print("SWORD %d blows: %s; its reach %.1f m" % [n, got, w.call("melee_reach")])
