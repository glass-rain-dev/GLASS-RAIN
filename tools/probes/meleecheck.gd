extends SceneTree
# The melee, checked (headless): boots LVL (default 8, open ground), clears the
# garrison, and for each distance in DISTS (default 2,3.5,5,6.5,8) stands one
# rifleman (KIND=brute a brute, ELITE=1 an elite) that far in front of you,
# turned toward him, presses MELEE through the real key and prints how far the
# charge carried you and how fast, when the blow landed, what it did to him
# (hp, dead, how far he was knocked), and whether the world slowed
# (Engine.time_scale: it must not, the hit-stop was taken out 2026-12-08). OFF=deg turns you that far off him first, to test the cone and sweep.
# UPG=key,key run perks held (ravaging,ravaging_2: RAVAGING STRIKES I and II).
# ACT=2 the sword. Run it with --fixed-fps 60: uncapped, the press can come and go
# between two ticks.
var _clock := 0.0
var _m: Node
var _p: CharacterBody3D
var _dists: Array = []
var _i := -1
var _b: Node3D
var _phase := 0
var _t := 0.0
var _from := Vector3.ZERO
var _bfrom := Vector3.ZERO
var _hp0 := 0.0
var _top := 0.0
var _slow := false
var _press := 0
var _landed := -1.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var up: Dictionary = ms.get("_upgrades")
	for k in _env("UPG", "").split(",", false):
		up[k] = true
	for s in _env("DISTS", "2,3.5,5,6.5,8").split(","):
		_dists.append(float(s))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m

# (the game's own clock, not the wall's: with other probes running beside it, a
# second by the wall was a few ticks of the game, and no blow had time to land)
func _s() -> float:
	return _clock

func _press_key(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = "melee"
	ev.pressed = down
	Input.parse_input_event(ev)

func _process(d: float) -> bool:
	_clock += d
	var now := _s()
	if _p == null:
		if now < 6.0:
			return false
		_p = get_first_node_in_group("player") as CharacterBody3D
		if _p == null:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		return false
	_p.set("_hp", 150.0)
	if Engine.time_scale < 0.5:
		_slow = true
	if _b == null or not is_instance_valid(_b):
		if _phase == 1:
			_phase = 2                     # (he is gone: a kill frees nothing at once, but be safe)
		if _phase == 0:
			_i += 1
			if _i >= _dists.size():
				print("MELEECHECK done")
				quit()
				return false
			var f := -_p.global_transform.basis.z
			f.y = 0.0
			f = f.normalized()
			var at := _p.global_position + f * float(_dists[_i])
			var brute := _env("KIND", "rifle") == "brute"
			_m.call("_spawn_bot", at, brute, false, false, false, false, false, false, false, false, false, _env("ELITE", "0") == "1")
			_phase = 5
			_t = now
			return false
	if _phase == 5:
		for b in get_nodes_in_group("bots"):
			if not b.is_queued_for_deletion() and not bool(b.get("_dead")):
				_b = b
		if _b == null:
			return false
		_b.set("process_mode", Node.PROCESS_MODE_DISABLED)    # he stands for it
		if now - _t < 0.6:
			return false
		var to := _b.global_position - _p.global_position
		_p.look_at(_p.global_position + Vector3(to.x, 0.0, to.z), Vector3.UP)
		_p.rotate_y(deg_to_rad(float(_env("OFF", "0"))))
		var cam := _p.get("_cam") as Camera3D
		cam.rotation.x = 0.0
		_b.set("process_mode", Node.PROCESS_MODE_INHERIT)
		_from = _p.global_position
		_bfrom = _b.global_position
		_hp0 = float(_b.get("_hp"))
		_top = 0.0
		_slow = false
		_landed = -1.0
		_press = 0
		_p.set("_melee_conn", -1.0)
		_phase = 1
		_t = now
		return false
	if _phase == 1:
		if _press == 0:
			_press_key(true)
			_press = 1
		elif _press == 1:
			_press_key(false)
			_press = 2
		var hv := Vector2(_p.velocity.x, _p.velocity.z).length()
		_top = maxf(_top, hv)
		if _landed < 0.0 and int(_p.get("_melee_conn") if _p.get("_melee_conn") != null else -1) >= 0 and float(_p.get("_melee_conn")) >= 0.0:
			_landed = now - _t
		if now - _t > 0.9:
			var moved := Vector2(_p.global_position.x - _from.x, _p.global_position.z - _from.z).length()
			var dead := not is_instance_valid(_b) or bool(_b.get("_dead"))
			var hp := 0.0 if not is_instance_valid(_b) else float(_b.get("_hp"))
			var knocked := 0.0 if not is_instance_valid(_b) else Vector2(_b.global_position.x - _bfrom.x, _b.global_position.z - _bfrom.z).length()
			var gap := 0.0 if not is_instance_valid(_b) else Vector2(_b.global_position.x - _p.global_position.x, _b.global_position.z - _p.global_position.z).length()
			print("MELEE at %.1f m: charged %.2f m (top %.1f m/s), landed %s, hp %.0f -> %.0f%s, knocked %.2f m, gap now %.2f, hit-stop %s" % [
				float(_dists[_i]), moved, _top, ("%.3f s" % _landed) if _landed >= 0.0 else "no", _hp0, hp, " DEAD" if dead else "",
				knocked, gap, "yes" if _slow else "no"])
			if is_instance_valid(_b):
				_b.queue_free()
			_b = null
			_phase = 0
	return false
