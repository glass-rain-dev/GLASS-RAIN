extends SceneTree
# How hard the garrison hits (env LVL, STG, MODE=still|strafe, DUR seconds):
# the player is unkillable and never fires, faces the nearest enemy it can see,
# and either stands or sprint-strafes left and right. Damage is read off its
# health every physics frame. Reports damage per second, the worst one-second
# window, and the shortest stretch in which a full 130 HP would have gone.
var _p: Node
var _t0 := 0
var _phase := 0
var _gt := 0.0
var _hp_prev := 0.0
var _log: Array = []          # [time, damage] per hit frame
var _hits := 0
var _seen := 0.0
var _seen_n := 0
var _side := 1.0
var _flip := 0.0
var _mode := "still"
var _tok := 0.0
var _tok_max := 0
var _dur := 20.0
func _init() -> void:
	if OS.get_environment("SEED") != "":
		seed(int(OS.get_environment("SEED")))
	_mode = OS.get_environment("MODE") if OS.get_environment("MODE") != "" else "still"
	_dur = float(OS.get_environment("DUR")) if OS.get_environment("DUR") != "" else 20.0
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL"))); ms.set("_stage", int(OS.get_environment("STG")))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _ev(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)
func _visible() -> Array:
	var cam: Camera3D = _p.get("_cam")
	var space := get_root().world_3d.direct_space_state
	var out: Array = []
	for b in _p.get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or bool(b.get("_dead")):
			continue
		var chest := (b as Node3D).global_position + Vector3(0.0, 1.1, 0.0)
		if cam.global_position.distance_to(chest) > 90.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, chest)
		q.exclude = [(_p as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.collider == b:
			out.append(b)
	return out
func _physics_process(delta: float) -> bool:
	if _phase == 0:
		if Time.get_ticks_msec() - _t0 < 3000:
			return false
		for n in current_scene.find_children("*", "CharacterBody3D", true, false):
			if n.is_in_group("player"): _p = n
		_p.set_process_input(false)
		_p.set("_hp", 1000000.0)
		_hp_prev = 1000000.0
		print("DPS L%s S%s %s: %d enemies" % [OS.get_environment("LVL"), OS.get_environment("STG"), _mode, _p.get_tree().get_nodes_in_group("bots").size()])
		if _mode == "strafe" or _mode == "circle":
			_ev("sprint", true)
		if _mode == "circle":
			_ev("move_right", true)          # (one way, all the time: round whatever it faces)
		_phase = 1
		return false
	_gt += delta
	var hp := float(_p.get("_hp"))
	if hp < _hp_prev - 0.001:
		_log.append([_gt, _hp_prev - hp])
		_hits += 1
	_hp_prev = hp
	if hp < 500000.0:
		_p.set("_hp", 1000000.0)
		_hp_prev = 1000000.0
	var nt := 0
	for b in _p.get_tree().get_nodes_in_group("bots"):
		if bool(b.get("_token")): nt += 1
	_tok += nt
	_tok_max = maxi(_tok_max, nt)
	var vis := _visible()
	_seen += vis.size()
	_seen_n += 1
	if not vis.is_empty():
		var cam: Camera3D = _p.get("_cam")
		var best: Node3D = null
		var bd := 1e9
		for b in vis:
			var d: float = cam.global_position.distance_to((b as Node3D).global_position)
			if d < bd:
				bd = d
				best = b
		_p.call("force_look", best.global_position + Vector3(0.0, 1.1, 0.0))
	if _mode == "strafe":
		_flip -= delta
		if _flip <= 0.0:
			_flip = randf_range(0.8, 1.5)
			_ev("move_left" if _side > 0.0 else "move_right", false)
			_side = -_side
			_ev("move_left" if _side > 0.0 else "move_right", true)
	if _gt >= _dur:
		var tot := 0.0
		for e in _log: tot += float(e[1])
		var worst := 0.0
		var ttk := 999.0
		for i in _log.size():
			var s := 0.0
			for j in range(i, _log.size()):
				var dt: float = float(_log[j][0]) - float(_log[i][0])
				s += float(_log[j][1])
				if dt <= 1.0:
					worst = maxf(worst, s)
				if s >= 130.0:
					ttk = minf(ttk, dt)
					break
		var big: Array = _log.duplicate()
		big.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
		var tops := []
		for k in mini(8, big.size()):
			tops.append("%.1f@%.2f" % [float(big[k][1]), float(big[k][0])])
		print("DPS biggest hits: %s" % ", ".join(tops))
		print("DPS L%s S%s %s: %.0f dmg in %.0f s = %.1f dps, %d hits, worst 1 s %.0f, fastest 130 HP %.2f s, %.1f enemies in sight, tokens avg %.1f max %d" % [
			OS.get_environment("LVL"), OS.get_environment("STG"), _mode, tot, _dur, tot / _dur, _hits, worst, ttk, _seen / maxf(_seen_n, 1), _tok / maxf(_seen_n, 1), _tok_max])
		quit()
		return true
	return false
