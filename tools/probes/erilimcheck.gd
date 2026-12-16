extends SceneTree
# THE ERILIM, checked (headless): boots map LVL (default 0) at stage STG
# (default 10: wave 11) with ERILIM=n of them (default 1); ALONE=1 (default)
# clears the rest of the garrison. You are kept alive (your health put back each
# frame, what was taken added up, the missiles' apart from the gun's). Then, by
# phases: GROUND s stood still (its standoff, height, speed, sight, the gun);
# JUMPS s jumping each time you land (DOUBLE=1 a second jump at the top): the
# lock, each salvo, each missile's end; APPROACH s sprinting at the nearest
# (it should back off, slower than you); SHOOT s jumping again, every missile
# met by a ray from your eye on the guns' layers and struck as a round of yours
# would (shot down or not); then it is shot to death (its crash and wreck).
# Once a second each one: health, how far, how high over you, speed, sees you,
# its lock, salvo and reload; at the end the tallies.
var _t0 := 0
var _m: Node
var _p: Node3D
var _ready := false
var _er: Array = []
var _hp0 := 0.0
var _took_gun := 0.0
var _took_missile := 0.0
var _start := -1.0
var _next := 0.0
var _seen := {}            # missile id -> true
var _alive_m := {}         # missile id -> last position
var _launched := 0
var _burst := 0
var _shot := 0
var _tries := 0
var _jump_held := false
var _apex_done := false
var _phase := ""
var _killing := false
var _dead_at := -1.0
var _wrecked := false
var _salvos := 0
var _was_salvo := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	if OS.get_environment("ERILIM") == "":
		OS.set_environment("ERILIM", "1")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "0")))
	ms.set("_stage", int(_env("STG", "10")))
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _process(_delta: float) -> bool:
	var now := _s()
	if not _ready:
		_p = get_first_node_in_group("player") as Node3D
		if _p == null or now < 4.0:
			return false
		if NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
			return false
		if bool(load("res://scripts/main.gd").call("enemies_held")):
			return false
		_ready = true
		_start = now
		for b in get_nodes_in_group("bots"):
			if b.get("is_erilim") == true:
				_er.append(b)
			elif _env("ALONE", "1") == "1":
				b.queue_free()
		_hp0 = float(_p.get("_hp"))
		print("ERILIM %d on L%s, wave %d; you at %s" % [_er.size(), _env("LVL", "0"), int(_env("STG", "10")) + 1, _p.global_position])
		for b: Node3D in _er:
			print("  #%d hp %.0f at %s, %.1f m off" % [b.get_instance_id() % 1000, float(b.get("_hp")), b.global_position, b.global_position.distance_to(_p.global_position)])
		return false
	var t := now - _start
	var g := float(_env("GROUND", "8"))
	var j := g + float(_env("JUMPS", "12"))
	var a := j + float(_env("APPROACH", "8"))
	var s := a + float(_env("SHOOT", "10"))
	var ph := "ground" if t < g else ("jumps" if t < j else ("approach" if t < a else ("shoot" if t < s else "kill")))
	if ph != _phase:
		_phase = ph
		print("-- %s at %.1f s" % [ph, t])
		_act("sprint", false)
		_act("move_fwd", false)
	# the missiles: new ones, and the ones gone (burst, or shot down)
	var now_m := {}
	for m in get_nodes_in_group("er_missile"):
		var id: int = m.get_instance_id()
		now_m[id] = (m as Node3D).global_position
		if not _seen.has(id):
			_seen[id] = true
			_launched += 1
	var gone := 0
	for id in _alive_m:
		if not now_m.has(id):
			gone += 1
	_alive_m = now_m
	# you, kept alive: a drop in the frame a missile went is the missile's
	var hp := float(_p.get("_hp"))
	if hp < _hp0:
		if gone > 0:
			_took_missile += _hp0 - hp
		else:
			_took_gun += _hp0 - hp
		_p.set("_hp", _hp0)
	var floor_now: bool = _p.call("is_on_floor")
	if ph == "jumps" or ph == "shoot":
		# a jump each time you land, held to its top; DOUBLE=1 a second there
		if floor_now and not _jump_held:
			_act("jump", true)
			_jump_held = true
			_apex_done = false
		elif _jump_held and not floor_now and (_p.get("velocity") as Vector3).y < 0.5:
			_act("jump", false)
			_jump_held = false
			if _env("DOUBLE", "0") == "1" and not _apex_done:
				_apex_done = true
				_act("jump", true)
				_jump_held = true
	elif _jump_held:
		_act("jump", false)
		_jump_held = false
	if ph == "approach":
		var near := _nearest()
		if near != null:
			var d := near.global_position - _p.global_position
			_p.rotation.y = atan2(-d.x, -d.z)
			_act("move_fwd", true)
			_act("sprint", true)
	if ph == "shoot":
		var eye := _p.global_position + Vector3(0.0, 1.7, 0.0)
		for m in get_nodes_in_group("er_missile"):
			var id: int = m.get_instance_id()
			if _was_salvo.has(-id):
				continue
			var dm := (m as Node3D).global_position.distance_to(eye)
			if dm > float(_env("AT", "25")) or dm < 5.0:
				continue                  # (met in flight, AT m off you: out of its tube, short of you)
			_was_salvo[-id] = true
			_tries += 1
			var at := (m as Node3D).global_position
			var q := PhysicsRayQueryParameters3D.create(eye, at + (at - eye).normalized() * 2.0)
			q.collision_mask = 1 | (1 << 9)
			q.exclude = [(_p as CollisionObject3D).get_rid()]
			var hit := _p.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider != null and hit.collider.has_method("take_damage") and hit.collider.get_parent() == m:
				var ms: Script = load("res://scripts/main.gd")
				ms.set("_src", "rifle")
				hit.collider.take_damage(30.0, hit.position)
				ms.set("_src", "")
				_shot += 1
			else:
				print("   a missile not met: ray hit %s" % ("nothing" if hit.is_empty() else str(hit.collider)))
	if ph == "kill" and not _killing:
		_killing = true
		var ms: Script = load("res://scripts/main.gd")
		for b in _er:
			if is_instance_valid(b) and not bool(b.get("_dead")):
				ms.set("_src", "rifle")
				var hp0 := float(b.get("_hp"))
				var hits := 0
				while not bool(b.get("_dead")) and hits < 400:
					b.take_damage(40.0, (b as Node3D).global_position + Vector3(0.0, 1.2, 0.0))
					hits += 1
				ms.set("_src", "")
				print("  #%d killed: %.0f hp, %d rounds of 40" % [b.get_instance_id() % 1000, hp0, hits])
		_dead_at = t
	# salvos as they start
	for b in _er:
		if not is_instance_valid(b):
			continue
		var on := int(b.get("_er_salvo")) > 0
		var id: int = b.get_instance_id()
		if on and not bool(_was_salvo.get(id, false)):
			_salvos += 1
			print("   %.2f s #%d salvo, you %s, %.1f m off" % [t, id % 1000, "aloft %.2f s" % float(_p.get("_air_t")) if not floor_now else "on the ground", (b as Node3D).global_position.distance_to(_p.global_position)])
		_was_salvo[id] = on
	if t >= _next:
		_next += 1.0
		for b in _er:
			if not is_instance_valid(b):
				continue
			var bp := (b as Node3D).global_position
			print("%5.1f #%d hp %5.0f  %5.1f m off  %+5.1f up  %4.1f m/s  %s  lock %.2f  salvo %d  reload %.1f  %s" % [t, b.get_instance_id() % 1000,
				float(b.get("_hp")), Vector2(bp.x - _p.global_position.x, bp.z - _p.global_position.z).length(),
				bp.y - _p.global_position.y, (b.get("velocity") as Vector3).length(), "sees" if b.get("_can_see") else "blind",
				float(b.get("_er_lock")), int(b.get("_er_salvo")), float(b.get("_er_reload")), "DEAD" if b.get("_dead") else ""])
		print("      you %s  missiles launched %d, in the air %d, shot down %d of %d tried  took gun %.0f missiles %.0f" % [
			"aloft" if not floor_now else "ground", _launched, now_m.size(), _shot, _tries, _took_gun, _took_missile])
	if _dead_at >= 0.0 and t > _dead_at + 8.0:
		for b in _er:
			if is_instance_valid(b):
				var bp := (b as Node3D).global_position
				print("  #%d wreck at %s (%.1f over the floor under it)" % [b.get_instance_id() % 1000, bp, bp.y - float(b.call("_floor_below"))])
		print("ERILIM done: %d salvos, %d missiles, shot down %d of %d tried; took gun %.0f, missiles %.0f" % [_salvos, _launched, _shot, _tries, _took_gun, _took_missile])
		quit()
		return true
	if t > 120.0:
		quit()
		return true
	return false

func _nearest() -> Node3D:
	var best: Node3D = null
	for b in _er:
		if is_instance_valid(b) and not bool(b.get("_dead")) and (best == null or (b as Node3D).global_position.distance_to(_p.global_position) < best.global_position.distance_to(_p.global_position)):
			best = b
	return best
