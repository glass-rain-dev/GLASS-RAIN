extends SceneTree
# The story played as a player plays it (headless, real time): an autopilot goes
# from the pod's shop (it takes a pick at a rack with E held, trades through the
# menu when the slots are full, works the hatch) down to the map, out of the
# hatch, along the navmesh to whoever is left, aims at what it can see and fires
# the real guns through the real keys (reloads, swaps, melee, jumps, C4,
# medkits, the flashlight), reads the scenes with ENTER, walks back into the pod
# and goes on.
#   FROM (default 1) the wave it starts at, with that many picks already made at
#   random; WAVES (default 1) how many to play; past 25 it goes on through the
#   ending and the void to the title. SEED. TITLE=1 starts from the title
#   (its warm-up made), by STORY MODE from wave 1. MAP / TYPHOON=1 force the
#   first map. PICKS=key,... instead of random ones; GUNS=smg,lmg. DIE=1 nothing keeps it alive (a death, the card,
#   the title; REMATCH=1 with it takes the rematch a boss's death screen offers). QUIT=s quits through the pause menu that far into a fight.
#   HELP (default 45) seconds into a fight after which what it aims at also
#   takes 2.5% of its health every half second, so a wave ends in about a
#   minute; LIMIT (default 150) a wave not over by then is called stuck.
#   HITCH=s prints each frame longer than that. SPLIT=1 prints every 10 s of a
#   fight where the frame went, script by script (perfsplit.gd).
# It prints a line a wave (RUN), and whatever looks wrong (WRONG): the count on
# the HUD against who is really alive, anyone out of the world or flung over it,
# a wave whose count stands still with who is left and where, the autopilot
# itself wedged or fallen, a pod that can't be reached or entered, nodes left
# over between maps. Script errors come out on their own: grep ERROR.
# Run it with APPDATA pointed somewhere else, or it writes to the player's own
# BEST RUNS and RUN HISTORY: the user:// folder is taken from it.
# ACT=2 plays ACT II (it presses C whenever it can, and says how often that was).
var M: Script
var _rng := RandomNumberGenerator.new()
var _from := 1
var _waves := 1
var _done := 0
var _scene_id := 0
var _t := 0.0            # seconds in this scene
var _all := 0.0
var _f := 0
var _p: CharacterBody3D
var _cam: Camera3D
var _path := PackedVector3Array()
var _path_t := 0.0
var _path_i := 0
var _fight := -1.0       # seconds since the hatch let us out
var _alive0 := 0
var _last_n := -1
var _last_n_t := 0.0
var _check_t := 0.0
var _mis := 0
var _stuck_t := 0.0
var _stuck_from := Vector3.ZERO
var _wedged := 0
var _falls := 0
var _saves := 0
var _said := {}
var _strafe := 1.0
var _strafe_t := 0.0
var _swap_t := 8.0
var _c4_t := 12.0
var _held_c4 := 0.0
var _pick := {}
var _pick_t := 0.0
var _help_t := 0.0
var _unstick := 0.0
var _pod_t := 0.0
var _worst := 0.0
var _slow := 0
var _frames := 0
var _hunt: Node3D
var _hunt_t := 0.0
var _see := false
var _cleared_t := -1.0
var _quit := -1.0
var _title_up := -1.0
var _boot := 0
var _nodes0 := 0
var _paused_t := 0.0
var _seen_types := {}
var _rem_uses := 0       # ACT II: REMEMBRANCE's this wave, and the thirds of a kill that came in
var _rem_got := 0
var _rem_was := 0
func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d
func _say(s: String) -> void:
	print("%7.1f  w%-2d m%-2d  %s" % [_all, int(M.get("_stage")) + 1, int(M.get("_level")), s])
func _wrong(key: String, s: String) -> void:
	var n := int(_said.get(key, 0)) + 1
	_said[key] = n
	if n <= 3:
		_say("WRONG %s" % s)
func _init() -> void:
	_boot = Time.get_ticks_msec()
	M = load("res://scripts/main.gd")
	var sd := int(_env("SEED", 1.0))
	seed(sd)
	_rng.seed = sd
	_from = int(_env("FROM", 1.0))
	_waves = int(_env("WAVES", 1.0))
	_quit = _env("QUIT", -1.0)
	if OS.get_environment("TITLE") != "":
		M.set("_level", -1)
	else:
		_begin()
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
# A run at wave _from, as one would stand there.
func _begin() -> void:
	var st := _from - 1
	M.set("_dbg_boss", "auto"); M.set("_debug_run", false); M.set("_story", true)
	M.set("_stage", st); M.set("_intro_shop", true); M.set("_first_landing", true)
	M.set("_storm", mini(4, st / 5)); M.set("_briefed", st > 0)
	var owned := {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": false}
	var guns := ["smg", "rifle", "shotgun", "lmg", "launcher", "atrifle"]
	if OS.get_environment("GUNS") != "":
		for g in OS.get_environment("GUNS").split(","):
			owned[g] = true
	elif st > 0:
		for i in mini(st, 2):
			owned[guns.pop_at(_rng.randi() % guns.size())] = true
	M.set("_owned", owned)
	var ups := {}
	if OS.get_environment("PICKS") != "":
		for k in OS.get_environment("PICKS").split(","):
			ups[k] = true
	else:
		var sus: Array = M.get("SUSPENDED_PERKS")
		var perks: Array = (M.get("PRICE_UPGRADE") as Dictionary).keys().filter(func(k: String) -> bool: return not k in sus)
		var w1: Dictionary = M.get("WEAPON_UPGRADE")
		var w2: Dictionary = M.get("WEAPON_UPGRADE_2")
		for i in maxi(0, st - 2):
			var opts := []
			var held := perks.filter(func(k: String) -> bool: return ups.has(k))
			for k: String in perks:
				if not ups.has(k):
					if held.size() < 6: opts.append(k)
				elif not ups.has(k + "_2"): opts.append(k + "_2")
				elif not ups.has(k + "_3"): opts.append(k + "_3")
			for g: String in w1:
				if (g == "c4" or owned.get(g, false)) and not ups.has(w1[g]["key"]): opts.append(w1[g]["key"])
			for g: String in w2:
				if (g == "c4" or owned.get(g, false)) and ups.has(w2[g]["needs"]) and not ups.has(w2[g]["key"]): opts.append(w2[g]["key"])
			if not opts.is_empty():
				ups[opts[_rng.randi() % opts.size()]] = true
	M.set("_upgrades", ups)
	var had := {false: [], true: []}
	for w in range(1, _from):
		if w % 5 != 0:
			var g: bool = w > 15
			var left: Array = (M.get("MAPS") as Array).filter(func(x: int) -> bool: return not x in had[g] and x != int(_env("MAP", -9.0)))
			if not left.is_empty():
				had[g].append(left[_rng.randi() % left.size()])
	M.set("_played", had)
	M.set("_saved_hp", M.call("player_max_hp")); M.set("_saved_kits", mini(3, st)); M.set("_saved_ammo", {})
	if OS.get_environment("MAP") != "":
		OS.set_environment("MAP_FORCE", OS.get_environment("MAP"))
	load("res://scripts/runstats.gd").call("begin", false)
	M.set("_level", 3)
	print("RUN from wave %d, guns %s, picks %s" % [_from, owned.keys().filter(func(k: String) -> bool: return owned[k]), ups.keys()])
func _key(code: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code; e.physical_keycode = code; e.pressed = down
		Input.parse_input_event(e)
func _release() -> void:
	for a in ["move_fwd", "move_back", "move_left", "move_right", "fire", "aim", "sprint", "interact", "jump", "melee", "crouch", "c4"]:
		if InputMap.has_action(a):
			Input.action_release(a)
func _tap(a: String) -> void:
	Input.action_press(a)
	create_timer(0.05).timeout.connect(func() -> void: Input.action_release(a))
func _face(at: Vector3, d: float, rate := 14.0) -> float:
	var to := at - _cam.global_position
	var yaw := atan2(-to.x, -to.z)
	var pit := atan2(to.y, Vector2(to.x, to.z).length())
	_p.rotation.y = lerp_angle(_p.rotation.y, yaw, 1.0 - exp(-rate * d))
	_cam.rotation.x = clampf(lerp_angle(_cam.rotation.x, pit, 1.0 - exp(-rate * d)), -1.4, 1.4)
	return (-_cam.global_transform.basis.z).angle_to(to)
func _steer(dir: Vector3) -> void:
	var l := _p.global_transform.basis.inverse() * dir
	for k in [["move_right", l.x], ["move_left", -l.x], ["move_back", l.z], ["move_fwd", -l.z]]:
		if float(k[1]) > 0.08:
			Input.action_press(k[0], clampf(float(k[1]), 0.0, 1.0))
		else:
			Input.action_release(k[0])
func _bots() -> Array:
	return get_nodes_in_group("bots").filter(func(b: Node) -> bool: return is_instance_valid(b) and not b.is_queued_for_deletion() and b.get("_dead") != true)
func _kind(b: Node) -> String:
	if b.has_method("stat_name"):
		return str(b.call("stat_name"))
	return (b.get_script() as Script).resource_path.get_file()
func _aim_at(b: Node3D) -> Vector3:
	var s = b.get("_scale")
	return b.global_position + Vector3.UP * ((1.25 if b.get("is_gargoyle") == true else 1.15) * (float(s) if s is float else 1.4))
func _sees(b: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_cam.global_position, _aim_at(b), 1 | (1 << 9))
	q.exclude = [_p.get_rid()]
	var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return h.is_empty() or h.collider == b or (h.collider as Node).is_in_group("bots") or (h.collider as Node).is_in_group("bot_part")
func _where(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]
func _navgap(from: Vector3, to: Vector3) -> float:
	var map := _p.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	return path[path.size() - 1].distance_to(to) if not path.is_empty() else INF
# Along the navmesh to `goal`; true once within `near`.
func _go(goal: Vector3, d: float, near: float, look := true) -> bool:
	var pos := _p.global_position
	if Vector2(goal.x - pos.x, goal.z - pos.z).length() < near and absf(goal.y - pos.y) < 3.0:
		_steer(Vector3.ZERO)
		return true
	_path_t -= d
	if _path_t <= 0.0 or _path_i >= _path.size():
		_path_t = 0.7
		_path = NavigationServer3D.map_get_path(_p.get_world_3d().navigation_map, pos, goal, true)
		_path_i = 1
	while _path_i < _path.size() and Vector2(_path[_path_i].x - pos.x, _path[_path_i].z - pos.z).length() < 0.8 and absf(_path[_path_i].y - pos.y) < 2.2:
		_path_i += 1
	var next: Vector3 = _path[_path_i] if _path_i < _path.size() else goal
	var dir := next - pos
	dir.y = 0.0
	dir = dir.normalized()
	if look:
		_face(pos + dir * 6.0 + Vector3.UP * 1.5, d, 9.0)
	if _unstick > 0.0:
		_unstick -= d
		dir = dir.rotated(Vector3.UP, 1.3 * _strafe)
		if _f % 40 == 0:
			_tap("jump")
	_steer(dir)
	# wedged? (it means to move and does not)
	_stuck_t += d
	if _stuck_t > 2.5:
		if pos.distance_to(_stuck_from) < 0.7:
			_wedged += 1
			_unstick = 0.8
			_strafe = -_strafe
			if _wedged % 4 == 0:
				_wrong("wedge%s" % str(Vector3i(pos / 3.0)), "the player wedged at %s going to %s (next corner %s, %d corners, floor %s, wall %s)" % [_where(pos), _where(goal), _where(next), _path.size(), _p.is_on_floor(), _p.is_on_wall()])
			if _wedged % 8 == 0 and not _path.is_empty():
				_p.global_position = _path[mini(_path_i + 1, _path.size() - 1)] + Vector3.UP * 0.5
		else:
			_wedged = 0
		_stuck_t = 0.0
		_stuck_from = pos
	return false
func _new_scene() -> void:
	_release()
	_t = 0.0; _fight = -1.0; _last_n = -1; _last_n_t = 0.0; _mis = 0; _path = PackedVector3Array(); _path_i = 0
	_pick = {}; _pick_t = 0.0; _pod_t = 0.0; _hunt = null; _cleared_t = -1.0; _wedged = 0; _falls = 0; _saves = 0
	_worst = 0.0; _slow = 0; _frames = 0; _paused_t = 0.0; _seen_types = {}; _p = null
	_said = {}
	var lv := int(M.get("_level"))
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("%7.1f  LEVEL %d (stage %d%s)  nodes %d, orphans %d, objects %d, memory %d MB" % [_all, lv, int(M.get("_stage")), ", typhoon" if M.get("_typhoon") else "",
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), orphans, int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
var _sp = null       # SPLIT=1: where the frame goes, every 10 s of a fight (perfsplit.gd)
func _process(d: float) -> bool:
	if _env("SPLIT", 0) == 0.0:
		return _play(d)
	if _sp == null:
		_sp = load("res://tools/probes/perfsplit.gd").Split.new(self)
	_sp.frame(d)
	if _sp.secs() > 10.0:
		var line: String = _sp.say()
		if M != null and int(M.get("_level")) not in [-1, 3] and _t > 12.0:
			_say("split, %d men: %s" % [_bots().size(), line])
	var t0 := Time.get_ticks_usec()
	var over := _play(d)
	_sp.own += Time.get_ticks_usec() - t0
	return over

func _play(d: float) -> bool:
	_f += 1
	_all = float(Time.get_ticks_msec() - _boot) / 1000.0
	if current_scene == null:
		return false
	if current_scene.get_instance_id() != _scene_id:
		_scene_id = current_scene.get_instance_id()
		_new_scene()
		return false
	_t += d
	_frames += 1
	if _t > 6.0:
		_worst = maxf(_worst, d)
		if d > 0.05: _slow += 1
		if d > _env("HITCH", 9.0):
			_say("hitch %d ms: %d of them, process %.0f physics %.0f, nodes %d, reserve %d, draws %d" % [int(d * 1000.0), get_nodes_in_group("bots").size(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), (current_scene.get("_reserve") as Array).size(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	var lv := int(M.get("_level"))
	if lv == -1:
		return _at_title(d)
	# a scene up: read it
	var cut := false
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd"):
			cut = true
	if cut:
		_release()
		if _f % 12 == 0:
			_key(KEY_ENTER)
		_last_n_t = 0.0
		_paused_t = 0.0
		return false
	var offer: Array = current_scene.get("_offer") if current_scene.get("_offer") != null else []
	if not offer.is_empty():       # (a boss did it: the death screen's rematch, taken once with REMATCH=1, else left)
		if not _said.has("offer") and not (offer[0] as Button).disabled:
			_said["offer"] = 1
			_say("offered %s" % (offer[0] as Button).text)
			if OS.get_environment("REMATCH") == "1":
				_said.erase("dead"); _done = 0
				(offer[0] as Button).pressed.emit()
			else:
				(offer[1] as Button).pressed.emit()
		return false
	if paused and current_scene.get("_swap_menu") == null:
		_paused_t += d
		if _paused_t > 6.0:
			_wrong("paused", "the game is still paused with no scene, menu or trade up")
			paused = false
	_p = get_first_node_in_group("player") as CharacterBody3D
	if _p == null:
		if _t > 10.0: _wrong("noplayer", "no player")
		return _all > 900.0
	_cam = _p.get("_cam")
	if lv == 3:
		return _in_shop(d)
	if lv == 11:
		if _t > 1.0: _steer(Vector3.FORWARD)
		if _t > 45.0:
			_wrong("void", "still in the void after 45 s"); return true
		return false
	return _in_map(d)
func _at_title(_d: float) -> bool:
	if _done > 0 or _quit == 0.0 or _said.has("dead"):
		if _t > 1.5:
			_say("back at the title: act_two %s" % str(load("res://scripts/settings.gd").get("act_two")))
			return true
		return false
	if current_scene.get("_menu_loading") != null and is_instance_valid(current_scene.get("_menu_loading")):
		return false
	_title_up += _d
	if _title_up > 1.0 and _title_up < 900.0:
		_title_up = 1000.0
		_say("the title is up; STORY MODE")
		if OS.get_environment("MAP") != "":
			OS.set_environment("MAP_FORCE", OS.get_environment("MAP"))
		if _from > 1:
			_begin()
			current_scene.call("_enter_shop")
		else:
			current_scene.call("_begin_run")
	return false
func _in_shop(d: float) -> bool:
	var pod = current_scene.get("_pod_node")
	if pod == null or not is_instance_valid(pod):
		return false
	var menu = current_scene.get("_swap_menu")
	if menu != null and is_instance_valid(menu):
		if not menu.get("_done") and _f % 30 == 0:
			var slots: Array = menu.get("_slots")
			var ok := range(slots.size()).filter(func(i: int) -> bool: return not (slots[i] as Dictionary).get("locked", false))
			var i: int = ok[_rng.randi() % ok.size()]
			_say("trade: %s goes" % slots[i]["key"])
			menu.call("_land", i)
		return false
	if int(pod.get("state")) != 4:
		_release()
		if _t > 40.0: _wrong("podstate", "the pod in orbit is in state %d after 40 s" % int(pod.get("state")))
		return false
	if _t < 1.6:
		return false
	var yaw: float = pod.global_transform.basis.get_euler().y
	if not M.get("_shop_picked"):
		if _pick.is_empty():
			var peds: Array = (current_scene.get("_pedestals") as Array).duplicate()
			if peds.size() != 6: _wrong("racks", "%d racks" % peds.size())
			# a gun first while a slot is free
			var guns := peds.filter(func(q: Dictionary) -> bool: return q["kind"] == "weapon")
			_pick = guns[0] if not guns.is_empty() and int(M.call("guns_carried")) < 2 else peds[_rng.randi() % peds.size()]
			if _pick["kind"] == "medkit" and int(_p.get("_medkits")) >= int(M.call("kit_cap")): _pick = peds[0]
			_say("picks %s %s (%s)" % [_pick["kind"], _pick["key"], str(_pick["name"]).get_slice("\n", 0)])
		var at: Vector3 = _pick["pos"]
		var to: Vector3 = at - _p.global_position
		to.y = 0.0
		_pick_t += d
		if to.length() > 0.45:
			_face(at + Vector3.UP * 1.6, d)
			_steer(to.normalized() * 0.5)
			if _pick_t > 6.0:
				_wrong("rack", "could not walk to the rack at %s from %s" % [_where(pod.to_local(at)), _where(pod.to_local(_p.global_position))])
				_p.global_position = at
			return false
		_steer(Vector3.ZERO)
		Input.action_press("interact")
		if _pick_t > 10.0:
			_wrong("take", "holding E takes nothing: %s (prompt: %s)" % [str(_pick["key"]), str(current_scene.get("_shop_prompt").get("text"))])
			M.set("_shop_picked", true)
		return false
	# chosen: to the hatch
	var h: Vector3 = pod.to_global(Vector3(0.0, 0.35, -2.75))
	var toh: Vector3 = h - _p.global_position
	toh.y = 0.0
	if _pick_t < 100.0:
		_pick_t = 100.0
		Input.action_release("interact")
	_pick_t += d
	if toh.length() > 0.5:
		_steer(toh.normalized() * 0.5)
		if _pick_t > 108.0:
			_wrong("hatch", "could not walk to the hatch from %s" % _where(pod.to_local(_p.global_position))); _p.global_position = h
		return false
	_steer(Vector3.ZERO)
	_p.rotation.y = yaw
	if _pick_t > 101.0 and _f % 20 == 0:
		_tap("interact")
	if _pick_t > 125.0:
		_wrong("deploy", "the hatch does not work: %s" % str(current_scene.get("_shop_prompt").get("text")))
		return true
	return false
func _in_map(d: float) -> bool:
	var pod = current_scene.get("_pod_node")
	if pod != null and not is_instance_valid(pod): pod = null
	_check(d)
	if _p.get("_dying"):
		_release()
		if not _said.has("dead"):
			_said["dead"] = 1
			_say("DIED")
		if _t > 400.0: return true
		_done += 1 if _done == 0 else 0
		return false
	if _p.get("puppet"):
		_release()
		if _f % 60 == 0: _key(KEY_W)
		return false
	if OS.get_environment("DIE") == "" and float(_p.get("_hp")) < 45.0:
		_p.set("_hp", float(_p.get("_hp_max"))); _saves += 1; _p.call("_update_hp")
	if current_scene.get("_ending"):
		_steer(Vector3.ZERO); Input.action_release("fire")
		return false
	# out of the hatch
	if _fight < 0.0:
		if pod == null:
			if _t > 3.0: _wrong("nopod", "arrived with no pod"); _fight = 0.0
			return false
		if int(pod.get("state")) == 6 and float(pod.get("_door")) > 0.95:
			var out: Vector3 = pod.to_global(Vector3(0.0, 0.3, -8.6))
			_face(out + Vector3.UP * 1.6, d)
			var l: Vector3 = pod.to_local(_p.global_position)
			_pod_t += d
			_steer((pod.global_transform.basis * Vector3(-l.x * 0.6, 0.0, -1.0)).normalized())
			if l.z < -6.8 or _pod_t > 7.0:
				if _pod_t > 7.0: _wrong("podexit", "could not walk out of the pod: at pod-local %s" % _where(l))
				_fight = 0.0
				_alive0 = _bots().size()
				var kinds := {}
				for b in _bots(): kinds[_kind(b)] = int(kinds.get(_kind(b), 0)) + 1
				_say("RUN %s%s: %d on the field, %d in reserve, %d capped, %s  (up in %.1f s)" % [current_scene.call("_map_title"), "", _alive0, (current_scene.get("_reserve") as Array).size(), (current_scene.get("_capped") as Array).size(), str(kinds), _t])
		elif _t > 25.0:
			_wrong("podopen", "the pod never opened: state %d, door %.2f" % [int(pod.get("state")), float(pod.get("_door"))]); _fight = 0.0
		return false
	_fight += d
	if _quit > 0.0 and _fight > _quit:
		_say("quits through the pause menu")
		_quit = 0.0
		_release()
		current_scene.call("open_pause")
		create_timer(0.5).timeout.connect(func() -> void: current_scene.call("_quit_run"))
		return false
	if _quit == 0.0: return false
	if current_scene.get("_cleared"):
		return _to_pod(d, pod)
	# ACT II: C as soon as there is a charge and anyone to spend it on
	var rem := get_first_node_in_group("remembrance")
	if rem != null:
		var held := int(M.get("_saved_rem"))
		if held > _rem_was: _rem_got += held - _rem_was
		if held < _rem_was: _rem_uses += 1       # (it went: counted by the charge, not by the key, which lands a frame or two later)
		_rem_was = held
		if _fight > 3.0 and _bots().size() >= 4 and _f % 20 == 0 and rem.call("ready_now"):
			_key(KEY_C)
	return _fight_on(d)
func _to_pod(d: float, pod) -> bool:
	Input.action_release("fire"); Input.action_release("aim")
	if _cleared_t < 0.0:
		_cleared_t = 0.0
		_say("CLEARED in %.0f s: saved %d times, fell %d, wedged spots %d; frames %d, over 50 ms %d, worst %d ms; hp %d, kits %d, c4 %d" % [_fight, _saves, _falls, _said.size(), _frames, _slow, int(_worst * 1000.0), int(_p.get("_hp")), int(_p.get("_medkits")), int(_p.get("_c4"))])
		if get_first_node_in_group("remembrance") != null:
			_say("REMEMBRANCE %d times; %d thirds of a kill in, %d held" % [_rem_uses, _rem_got, int(M.get("_saved_rem"))])
		_rem_uses = 0; _rem_got = 0
		_done += 1
	_cleared_t += d
	if current_scene.get("_defeat_pending"):
		_steer(Vector3.ZERO)
		_cleared_t = minf(_cleared_t, 1.0)
		_pod_t += d
		if _pod_t > 90.0: _wrong("defeat", "the boss's defeat scene never came or never ended"); return true
		return false
	if pod == null or int(pod.get("state")) in [6, 7]:
		_steer(Vector3.ZERO)
		if _cleared_t > 15.0: _wrong("nopodback", "no pod 15 s after the wave was cleared"); return true
		return false
	if _done >= _waves:
		if pod.call("is_open") and _navgap(_p.global_position, pod.to_global(Vector3(0.0, 0.0, -7.6))) > 3.0:
			_wrong("podroad", "no road from %s to the pod at %s" % [_where(_p.global_position), _where(pod.global_position)])
		if pod.call("is_open") or _cleared_t > 20.0:
			_say("DONE")
			return true
		return false
	if not pod.call("is_open"):
		if _cleared_t > 25.0 and int(pod.get("state")) in [1, 2]: _wrong("podshut", "the pod down but shut: state %d" % int(pod.get("state")))
		_steer(Vector3.ZERO)
		return false
	var l: Vector3 = pod.to_local(_p.global_position)
	var foot: Vector3 = pod.to_global(Vector3(0.0, 0.0, -7.6))
	if _cleared_t > 70.0:
		_wrong("podwalk", "could not reach the pod at %s from %s (road ends %.1f m short of its ramp)" % [_where(pod.global_position), _where(_p.global_position), _navgap(_p.global_position, foot)])
		_p.global_position = pod.to_global(Vector3(0.0, 0.5, -7.6)); _cleared_t = 30.0
	if absf(l.x) < 1.0 and l.z < -1.0 and l.z > -9.0:
		_face(pod.to_global(Vector3(0.0, 1.8, 0.5)), d)
		_steer((pod.global_transform.basis * Vector3(-l.x, 0.0, 1.5)).normalized())
	elif l.length() < 3.0:
		_steer(Vector3.ZERO)
	else:
		Input.action_press("sprint")
		_go(foot, d, 0.6)
	return false
func _target(d: float) -> Node3D:
	_hunt_t -= d
	if _hunt_t > 0.0 and _hunt != null and is_instance_valid(_hunt) and _hunt.get("_dead") != true and not _hunt.is_queued_for_deletion():
		return _hunt
	_hunt_t = 0.6
	var best: Node3D = null
	var bs := INF
	for b: Node3D in _bots():
		var s := b.global_position.distance_to(_p.global_position)
		if s < 60.0 and _sees(b): s -= 60.0
		if s < bs:
			bs = s; best = b
	_hunt = best
	return best
func _fight_on(d: float) -> bool:
	var b := _target(d)
	if b == null:
		_steer(Vector3.ZERO)
		return false
	if _f % 6 == 0: _see = _sees(b)
	var at := _aim_at(b)
	var dist := _p.global_position.distance_to(b.global_position)
	var boss := bool(current_scene.get("_boss_alive"))
	# the gun: another now and then
	_swap_t -= d
	var guns: Array = _p.get("_weapons")
	var gi := int(_p.get("_weapon_idx"))
	var gun: Node = guns[gi]
	if _swap_t <= 0.0:
		_swap_t = _rng.randf_range(6.0, 14.0)
		var keys: Array = _p.get("_weapon_keys")
		var act: String = {"pistol": "weapon_pistol", "smg": "weapon_smg", "rifle": "weapon_rifle", "shotgun": "weapon_shotgun", "lmg": "weapon_lmg", "launcher": "weapon_grenade", "atrifle": "weapon_atrifle"}[keys[_rng.randi() % keys.size()]]
		_tap(act)
	var moving := false
	if _see and dist < 70.0:
		var off := _face(at, d, 16.0)
		var ok := off < 0.06 + 0.5 / maxf(dist, 1.0)
		if gun.get("semi") == true:
			if ok and _f % 14 == 0: _tap("fire")
		elif ok: Input.action_press("fire")
		else: Input.action_release("fire")
		if dist > 8.0 and _f % 200 < 100: Input.action_press("aim")
		else: Input.action_release("aim")
		if dist < 3.2 and _f % 45 == 0: _tap("melee")
		_strafe_t -= d
		if _strafe_t <= 0.0:
			_strafe_t = _rng.randf_range(0.6, 1.6)
			_strafe = -_strafe
			if _rng.randf() < 0.25: _tap("jump")
		var away := (_p.global_position - b.global_position)
		away.y = 0.0
		away = away.normalized()
		var step := away.cross(Vector3.UP) * _strafe
		if dist > 20.0:
			moving = true
			_go(b.global_position, d, 2.0, false)
		else:
			if dist < 6.0: step += away * 0.8
			# never off an edge
			var probe := _p.global_position + step.normalized() * 1.6
			var near := NavigationServer3D.map_get_closest_point(_p.get_world_3d().navigation_map, probe)
			_steer(step.normalized() if near.distance_to(probe) < 1.2 else Vector3.ZERO)
	else:
		Input.action_release("fire"); Input.action_release("aim")
		moving = true
		Input.action_press("sprint")
		_go(b.global_position, d, 1.5)
	if not moving: Input.action_release("sprint")
	if int(gun.get("_mag")) == 0 and _f % 60 == 0: _tap("reload")
	if int(_p.get("_medkits")) > 0 and float(_p.get("_hp")) < 70.0 and _f % 50 == 0: _tap("heal")
	if _f % 2000 == 700: _tap("torch")
	# a charge now and then, set off a second and a half later
	_c4_t -= d
	if _held_c4 > 0.0:
		_held_c4 -= d
		if _held_c4 <= 0.0: Input.action_release("c4")
		elif _held_c4 < 0.8: Input.action_press("c4")
	elif _c4_t <= 0.0 and dist < 14.0 and int(_p.get("_c4")) > 0:
		_c4_t = 15.0
		_tap("c4")
		_held_c4 = 2.6
	# help it along
	if _fight > _env("HELP", 45.0):
		_help_t -= d
		if _help_t <= 0.0:
			_help_t = 0.5
			var list := [b] if boss else _bots().slice(0, 3)
			for x: Node3D in list:
				var mx = (x.get_script() as Script).get_script_constant_map().get("MAX_HP", x.get("_hp_max"))
				if x.has_method("take_damage"):
					M.set("_src", "rifle")
					var hurt := [float(mx) * 0.025 if boss and mx != null else 90.0, _aim_at(x), _p]
					x.callv("take_damage", hurt.slice(0, x.get_method_argument_count("take_damage")))
					M.set("_src", "")
	if _fight > _env("LIMIT", 150.0):
		_wrong("limit", "the wave is not over after %d s: count %d, really alive %s" % [int(_fight), int(current_scene.get("_bots_alive")), _roll()])
		_done += 1
		return true
	return false
func _roll() -> String:
	var out := PackedStringArray()
	for b: Node3D in _bots().slice(0, 8):
		out.append("%s at %s hp %s, %.0f m off, road ends %.1f short%s%s" % [_kind(b), _where(b.global_position), str(b.get("_hp")), b.global_position.distance_to(_p.global_position), _navgap(_p.global_position, b.global_position),
			", state %s" % str(b.get("state")) if b.get("state") != null else "", ", held by the host" if b.has_meta("host_taken") else ""])
	return "%d: %s" % [_bots().size(), "; ".join(out)]
# What should always hold.
func _check(d: float) -> void:
	_check_t -= d
	if _check_t > 0.0:
		return
	_check_t = 1.0
	var pp := _p.global_position
	if pp.y < -40.0 or not pp.is_finite():
		_falls += 1
		_wrong("fell", "the player at %s" % _where(pp))
	var walkers := 0
	for b: Node3D in _bots():
		var v := b.global_position
		if not v.is_finite() or v.length() > 400.0 or v.y < -45.0 or v.y > pp.y + 95.0:
			_wrong("lost%s" % _kind(b), "%s out at %s, you at %s" % [_kind(b), _where(v), _where(pp)])
		var h = b.get("_hp")
		if h is float and (is_nan(h) or (h <= 0.0 and b.get("is_boss") != true and not current_scene.get("_ending") and b.get("rising") == null)):
			_wrong("hp%s" % _kind(b), "%s alive with hp %s" % [_kind(b), str(h)])
		if b.get("is_boss") != true and b.get("script") != null and (b.get_script() as Script).resource_path.get_file() in ["bot.gd", "mangler.gd"]:
			walkers += 1
	var kits := int(_p.get("_medkits"))
	if kits < 0 or kits > int(M.call("kit_cap")): _wrong("kits", "%d medkits" % kits)
	if float(_p.get("_hp")) > float(_p.get("_hp_max")) + 0.5: _wrong("over", "hp %s of %s" % [str(_p.get("_hp")), str(_p.get("_hp_max"))])
	for w in _p.get("_weapons"):
		if int(w.get("_mag")) < 0 or int(w.get("_reserve")) < 0: _wrong("ammo", "%s mag %d reserve %d" % [w.get_script().resource_path.get_file(), int(w.get("_mag")), int(w.get("_reserve"))])
	if _fight < 2.0 or current_scene.get("_cleared"):
		return
	var said := int(current_scene.get("_bots_alive"))
	var waiting := (current_scene.get("_reserve") as Array).size() + (current_scene.get("_capped") as Array).size()
	for sh in get_nodes_in_group("drop_shell"):
		waiting += (sh.get("cargo") as Array).size()
	if said != walkers + waiting:
		_mis += 1
		if _mis == 12:
			_wrong("count", "the count says %d, but %d are alive and %d waiting (boss alive %s)" % [said, walkers, waiting, str(current_scene.get("_boss_alive"))])
	else:
		_mis = 0
	if said != _last_n:
		_last_n = said; _last_n_t = 0.0
	elif not current_scene.get("_boss_alive"):
		_last_n_t += 1.0
		if _last_n_t == 40.0:
			_wrong("still", "nobody has died for 40 s: count %d, waiting %d, alive %s" % [said, waiting, _roll()])
