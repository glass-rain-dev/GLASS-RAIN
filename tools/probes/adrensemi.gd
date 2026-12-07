extends SceneTree
# ADRENALINE on the semi-autos (headless): boots map LVL (default 8) with every
# gun owned and ADRENALINE at TIER (default 1), the garrison cleared; then for
# STACKS (default 10) stacks and for none, draws each gun in turn, fires it once
# through the real key and prints whether it is `semi`, the damage multiplier
# it reads and the cooldown its shot set (the time to the next one).
var _t0 := 0
var _p: Node
var _step := 0
var _gun := 0
var _stacks := 10
var _pass := 0
var _next := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var t := int(OS.get_environment("TIER")) if OS.get_environment("TIER") != "" else 1
	_stacks = int(OS.get_environment("STACKS")) if OS.get_environment("STACKS") != "" else 10
	var up: Dictionary = ms.get("_upgrades")
	up["adrenaline"] = true
	if t >= 2:
		up["adrenaline_2"] = true
	if t >= 3:
		up["adrenaline_3"] = true
	var own: Dictionary = ms.get("_owned")
	for k in own:
		own[k] = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var now := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player")
		if _p == null or now < 5.0:
			_p = null
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		_next = now + 0.3
		return false
	if now < _next:
		return false
	var ws: Array = _p.get("_weapons")
	var n := _stacks if _pass == 0 else 0
	_p.set("_adren_n", n)
	_p.set("_adren_t", 30.0)
	match _step:
		0:   # draw the gun
			for i in ws.size():
				ws[i].call("set_active", i == _gun)
			_p.set("_weapon_idx", _gun)
			_next = now + 1.6
			_step = 1
		1:   # fire it
			Input.action_press("fire")
			_next = now + 0.03
			_step = 2
		2:
			Input.action_release("fire")
			var w: Node = ws[_gun]
			var ms: Script = load("res://scripts/main.gd")
			print("ADREN stacks %2d  rush x%.3f  %-28s semi %-5s  damage x%.3f  cooldown %.3f s  (fire rate %.3f)" % [
				n, float(ms.call("rush")), w.get_script().resource_path.get_file(), str(w.get("semi")),
				float(w.call("_dmg_mult")), float(w.get("_cooldown")), float(w.get("_fire_rate"))])
			_gun += 1
			_step = 0
			_next = now + 0.2
			if _gun >= ws.size():
				_gun = 0
				_pass += 1
				if _pass >= 2:
					quit()
	return false
