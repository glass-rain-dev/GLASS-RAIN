extends SceneTree
# The end of the story's first run, start to finish (ending.gd, voidend.gd):
# THE RAIN's fight at the Hospital, broken out of his second bar at once and let
# rise (rain.gd _break; QUICK=1: killed where he stands instead, with all of it
# still up), his last bar taken (_die), then every state of his and of the ending as it changes, with the
# time, where you are and how far from him; a key pressed while the ending has
# you (it must bring up the corner line, not do anything); the void (the
# rain's speed, the lines in the box); and the title after it, with what its
# story buttons say. Headless, or windowed (--resolution 1280x720) for SHOTS.
# NEAR=1 stands you 9 m from where he falls (no blink); otherwise you stand in
# the far corner, too far off, and it blinks you to the walk's start. LVL another map. Left there you
# hang back and Daybreak walks up by himself; OWN=1 (with NEAR=1) goes up to
# him on the real key. His scene (Cutscene.rain_defeat) is read line by line,
# each printed, a silence as (nothing), SPACE a second after it is typed.
# SHOTS=state@sec,... pictures as the ending reaches a state (talk<n>, the
# scene's line n from 0; watch, blink,
# turn, walk, stand, arm, blade, draw, thrust, bleed, white) that many seconds
# in; void@sec and menu@sec for the void and the title.
# SKY=ice, falling or bare: he dies with the sky (rain_sky.gd) most of the way
# shut, on its way down, or gone. DIECAM=x,y,z:tx,ty,tz looks on from there for
# his first DIEFOR s (6), for SHOTS=die (since he was killed).
# Files: out/end_<state>_<sec>.png. Settings' act_two is put back as it was.
var _t0 := 0
var _m: Node
var _r: Node3D
var _p: Node3D
var _e: Node
var _phase := 0
var _killed_at := 0.0
var _last := ""
var _shots: Array = []
var _was_act2 := false
var _pressed := false
var _void_t0 := -1.0
var _menu_t0 := -1.0
var _vlog := 0.0
var _done_menu := false
var _track_t := 0.0
var _quiet := false
var _told := false
var _line_i := -1
var _line_t := 0.0
var _tapped := false
var _cam: Camera3D
var _sky_t := 0.0
var _walking := false
var _broken := false

func _init() -> void:
	var st: Script = load("res://scripts/settings.gd")
	st.call("load_and_apply")
	_was_act2 = bool(st.get("act_two"))
	st.set("act_two", false)              # (as a copy that has not finished: it must be set as he falls)
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 18)
	ms.set("_stage", 24)
	ms.set("_dbg_boss", "rain")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	var sh := OS.get_environment("SHOTS")
	if sh != "":
		for v in sh.split(","):
			var a := v.split("@")
			_shots.append([a[0], float(a[1]) if a.size() > 1 else 0.0, false])

func _now() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _shot(state: String, at: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path := "res://tools/probes/out/end_%s_%s.png" % [state, str(at)]
	get_root().get_texture().get_image().save_png(path)
	print("END shot ", path)

func _check_shots(state: String, secs: float) -> void:
	for s in _shots:
		if not s[2] and s[0] == state and secs >= float(s[1]):
			s[2] = true
			_shot(state, float(s[1]))

func _key(code: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = down
	Input.parse_input_event(k)

# His scene: each line as it comes up, and on.
func _read(t: float) -> void:
	for n in root.find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s == null or not s.resource_path.ends_with("cutscene.gd") or n.is_queued_for_deletion():
			continue
		var i := int(n.get("_i"))
		var said: Label = n.get("_text")
		if i != _line_i:
			_line_i = i
			_line_t = t
			_tapped = false
			print("TALK %6.2f s  %2d  %-9s %s   (hp %.0f, paused %s)" % [t - _killed_at, i, (n.get("_name") as Label).text, said.text if said.text != "" else "(nothing)", float(_p.get("_hp")), str(paused)])
		_check_shots("talk%d" % i, t - _line_t)
		var typed := said.visible_characters < 0 or said.visible_characters >= said.text.length()
		if typed and t - _line_t > 1.0 + said.text.length() / 52.0 and not _tapped:
			_tapped = true
			_key(KEY_SPACE, true)
			_key(KEY_SPACE, false)

# The sky brought on to where it is wanted as he dies.
func _sky_is(want: String) -> bool:
	var sky: Node = _r.get("_over")
	if want == "" or sky == null:
		return true
	var st := str(sky.get("st"))
	if st == "freeze":
		sky.set("f", maxf(float(sky.get("f")), 0.8 if want == "ice" else 0.999))
		_sky_t = _now()
		return want == "ice"
	if st == "shut":
		if _now() - _sky_t > 1.2:
			sky.call("fall")
			_sky_t = _now()
		return false
	return _now() - _sky_t > 1.7 if want == "falling" else st == "bare" and float(sky.get("_t")) > 1.5

func _process(_d: float) -> bool:
	var t := _now()
	var scene := current_scene
	match _phase:
		0:
			if t < 10.0:
				return false
			for b in get_nodes_in_group("bots"):
				if b.get("is_boss") == true and b.has_method("impale"):
					_r = b
			_p = get_first_node_in_group("player") as Node3D
			if _r == null or _p == null:
				if t > 30.0:
					print("END no RAIN on the map")
					return _finish()
				return false
			_p.set("_hp", 99999.0)
			var at: Vector3 = _m.call("ending_spot", _r.global_position)
			var hos := get_first_node_in_group("hospital")
			if not _broken and hos != null and OS.get_environment("QUICK") != "1":
				_broken = true
				_r.call("_fight_on")
				_r.set("_bar", 1)
				_r.set("_ph", 1)
				_r.call("_storm_to", 4)
				hos.call("storm_on")
				_r.call("_break")
				print("END he breaks at %.1f s" % t)
			if _broken and (str(_r.get("_st")) == "break" or int(_r.get("_bar")) < 2):
				return false
			if not _sky_is(OS.get_environment("SKY")):
				return false
			if OS.get_environment("NEAR") != "":
				var way: Vector3 = _m.call("ending_from", at, _p.global_position) - at
				way.y = 0.0
				_p.global_position = at + way.normalized() * 9.0 + Vector3(0.0, 1.0, 0.0)
			elif hos != null:
				_p.global_position = Vector3(-26.0, 0.3, -12.0)
			print("END RAIN will fall at %s; you at %s (%.1f m)" % [str(at), str(_p.global_position), Vector2(at.x - _p.global_position.x, at.z - _p.global_position.z).length()])
			_r.set("_ph", 1)
			_r.set("_bar", 2)
			_r.call("_die")
			_killed_at = t
			_phase = 1
			var dc := OS.get_environment("DIECAM")
			if dc != "":
				var v := Array(dc.replace(":", ",").split(",")).map(func(x: String) -> float: return float(x))
				_cam = Camera3D.new()
				_cam.fov = 78.0
				_m.add_child(_cam)
				_cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
				_cam.current = true
		1:
			if not is_instance_valid(_r) or not _r.is_inside_tree() or not _p.is_inside_tree():
				if scene != _m:
					_phase = 2
					_void_t0 = t
					print("END to the void")
				return false
			_p.set("_hp", 99999.0)
			var u := t - _killed_at
			_check_shots("die", u)
			if _cam != null and u > (float(OS.get_environment("DIEFOR")) if OS.get_environment("DIEFOR") != "" else 6.0):
				_cam.current = false
				_cam.queue_free()
				_cam = null
			for c in _m.get_children():
				if c.has_method("refused"):
					_e = c
			var es := str(_e.get("_st")) if _e != null else "-"
			var line := "rain %s/%s  ending %s" % [str(_r.get("_st")), str(_r.get("_pose")), es]
			if _e != null and not _told:
				_told = true
				print("END ACT II unlocked as he falls: %s (should be true)" % str(load("res://scripts/settings.gd").get("act_two")))
			if line != _last:
				_last = line
				var me := _p.global_position
				print("END %6.2f s  %-40s you %.1f m off him, puppet %s" % [u, line, Vector2(me.x - _r.global_position.x, me.z - _r.global_position.z).length(), str(_p.get("puppet"))])
			if es == "talk":
				if _walking:
					_walking = false
					_key(KEY_W, false)
				_read(t)
			if es == "watch" and OS.get_environment("OWN") != "" and not _walking and float(_e.get("_t")) > 1.0:
				_walking = true
				_p.call("force_look", _r.global_position + Vector3.UP)
				_key(KEY_W, true)
			if _e != null:
				_check_shots(es, float(_e.get("_t")))
				if OS.get_environment("TRACK") != "" and es in ["stand", "arm", "blade", "draw", "thrust", "bleed"] and t - _track_t >= 0.2:
					_track_t = t
					var cam := get_root().get_camera_3d()
					var hp: Vector3 = _r.call("heart_at")
					var sp := cam.unproject_position(hp) / Vector2(get_root().get_visible_rect().size)
					var loc := _r.global_transform.affine_inverse() * hp
					var off := -1.0
					var bl: Node3D = _e.get("_blade")
					if bl != null and is_instance_valid(bl) and es == "bleed":
						var a := bl.global_transform * Vector3.ZERO
						var b := bl.global_transform * Vector3(0.0, 0.0, -float(_e.get("BLADE_LEN")))
						off = Geometry3D.get_closest_point_to_segment(hp, a, b).distance_to(hp)
					loc.y = off                  # (y: in the bleed, how far the blade passes from his heart)
					print("TRACK %-6s %.2f  heart on screen x %.2f y %.2f  his yaw %.2f  your yaw %.2f  heart in his space (y: blade off it) %s  eye to heart %.2f" % [es, float(_e.get("_t")), sp.x, sp.y, _r.rotation.y, _p.rotation.y, str(loc.snapped(Vector3.ONE * 0.01)), cam.global_position.distance_to(hp)])
				# a key while he walks up of himself says nothing; after he has been stopped, it does
				var stopped := bool(_e.get("_talked"))
				if es == "walk" and not stopped and not _quiet and float(_e.get("_t")) > 1.0:
					_quiet = true
					_key(KEY_W, true)
					_key(KEY_W, false)
				if es == "talk" and _quiet and _line_i == 0:
					_quiet = false
					print("END a key as he walked up: the corner line's timer %.2f (should be 0)" % float(_e.get("_msg_t")))
				if es == "walk" and stopped and not _pressed and float(_e.get("_t")) > 0.2:
					_pressed = true
					_track_t = t
					_key(KEY_W, true)
					_key(KEY_W, false)
				if _pressed and _track_t > 0.0 and t - _track_t > 0.4 and OS.get_environment("TRACK") == "":
					_track_t = -1.0
					print("END a key after it: the corner line %.2f s left, alpha %.2f (should be up)" % [float(_e.get("_msg_t")), float((_e.get("_msg") as Control).modulate.a)])
			if scene != _m:
				_phase = 2
				_void_t0 = t
				print("END %6.2f s  to the void (level %d)" % [u, int(load("res://scripts/main.gd").get("_level"))])
			if u > 120.0:
				print("END timed out in %s" % line)
				return _finish()
		2:
			if scene == null:
				return false
			var vu := t - _void_t0
			var vn: Node = null
			for c in scene.get_children():
				if c.has_method("_type"):
					vn = c
			if vn != null:
				_check_shots("void", float(vn.get("_t")))
				if float(vn.get("_t")) - _vlog >= 2.0:
					_vlog = float(vn.get("_t"))
					print("VOID %5.1f s  rain %7.1f m/s  lines %d  typed %d" % [float(vn.get("_t")), float(vn.call("speed", float(vn.get("_t")))), int(vn.get("_rep")), int(vn.get("_typed"))])
			if int(load("res://scripts/main.gd").get("_level")) == -1:
				_phase = 3
				_menu_t0 = t
				print("END %6.1f s in the void, then the title" % vu)
			if vu > 60.0:
				print("END stuck in the void")
				return _finish()
		3:
			var mu := t - _menu_t0
			_check_shots("menu", mu)
			if not _done_menu and mu > 2.0:
				_done_menu = true
				var names: Array = []
				for b in scene.find_children("*", "Button", true, false):
					if str((b as Button).text).begins_with("STORY"):
						names.append("%s (%d)" % [(b as Button).text, (b as Button).get_theme_font_size("font_size")])
				print("END title: ", ", ".join(names))
			if mu > 4.0:
				return _finish()
	return false

func _finish() -> bool:
	var st: Script = load("res://scripts/settings.gd")
	st.set("act_two", _was_act2)
	st.call("save")
	print("END act_two put back to %s" % str(_was_act2))
	quit()
	return true
