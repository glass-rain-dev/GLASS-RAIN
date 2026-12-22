extends SceneTree
# THE RAIN in a fight (headless, or windowed for SHOTS).
#   LVL (default 18, his own ground: hospital.gd, three bars; anywhere else he has two), SECS, POD=1 to arrive by pod
#   DPS  damage a second poured into him while he is solid, as if you were hitting him
#   BAR=2 or 3  straight to that bar, by way of the break before it (BREAK=0: without it)
#   MODE  still (default), strafe (side to side on your own legs), run (round the plaza), hide (stood in a doorway), jump
#   AT=x,y,z  where you stand      ONLY=hurl,flood,...  only those of his attacks      VIGIL=1  he waits at the statue for you to come
#   SHOTS=what@s;...  a picture s seconds into it: an attack (its tell), "break", "felled", or "t" (the clock);
#      what.2@s the second time; out/rf_<what>_<s>.png. CAM=eye (default: yours, on him), you (on what you see
#      with your own view), or x,y,z (looking at him; x,y,z:tx,ty,tz at a place). FOV
#   PERF=1  (windowed, --resolution 1920x1080 --disable-vsync, nothing else running) uncapped: the GPU's and the whole
#      frame's time in each bar and break, and every frame over SLOW ms (default 50) with what he was at. HIFI=1/0
# You are kept alive; what each attack takes is tallied. Logs every change of
# state, every attack, what each did to you, how far it moved you, being held,
# his bars and breaks, his men, and on his own ground the hunks lying and the
# parts still standing.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _ms: Script
var _p: CharacterBody3D
var _b: Node
var _hos: Node
var _secs := 120.0
var _dps := 0.0
var _last_st := ""
var _last_atk := ""
var _atk_t := 0.0
var _prev_hp := 150.0
var _taken := {}
var _start := -1.0
var _solid_t := 0.0
var _seen_dead := false
var _frames := 0
var _slow := 0
var _worst := 0.0
var _last_ms := 0
var _men := 0
var _held := false
var _was := Vector3.ZERO
var _speed := 0.0
var _count := {}
var _shots: Array = []            # [what, which, s]
var _due := ""
var _wait := 0
var _began := {}                  # what -> when it last began
var _cam: Camera3D
var _mode := "still"
var _keys := {}
var _hits := {}                   # attack -> [times begun, times it hurt you]
var _skip := false
var _perf := {}                   # which part of the fight -> [frame times, the GPU's]

func _env(k: String, d := "") -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(_env("LVL", "18")))
	_ms.set("_stage", 24)
	_ms.set("_dbg_boss", "rain")
	_ms.set("_debug_run", true)
	if _env("POD") == "1":
		_ms.set("_pod_arriving", true)
	_secs = float(_env("SECS", "120"))
	_dps = float(_env("DPS", "0"))
	_mode = _env("MODE", "still")
	for s in _env("SHOTS").split(";", false):
		var a := s.split("@")
		var w := a[0].split(".")
		_shots.append([w[0], int(w[1]) if w.size() > 1 else 1, float(a[1])])
	if _env("PERF") == "1":
		load("res://scripts/sfx.gd").prewarm(self)       # (the title makes every sound before a run can begin: a frame that waits for one here is not the fight's)
		_warm_looks()                                    # (and every look his men can wear)
	else:
		_boot()

func _boot() -> void:
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

# (the game's own clock: with --fixed-fps 60 it runs a good deal faster than ours)
var _clock := 0.0
func _s() -> float:
	return _clock

func _process(d: float) -> bool:
	if _m == null:
		if load("res://scripts/sfx.gd").warmed():
			_boot()
		return false
	if _due == "":
		_clock += d
	var now := Time.get_ticks_msec()
	if _last_ms > 0 and _start >= 0.0 and _due == "":
		var dt := now - _last_ms
		_frames += 1
		if dt > 40:
			_slow += 1
		_worst = maxf(_worst, float(dt))
		if _env("PERF") == "1" and is_instance_valid(_b):
			var part := "bar %d%s" % [int(_b.get("_bar")) + 1, ", breaking" if str(_b.get("_st")) == "break" else ""]
			if not _perf.has(part):
				_perf[part] = [[], []]
			_perf[part][0].append(d * 1000.0)
			_perf[part][1].append(RenderingServer.viewport_get_measured_render_time_gpu(get_root().get_viewport_rid()))
			if dt > float(_env("SLOW", "50")):
				print("RF %6.2f  a frame of %d ms (%s, %s %s %.2f)" % [_s() - _start, dt, part, _b.get("_st"), _b.get("_atk"), float(_b.get("_t"))])
	_last_ms = now
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _b == null and _start < 0.0:      # (a freed boss reads as null too: once found, never look again, or the clock below is never reached)
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		if _b != null:
			_start = _s()
			if _env("PERF") == "1":
				Engine.max_fps = 0
				RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
			_hos = get_first_node_in_group("hospital")
			if _env("AT") != "":
				_p.global_position = _v3(_env("AT"))
			elif _mode == "hide" and _hos != null:
				for k in _hos.get("_way"):
					print("RF a way in: ", ((_hos.get("_way")[k][3] as Transform3D) * Vector3(0.0, 0.2, -3.0)).snapped(Vector3.ONE * 0.1))
				_hide()
			print("RF map %d: THE RAIN at %s, you at %s" % [int(_ms.get("_level")), str((_b as Node3D).global_position.snapped(Vector3.ONE * 0.1)), str(_p.global_position.snapped(Vector3.ONE * 0.1))])
			if not _shots.is_empty() and DisplayServer.get_name() != "headless":
				_cam = Camera3D.new()
				_cam.fov = float(_env("FOV", "64"))
				_m.add_child(_cam)
		return false
	var t := _s() - _start
	if _due != "":
		_wait += 1
		if _wait >= 2:
			if DisplayServer.get_name() != "headless":
				get_root().get_texture().get_image().save_png(OUT + "rf_%s.png" % _due)
			_due = ""
			_wait = 0
			if _cam != null:
				_cam.current = false
			_last_ms = Time.get_ticks_msec()
		return false
	_legs(t)
	# the player: kept alive, what he takes tallied by what was going on
	var hp := float(_p.get("_hp"))
	if hp < _prev_hp - 0.1:
		var what := str(_b.get("_atk")) if is_instance_valid(_b) else "?"
		var dmg := _prev_hp - hp
		if dmg < 6.2 or absf(dmg - 10.7) < 0.1:
			what = "his men"               # (their rounds and cuts)
		_taken[what] = float(_taken.get(what, 0.0)) + dmg
		if what != "his men":
			print("RF %6.2f  you took %.1f (%s, %s), going %.0f m/s at %s" % [t, dmg, what, str(_b.get("_st")) if is_instance_valid(_b) else "?", _p.velocity.length(), str(_p.global_position.snapped(Vector3.ONE * 0.1))])
	_p.set("_hp", 150.0)
	_prev_hp = 150.0
	var held: bool = _p.get("held_by") != null
	if held != _held:
		_held = held
		print("RF %6.2f  %s, at %s" % [t, "HELD by %s" % str((_p.get("held_by") as Node).get_script().resource_path.get_file()) if held else "let go", str(_p.global_position.snapped(Vector3.ONE * 0.1))])
	if _p.global_position.y < -2.0 or not _p.global_position.is_finite() or (_hos != null and not (_m.get("_play_rect") as Rect2).grow(1.0).has_point(Vector2(_p.global_position.x, _p.global_position.z))):
		print("RF %6.2f  WRONG: you are at %s" % [t, str(_p.global_position)])
	if not is_instance_valid(_b):
		if not _seen_dead:
			_seen_dead = true
			print("RF %6.2f  he is gone (freed)" % t)
		if t > _secs:
			_end(t)
			return true
		return false
	var st := str(_b.get("_st"))
	var bar := int(_b.get("_bar"))
	if st == "wait" and t > 0.4 and _env("VIGIL") != "1":
		_b.set("_roused", true)           # (no standing about at the statue)
	if _env("BAR") != "" and not _skip and st == "drift":
		_skip = true
		var to := int(_env("BAR")) - 1
		if _env("BREAK") == "0":
			_b.set("_bar", to)
			_b.set("_ph", 1)
			_b.call("_new_bar")
			_b.call("_fight_on")
			if _hos != null and to == 1:
				_b.call("_storm_to", 4)
				_hos.call("storm_on")
		else:
			_b.set("_bar", to - 1)
			if to == 2 and _hos != null:
				_b.set("_ph", 1)
				_b.call("_storm_to", 4)
				_hos.call("storm_on")
			_b.call("_break")
		st = str(_b.get("_st"))
	if _env("ONLY") != "" and st == "drift":
		for k in ["_flood_cd", "_claw_cd", "_point_cd"]:
			if _env("ONLY").contains(k.trim_prefix("_").trim_suffix("_cd")):
				_b.set(k, minf(float(_b.get(k)), 0.4))
		if float(_b.get("_next_atk")) <= 0.12 and float(_b.get("_hold_t")) > 0.0:
			for a in Array(_env("ONLY").split(",")):
				if randf() < 0.5 or a == Array(_env("ONLY").split(",")).back():
					if (a == "hurl" or a == "flood") and _hos != null and _hos.call("wrecks", (_b as Node3D).global_position).size() < (2 if a == "flood" else 1):
						a = "point"
						_b.set("_point", -1)
						if int(_hos.call("coming")) > 0:
							break
					_b.call("_begin", a)
					st = "tell"
					break
	var atk := str(_b.get("_atk"))
	var fresh := st != _last_st or (st == "tell" and atk != _last_atk)
	if fresh:
		var extra := ""
		if st == "tell":
			extra = " %s" % atk
			_hits[atk] = int(_hits.get(atk, 0)) + 1
			if atk == "hail":
				extra += " gaps %s" % str((_b.get("_gaps") as Array).map(func(g): return int((g as Vector3).distance_to(_p.global_position))))
		var ground := ""
		if _hos != null:
			ground = " | %d hunks, %d parts standing, %.0f%% down" % [_hos.call("wrecks", Vector3.ZERO).size(), _hos.call("standing"), 100.0 * float(_hos.call("ruin"))]
		print("RF %6.2f  %s -> %s%s | bar %d hp %.0f | %.1f m from you | drowned %d | solid %s%s" % [t, _last_st, st, extra, bar + 1,
			float(_b.get("_hp")), (_b as Node3D).global_position.distance_to(_p.global_position),
			get_nodes_in_group("drowned").filter(func(x): return not bool(x.get("_dead"))).size(), str(_b.get("_solid")), ground])
		_began[atk if st == "tell" else st] = t
		_count[atk if st == "tell" else st] = int(_count.get(atk if st == "tell" else st, 0)) + 1
		_last_st = st
		_last_atk = atk
	# (how far you are thrown about, whatever does it)
	_speed = maxf(_speed * 0.98, _p.velocity.length())
	# his men, each time more come up: how many, and what they are
	var men: Array = get_nodes_in_group("drowned").filter(func(x): return not bool(x.get("_dead")))
	if men.size() > _men:
		var kinds := {}
		for b in men:
			var k := "elite" if b.get("is_elite") == true else ("runner" if b.get("is_runner") == true else "rifle")
			kinds[k] = int(kinds.get(k, 0)) + 1
		print("RF %6.2f  his men up: %d alive %s, an elite's hp %s" % [t, men.size(), str(kinds),
			str(men.filter(func(x): return x.get("is_elite") == true).map(func(x): return int(float(x.get("_hp_max")))).slice(0, 1))])
	_men = men.size()
	# pour damage into him while he is there
	if _dps > 0.0 and bool(_b.get("_solid")):
		_solid_t += d
		var chest: Vector3 = _b.call("_chest_c")
		_b.call("take_damage", _dps * d, chest)
	for s: Array in _shots:
		var since: float = t if s[0] == "t" else (t - float(_began[s[0]]) if _began.has(s[0]) and int(_count[s[0]]) == int(s[1]) else -1.0)
		if since >= float(s[2]):
			_shots.erase(s)
			_due = "%s%s_%s" % [s[0], "" if s[1] == 1 else ".%d" % s[1], str(s[2])]
			_look()
			break
	if _due == "" and (t > _secs or (_shots.is_empty() and _env("SHOTS") != "" and _env("SECS") == "")):
		_end(t)
		return true
	return false

# As the title does behind its LOADING card (main.gd _warm_up).
func _warm_looks() -> void:
	var t0 := Time.get_ticks_msec()
	load("res://scripts/fx.gd").warm()
	var B = load("res://scripts/bot.gd")
	B._rig_textures()
	var S = load("res://scripts/soldier.gd")
	var w: Dictionary = B.warm_jobs()
	for j: Array in w["jobs"]:
		S.warm_look(j[1], Callable(j[0], "_build_weapon") if j[0] != null else Callable())
	for man: Node in w["men"]:
		man.free()
	var lods: int = S.warm_lods()
	while not S.warm_done(lods):
		OS.delay_msec(20)
	print("RF warmed %d looks in %d ms" % [(w["jobs"] as Array).size(), Time.get_ticks_msec() - t0])

func _look() -> void:
	if _cam == null:
		return
	var c := _env("CAM", "eye")
	if c == "you":
		return
	var at: Vector3 = (_b as Node3D).global_position + Vector3.UP * 1.6 if is_instance_valid(_b) else Vector3.ZERO
	if c == "eye":
		_cam.global_position = _p.global_position + Vector3.UP * 1.7
	else:
		var pr := c.split(":")
		_cam.global_position = _v3(pr[0])
		if pr.size() > 1:
			at = _v3(pr[1])
	if _cam.global_position.distance_to(at) > 0.1:
		_cam.look_at(at, Vector3.UP)
	_cam.current = true

# into the nearest way in that still stands
func _hide() -> void:
	var best := Vector3.INF
	for k in _hos.get("_way"):
		var at := (_hos.get("_way")[k][3] as Transform3D) * Vector3(0.0, 0.1, -3.0)
		if _hos.call("stands", _hos.call("way_at", at)) and at.distance_to(_p.global_position) < best.distance_to(_p.global_position):
			best = at
	if best != Vector3.INF:
		_p.global_position = best

func _press(a: String, on: bool) -> void:
	if bool(_keys.get(a, false)) == on:
		return
	_keys[a] = on
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)

func _legs(t: float) -> void:
	if is_instance_valid(_b):
		var to := (_b as Node3D).global_position - _p.global_position
		_p.rotation.y = atan2(-to.x, -to.z)
	match _mode:
		"strafe":
			var left := fmod(t, 3.0) < 1.5
			_press("move_left", left)
			_press("move_right", not left)
		"run":
			# round the plaza, always on
			var a := t * 0.55
			var to := Vector3(cos(a) * 20.0, 0.0, sin(a) * 17.0) - _p.global_position
			_p.rotation.y = atan2(-to.x, -to.z)
			_press("move_fwd", true)
			_press("sprint", true)
		"hide":
			if int(_hos.call("way_at", _p.global_position)) < 0 and _p.is_on_floor() and _p.get("held_by") == null:
				_hide()
		"jump":
			_press("jump", fmod(t, 0.9) < 0.1)

func _end(t: float) -> void:
	print("RF done at %.0f s: begun %s; taken by attack %s; solid for %.1f s; frames %d, %d over 40 ms, worst %.0f ms; main boss_alive %s cleared %s" % [t,
		str(_hits), str(_taken), _solid_t, _frames, _slow, _worst, str(_m.get("_boss_alive")), str(_m.get("_cleared"))])
	for part: String in _perf:
		var line := "RF PERF %-16s" % part
		for k in 2:
			var a: Array = _perf[part][k]
			a.sort()
			var sum := 0.0
			for x: float in a:
				sum += x
			line += "  %s mean %.1f p95 %.1f p99 %.1f worst %.0f" % [["frame", "gpu"][k], sum / a.size(), a[int(a.size() * 0.95)], a[int(a.size() * 0.99)], a[-1]]
		print(line + "  (%d frames)" % _perf[part][0].size())
	quit()
