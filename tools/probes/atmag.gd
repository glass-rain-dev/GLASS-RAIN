extends SceneTree
# The anti-tank rifle with EXTENDED MAGS (headless; LVL default 8). TIER 0..3
# (default 2) of the perk held; the gun in hand with its magazine full, the fire
# key pressed (through the real input) whenever the gun will take it, for SECS
# (default 9): every shot, every working of the bolt and every reload printed
# with its time, the rounds in the gun and slung, and the bolt (0 shut, 1 back)
# as each begins and ends. Then TOPUP: one shot, the bolt worked, and R pressed
# with a round still chambered: the magazine topped up with the bolt left shut.
var _t0 := 0
var _m: Node
var _p: Node
var _g: Node
var _t := 0.0
var _step := 0
var _held := false
var _last := ""
var _secs := 9.0
var _shots: Array = []
var _bolt_max := 0.0
var _mag_was := -1

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	var up: Dictionary = ms.get("_upgrades")
	var tier := int(_env("TIER", "2"))
	if tier >= 1:
		up["extmags"] = true
	if tier >= 2:
		up["extmags_2"] = true
	if tier >= 3:
		up["extmags_3"] = true
	_secs = float(_env("SECS", "9"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _press(on: bool) -> void:
	var e := InputEventAction.new()
	e.action = "fire"
	e.pressed = on
	Input.parse_input_event(e)

func _state() -> String:
	if bool(_g.get("_reloading")):
		return "reload (%s)" % ("from open" if bool(_g.get("_reload_empty")) else "topping up, bolt shut")
	if float(_g.get("_rack_t")) >= 0.0:
		return "working the bolt"
	if bool(_g.get("_open")):
		return "bolt open"
	return "ready" if int(_g.get("_mag")) > 0 else "empty"

func _physics_process(d: float) -> bool:
	var now := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player")
		return false
	if now < 7.0:
		return false
	(_p as Node).set("_hp", 9999.0)
	if _g == null:
		for w in get_nodes_in_group("weapon"):
			if w.get("active"):
				_g = w
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var cam: Camera3D = _p.get("_cam")
		cam.rotation.x = 0.6                     # (into the sky: nothing in the line)
		print("ATM EXTENDED MAGS %s: the gun holds %d; in it %d, slung %d" % [_env("TIER", "2"), int(_g.call("_cap")), int(_g.get("_mag")), int(_g.get("_reserve"))])
		return false
	_t += d
	_bolt_max = maxf(_bolt_max, float(_g.call("_bolt_k")))
	var st := _state()
	if st != _last:
		print("ATM %5.2f s  %-32s in it %d, slung %d, bolt %.2f" % [_t, st, int(_g.get("_mag")), int(_g.get("_reserve")), float(_g.call("_bolt_k"))])
		_last = st
	var mg := int(_g.get("_mag"))
	if _step == 0 and _mag_was >= 0 and mg < _mag_was:
		_shots.append(_t)                # (a round left the gun)
	_mag_was = mg
	match _step:
		0:
			if _held:
				_press(false)
				_held = false
			elif st == "ready":
				_press(true)
				_held = true
			if _t > _secs:
				var gaps: Array = []
				for i in range(1, _shots.size()):
					gaps.append("%.2f" % (float(_shots[i]) - float(_shots[i - 1])))
				print("ATM %d shots; shot to shot: %s" % [_shots.size(), ", ".join(gaps)])
				_g.set("_mag", int(_g.call("_cap")))
				_g.set("_reserve", 9)
				_g.set("_open", false)
				_g.call("_update_ammo")
				_step = 1
				_t = 0.0
				if int(_g.call("_cap")) == 1:
					quit()
					return true
				print("ATM TOPUP: one short of full, a round chambered, R")
		1:
			if _held:
				_press(false)
				_held = false
			if _t > 0.3:
				_g.set("_mag", int(_g.call("_cap")) - 1)   # (as after a shot and the bolt worked: one chambered)
				_g.set("_open", false)
				_bolt_max = 0.0
				_g.call("_start_reload")                    # (what R does)
				_step = 3
		3:
			if st == "ready" and not bool(_g.get("_reloading")) and _t > 1.0:
				print("ATM TOPUP done: in it %d of %d, slung %d; the bolt opened as far as %.2f during it" % [int(_g.get("_mag")), int(_g.call("_cap")), int(_g.get("_reserve")), _bolt_max])
				quit()
				return true
			if _t > 12.0:
				print("ATM TOPUP never finished (%s)" % st)
				quit()
				return true
	return false
