extends SceneTree
# The anti-tank rifle against a boss (headless; env BOSS default wynard, LVL
# default 5, STG default 9): the boss up, the gun's own _fire aimed at its
# chest and then its head; prints the bar each round took (one hit a round,
# not one for the hitbox and one for the body).
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _g: Node
var _b: Node3D
var _step := 0
var _f := 0
var _hp0 := 0.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "5")))
	ms.set("_stage", int(_env("STG", "9")))
	ms.set("_dbg_boss", _env("BOSS", "wynard"))
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _aim(p: Vector3) -> void:
	var cam: Camera3D = _p.get("_cam")
	var to := p - cam.global_position
	_p.rotation.y = atan2(-to.x, -to.z)
	cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 9.0:
		return false
	_p.set("_hp", 9999.0)
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true or n.has_method("is_head_point") and n.get("MAX_HP") != null and float(n.get("MAX_HP")) > 3000.0:
				_b = n as Node3D
		for w in get_nodes_in_group("weapon"):
			if w.get("active"):
				_g = w
		if _b == null:
			print("ATBOSS no boss found")
			quit()
			return true
		_b.set_physics_process(false)
		print("ATBOSS %s hp %.0f" % [_b.name, float(_b.get("_hp"))])
	_f += 1
	match _step:
		0, 1:
			if _f == 2:
				var at := _b.global_position + Vector3(0, 2.2 if _step == 0 else 4.2, 0)
				if _step == 1 and _b.has_method("head_world"):
					at = _b.call("head_world")
				_aim(at)
			if _f == 4:
				_hp0 = float(_b.get("_hp"))
				_g.set("_mag", 1)
				_g.set("_reloading", false)
				_g.set("_kick_open", false)
				_g.set("_aim", 1.0)
				_g.call("_fire")
			if _f == 20:
				print("ATBOSS round %d (%s): took %.0f" % [_step + 1, "chest" if _step == 0 else "high", _hp0 - float(_b.get("_hp"))])
				_step += 1
				_f = 0
		2:
			quit()
			return true
	return false
