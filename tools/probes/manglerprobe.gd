extends SceneTree
# The Mangler, alone with you (env LVL, MODE still|jump|walk|sprint, SECS):
# how fast it really walks, and each blow it throws: what it was, how far you
# were, and whether it landed. jump: a double jump timed to the blow; walk /
# sprint: away from it the moment it winds up.
var _t0 := 0
var _m: Node
var _g: Node3D
var _mode := ""
var _step := 0
var _secs := 40.0
var _hp_last := 150.0
var _st_last := ""
var _speed_at := Vector3.INF
var _speed_t := 0.0
var _speeds := []
var _log := []
var _flee := false
var _jumped := 0
var _blows := {}

func _init() -> void:
	_mode = OS.get_environment("MODE")
	_secs = float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 40.0
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _act(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _step == 0:
		if t > 9.0:
			for b in get_nodes_in_group("bots"):
				(b as Node).queue_free()
			var map := p.get_world_3d().navigation_map
			var fwd := -p.global_transform.basis.z
			fwd.y = 0.0
			var at := NavigationServer3D.map_get_closest_point(map, p.global_position + fwd.normalized() * 16.0)
			_g = CharacterBody3D.new()
			_g.set_script(load("res://scripts/mangler.gd"))
			_g.position = at + Vector3(0.0, 0.3, 0.0)
			_m.add_child(_g)
			p.set_process_input(false)
			_step = 1
			_t0 = Time.get_ticks_msec()
		return false
	if not is_instance_valid(_g):
		return false
	var hp := float(p.get("_hp"))
	var st := str(_g.get("_state"))
	var dist := Vector2(p.global_position.x - _g.global_position.x, p.global_position.z - _g.global_position.z).length()
	# its pace while it hunts, a second at a time
	if st == "hunt" and dist > 9.0:
		if _speed_at == Vector3.INF:
			_speed_at = _g.global_position
			_speed_t = t
		elif t - _speed_t >= 1.0:
			_speeds.append(snappedf(Vector2(_g.global_position.x - _speed_at.x, _g.global_position.z - _speed_at.z).length() / (t - _speed_t), 0.1))
			_speed_at = Vector3.INF
	else:
		_speed_at = Vector3.INF
	if st != _st_last:
		if st == "wind_slam" or st == "wind_sweep":
			_flee = _mode == "walk" or _mode == "sprint"
			_jumped = 0
			_log.append("%s at %.1f m" % [st.substr(5), dist])
		if st == "recover" and (_st_last == "sweep" or _st_last == "slam"):
			_flee = false
		_st_last = st
	# the player's answer
	if _flee:
		var away := p.global_position - _g.global_position
		p.call("force_look", p.global_position + Vector3(away.x, 0.0, away.z).normalized() * 10.0 + Vector3.UP * 1.5)
		_act("move_fwd", true)
		if _mode == "sprint":
			_act("sprint", true)
	else:
		_act("move_fwd", false)
		_act("sprint", false)
	if _mode == "jump":
		var wind := 0.6 if st == "wind_sweep" else (1.1 if st == "wind_slam" else -1.0)
		var st_t := float(_g.get("_st"))
		if wind > 0.0 and _jumped == 0 and st_t > wind - 0.3:
			_act("jump", true); _act("jump", false); _jumped = 1
		elif _jumped == 1 and st_t > wind - 0.12:
			_act("jump", true); _act("jump", false); _jumped = 2
	if OS.get_environment("TRACE") == "1" and int(t * 2.0) != int((t - _d) * 2.0):
		print("  t %.1f st %s dist %.1f vel %.1f los %s lane %s cd %.1f stuck %.1f side %.1f force_nav %.1f path %d you %s it %s" % [t, st, dist, Vector2(_g.velocity.x, _g.velocity.z).length(), str(_g.get("_los")), str(_g.get("_lane")), float(_g.get("_cd")), float(_g.get("_stuck_t")), float(_g.get("_side_t")), float(_g.get("_force_nav")), (_g.get("_path") as PackedVector3Array).size(), str(p.global_position.snapped(Vector3.ONE * 0.1)), str(_g.global_position.snapped(Vector3.ONE * 0.1))])
	if OS.get_environment("TRACE") == "1" and st == "hunt" and Vector2(_g.velocity.x, _g.velocity.z).length() < 0.3 and int(t * 2.0) != int((t - _d) * 2.0):
		for i in (_g as CharacterBody3D).get_slide_collision_count():
			var c := (_g as CharacterBody3D).get_slide_collision(i)
			var cn = c.get_collider()
			if cn is Node and not (cn as Node).has_meta("told"):
				(cn as Node).set_meta("told", true)
				for sh in (cn as Node).find_children("*", "CollisionShape3D", true, false):
					var s3 := (sh as CollisionShape3D).shape
					print("      shape %s at %s %s" % [s3.get_class(), str((sh as Node3D).global_position.snapped(Vector3.ONE * 0.1)), str(s3.get("size")) if s3.get("size") != null else (str(s3.get("radius")) + " r " + str(s3.get("height")))])
				print("      parent %s, groups %s" % [str((cn as Node).get_parent().name), str((cn as Node).get_groups())])
			var gb := _g as CharacterBody3D
			var to2 := p.global_position - gb.global_position
			to2.y = 0.0
			var mo := to2.normalized() * 4.2 / 60.0
			var up := Vector3.UP * 0.35
			var raised := gb.global_transform.translated(up)
			print("    step: on floor %s, blocked %s, room up %s, clear up there %s, want %s" % [str(gb.is_on_floor()), str(gb.test_move(gb.global_transform, mo)), str(not gb.test_move(gb.global_transform, up)), str(not gb.test_move(raised, mo)), str(gb.velocity)])
			print("    blocked by %s at %s (%.2f m up its legs), normal %s" % [str((c.get_collider() as Node).name) if c.get_collider() is Node else "?", str(c.get_position().snapped(Vector3.ONE * 0.1)), c.get_position().y - _g.global_position.y, str(c.get_normal().snapped(Vector3.ONE * 0.01))])
	if hp < _hp_last - 0.5:
		_log.append("  HIT %.0f (%s, you %.1f m up)" % [_hp_last - hp, st, p.global_position.y - _g.global_position.y])
	p.set("_hp", 150.0)
	_hp_last = 150.0
	if t > _secs:
		print("MANGLER %s: walking pace %s m/s | %s" % [_mode, str(_speeds.slice(0, 8)), " | ".join(_log)])
		quit()
	return false
