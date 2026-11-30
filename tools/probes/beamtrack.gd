extends SceneTree
# The Behemoth's beam running you down (headless). Boots it over the Rooftops
# (env LVL, default 2), puts it in its LAST STAND (the only life that fires the
# beam) with every other weapon of its held and its drones removed, lifts it
# and you onto a flat deck high over the roofs (nothing in the way), and has it
# fire on you over and over while you: CASES (default still,walk,sprint,loop)
#   still   stand where you are
#   walk    walk a circle (radius 6 m), from the moment it starts to charge
#   sprint  sprint straight, square across the line from where it lights to you
#   loop    sprint a circle (radius LOOP_R, default 10 m)
#   late    stand through the charge, and only sprint off (as sprint) once it fires
#   under   stand still under a 30 m slab of roof 2.6 m over you (expect nothing:
#           the burning point on the slab over you does not reach you)
# REPS of each (default 2). You can't die (health reset every tick, the loss
# logged). Prints per beam: damage taken, ticks of it, seconds within reach,
# the nearest the burning point came, your mean speed; at the end the mean a
# beam by case, and the physics step's time with the beam burning against idle.
var _t0 := 0
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _b: Node
var _held := {}
var _cases: PackedStringArray
var _reps := 2
var _loop_r := 10.0
var _ci := 0
var _rep := 0
var _phase := "boot"
var _pt := 0.0
var _dir := Vector3.FORWARD
var _ang := 0.0
var _taken := 0.0
var _hits := 0
var _near := 0.0
var _min_d := 999.0
var _min_h := 0.0
var _spd := 0.0
var _spd_n := 0
var _tally := {}
var _slab: StaticBody3D
var _shot := 0
var _cam: Camera3D
var _cost := {"idle": [0.0, 0], "fire": [0.0, 0]}   # the physics step's time, ms, summed and counted
const DECK_Y := 40.0

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 2)
	_ms.set("_stage", 14)
	_ms.set("_dbg_boss", "behemoth")
	_ms.set("_debug_run", true)
	_ms.set("_owned", {"pistol": true})
	_ms.set("_upgrades", {})
	_cases = (OS.get_environment("CASES") if OS.get_environment("CASES") != "" else "still,walk,sprint,loop").split(",")
	_reps = int(OS.get_environment("REPS")) if OS.get_environment("REPS") != "" else 2
	_loop_r = float(OS.get_environment("LOOP_R")) if OS.get_environment("LOOP_R") != "" else 10.0
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _hold(action: String, on: bool) -> void:
	if bool(_held.get(action, false)) == on:
		return
	_held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	ev.strength = 1.0 if on else 0.0
	Input.parse_input_event(ev)

func _release() -> void:
	for a in ["move_fwd", "move_back", "move_left", "move_right", "sprint"]:
		_hold(a, false)

func _head(d: Vector3) -> void:
	_p.rotation.y = atan2(-d.x, -d.z)

func _physics_process(delta: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _s() < 6.0:
		return false
	if _b == null:
		for c in _m.get_children():
			if c.get("is_boss") != null and str(c.get_script().resource_path).ends_with("behemoth.gd"):
				_b = c
		if _b == null:
			print("BEAM no behemoth")
			quit()
			return true
		# its last stand, raised with you over the roofs onto a flat deck
		_b.set("_stage", 2)
		_b.set("_hp", float(_b.get("LIFE_HP")[2]))
		_b.set("_state", "fight")
		var lift := DECK_Y - (_p.global_position.y)
		_b.set("_anchor", (_b.get("_anchor") as Vector3) + Vector3(0.0, lift, 0.0))
		_b.set("_center", (_b.get("_center") as Vector3) + Vector3(0.0, lift, 0.0))
		(_b as Node3D).global_position += Vector3(0.0, lift, 0.0)
		var deck := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(500.0, 1.0, 500.0)
		cs.shape = bs
		deck.add_child(cs)
		_m.add_child(deck)
		deck.global_position = Vector3(0.0, DECK_Y - 0.5, 0.0)
		if OS.get_environment("SHOT") != "":
			var dm := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(500.0, 500.0)
			var dmat := StandardMaterial3D.new()
			dmat.albedo_color = Color(0.22, 0.21, 0.2)
			pm.material = dmat
			dm.mesh = pm
			_m.add_child(dm)
			dm.global_position = Vector3(0.0, DECK_Y, 0.0)
		print("BEAM on (map %d; chase %.1f m/s from %.1f at %.1f m/s2, from %.1f m off you, %.1f s; walk %.2f, sprint %.2f)" % [
			int(_ms.get("_level")), float(_b.get("BEAM_CHASE")), float(_b.get("BEAM_CHASE0")), float(_b.get("BEAM_ACCEL")),
			float(_b.get("BEAM_START")), float(_b.get("BEAM_FIRE")), float(_p.get("MOVE_SPEED")), float(_p.get("SPRINT_SPEED"))])
		_phase = "setup"
	# everything else it has, held; its drones gone
	_b.set("_volley_t", 99.0)
	_b.set("_drone_t", 99.0)
	_b.set("_debris_t", 99.0)
	_b.set("_run_t", 99.0)
	for tu: Dictionary in _b.get("_turrets"):
		tu["cd"] = 99.0
		tu["left"] = 0
	for g in get_nodes_in_group("bots"):
		if g != _b:
			g.queue_free()
	# you: unkillable, the loss logged
	var hp := float(_p.get("_hp"))
	var lost := maxf(0.0, 150.0 - hp)
	_p.set("_hp", 150.0)
	var bm := str(_b.get("_beam"))
	var case := _cases[_ci]
	_pt += delta
	_photo(bm)
	# what the physics step costs with the beam burning, against with it idle
	var ph := "fire" if bm == "fire" else ("idle" if bm == "idle" and _phase == "settle" else "")
	if ph != "":
		(_cost[ph] as Array)[0] = float(_cost[ph][0]) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		(_cost[ph] as Array)[1] = int(_cost[ph][1]) + 1
	match _phase:
		"setup":
			_release()
			_p.global_position = Vector3(0.0, DECK_Y + 0.05, 0.0)
			_p.velocity = Vector3.ZERO
			_b.set("_beam_t", 99.0)
			_phase = "settle"
			_pt = 0.0
			# under: a slab of roof 2.6 m over you, 30 m square (low enough that
			# the old beam's height test alone would have burnt you through it)
			if case == "under" and _slab == null:
				_slab = StaticBody3D.new()
				var ss := CollisionShape3D.new()
				var sb := BoxShape3D.new()
				sb.size = Vector3(30.0, 0.4, 30.0)
				ss.shape = sb
				_slab.add_child(ss)
				_m.add_child(_slab)
				_slab.global_position = Vector3(0.0, DECK_Y + 2.8, 0.0)
			elif case != "under" and _slab != null:
				_slab.queue_free()
				_slab = null
		"settle":
			if _pt > 1.2 and bm == "idle":
				_b.set("_beam_t", 0.0)
				_phase = "wait"
				_taken = 0.0
				_hits = 0
				_near = 0.0
				_min_d = 999.0
				_spd = 0.0
				_spd_n = 0
		"wait", "charge", "fire":
			if _phase == "wait" and bm == "charge":
				_phase = "charge"
				var off := _b.get("_beam_off") as Vector3
				var across := Vector3.UP.cross(off.normalized())
				_dir = across if randf() < 0.5 else -across
				_ang = 0.0
			if _phase == "charge" and bm == "fire":
				_phase = "fire"
			if _phase == "fire":
				_taken += lost
				if lost > 0.0:
					_hits += 1
				var at := _b.get("_beam_at") as Vector3
				var d := Vector2(at.x - _p.global_position.x, at.z - _p.global_position.z).length()
				if d < _min_d:
					_min_d = d
					_min_h = at.y - _p.global_position.y
				if d < float(_b.get("BEAM_HALF")):
					_near += delta
				_spd += Vector2(_p.velocity.x, _p.velocity.z).length()
				_spd_n += 1
				if bm == "idle":
					_report(case)
					_rep += 1
					if _rep >= _reps:
						_rep = 0
						_ci += 1
					if _ci >= _cases.size():
						_summary()
						quit()
						return true
					_phase = "setup"
					return false
			if _phase != "wait":
				_move(case, delta)
	if _s() > 40.0 + 14.0 * float(_cases.size() * _reps):
		print("BEAM timed out in %s (%s, beam %s)" % [case, _phase, bm])
		quit()
		return true
	return false

func _move(case: String, delta: float) -> void:
	match case:
		"still", "under":
			_release()
		"walk":
			_ang += 9.072 / 6.0 * delta
			_head(_dir.rotated(Vector3.UP, _ang))
			_hold("move_fwd", true)
		"sprint":
			_head(_dir)
			_hold("sprint", true)
			_hold("move_fwd", true)
		"loop":
			_ang += 16.416 / _loop_r * delta
			_head(_dir.rotated(Vector3.UP, _ang))
			_hold("sprint", true)
			_hold("move_fwd", true)
		"late":
			if str(_b.get("_beam")) != "fire":
				_release()
				return
			_head(_dir)
			_hold("sprint", true)
			_hold("move_fwd", true)

# SHOT=1 (windowed, --resolution 1280x720): a photo 1.8 s into the first beam
# that fires, from behind and above you, of the beam, its disc and its wake,
# to out/beamtrack.png
func _photo(bm: String) -> void:
	if OS.get_environment("SHOT") == "" or _shot >= 99:
		return
	if _shot == 0 and bm == "fire" and float(_b.get("_beam_k")) > 1.8:
		_cam = Camera3D.new()
		_m.add_child(_cam)
		var p := _p.global_position
		var side := Vector3.UP.cross(_dir)
		_cam.global_position = p - _dir * 12.0 + side * 13.0 + Vector3(0.0, 15.0, 0.0)
		_cam.look_at(p - _dir * 6.0, Vector3.UP)
		_cam.current = true
		_shot = 1
	elif _shot > 0:
		_shot += 1
		if _shot == 4:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/beamtrack.png")
			print("BEAM photo: tools/probes/out/beamtrack.png")
			_shot = 99

func _report(case: String) -> void:
	var line := "BEAM %-6s took %5.1f (%2d ticks), %.2f s within reach, nearest %.1f m (%.1f m over your feet), mean speed %.1f m/s" % [
		case, _taken, _hits, _near, _min_d, _min_h, _spd / maxf(float(_spd_n), 1.0)]
	print(line)
	if not _tally.has(case):
		_tally[case] = []
	(_tally[case] as Array).append(_taken)

func _summary() -> void:
	for c in _tally:
		var a: Array = _tally[c]
		var s := 0.0
		for v in a:
			s += float(v)
		print("BEAM mean %-6s %.1f a beam over %d" % [c, s / float(a.size()), a.size()])
	for ph in _cost:
		print("BEAM physics step %s: %.2f ms (over %d steps)" % [ph, float(_cost[ph][0]) / maxf(float(_cost[ph][1]), 1.0), int(_cost[ph][1])])
