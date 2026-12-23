extends SceneTree
# The Hospital (level 18, THE RAIN's ground), photographed as it stands and as
# it comes down (windowed; headless prints without the pictures). Nobody is on
# it but you, held still and out of sight, and no HUD.
#   SHOTS=name@s:x,y,z:tx,ty,tz;...  a picture s seconds after the start (out/hos_<name>.png)
#   DO=what@s;...  storm (the gale in, weather and all), fall:<id> (that part of
#      a building down; fall:-1 one of its own choosing), all:<secs> (all of
#      it), lull, up (the rain turned over), level:<m> (the water); his last stage: rewind (all of it back up),
#      hung (the same, at once), volley:<n> (that one of hospital_risen.gd SETS thrown at you), topple:<building>.<group>
#      (and .in: onto its doorway), letgo; and the sky (rain_sky.gd): ice (it begins), ice:<0..1> (that far on),
#      drop (a fourth of it at a time), noice (he is dead: it comes down as snow)
#   FILM=name,to,every:x,y,z:tx,ty,tz;...  a strip of pictures of one thing happening, all on one sheet
#      (out/film_<name>.png; COLS across, 5, each W wide, 480), one after another: run it with --fixed-fps 30
#   YOU=x,y,z  where you stand (default 0,0.2,19)      TWEAK= as pview.gd's, and
#   spec (no glints off the water), noprobe (no reflection probe)
#   FRAMES=1  every frame over 25 ms as it happens      IDS=1  each part: its number, where, how many rooms
const OUT := "res://tools/probes/out/"
var _t := -1.0
var _t0 := 0
var _cam: Camera3D
var _shots: Array = []
var _do: Array = []
var _hos: Node3D
var _due := ""
var _wait := 0
var _last := 0
var _worst := 0.0
var _ice: Node3D
var _films: Array = []             # [name, from, to, every, where, at, its pictures]

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _env(k: String, d := "") -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	for s in _env("SHOTS").split(";", false):
		var p := s.split(":")
		var a := p[0].split("@")
		_shots.append([float(a[1]), a[0], _v3(p[1]), _v3(p[2])])
	for s in _env("FILM").split(";", false):
		var p := s.split(":")
		var a := p[0].split("@")
		var w := a[1].split(",")
		_films.append([a[0], float(w[0]), float(w[1]), float(w[2]), _v3(p[1]), _v3(p[2]), []])
	for s in _env("DO").split(";", false):
		var a := s.split("@")
		_do.append([float(a[1]), a[0]])
	_do.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 18)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(d: float) -> bool:
	if _t < 0.0:
		if Time.get_ticks_msec() - _t0 < 2500 or NavigationServer3D.map_get_iteration_id(get_root().world_3d.navigation_map) == 0:
			return false
		_t = 0.0
		_hos = get_first_node_in_group("hospital")
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var p := get_first_node_in_group("player") as Node3D
		p.global_position = _v3(_env("YOU", "0,0.2,19"))
		p.set("_hp", 99999.0)          # (a dead man is sent to the title, and the pictures with him)
		p.set_physics_process(false)
		p.set_process_unhandled_input(false)
		for c in p.find_children("*", "Camera3D", true, false):
			(c as Node3D).visible = false
			for q in c.find_children("*", "Node3D", true, false):
				(q as Node3D).visible = false
		for l in current_scene.find_children("*", "CanvasLayer", true, false):
			(l as CanvasLayer).visible = false
		var tw := _env("TWEAK")
		for we in current_scene.find_children("*", "WorldEnvironment", true, false):
			var env: Environment = we.environment
			if tw.contains("fog"): env.fog_enabled = false; env.volumetric_fog_enabled = false
			if tw.contains("ssr"): env.ssr_enabled = false
			if tw.contains("ssao"): env.ssao_enabled = false
			if tw.contains("bright"): env.tonemap_exposure *= 2.2
		if tw.contains("spec"):                   # (the water by its reflections alone)
			var sm: ShaderMaterial = _hos.get("_tiles")
			var sh := Shader.new()
			sh.code = sm.shader.code.replace("ALBEDO = col;", "ALBEDO = vec3(0.0);")
			sm.shader = sh
		if tw.contains("noprobe"):
			(_hos.get("_probe") as Node3D).visible = false
		if tw.contains("rain"):
			for q in current_scene.find_children("*", "GPUParticles3D", true, false): q.visible = false
		_cam = Camera3D.new()
		_cam.fov = float(_env("FOV", "75"))
		current_scene.add_child(_cam)
		_cam.current = true
		if not _shots.is_empty():
			_look(_shots[0])
		if _env("IDS") == "1":
			for q in _hos.get("_mods"):
				print("part %2d  building %d group %d tier %d  %d rooms  front %s" % [q.id, q.b, q.g, q.tier, q.cells.size(), str(q.at.snapped(Vector3.ONE * 0.1))])
		_last = Time.get_ticks_usec()
		return false
	_t += d
	if not _films.is_empty():
		_film(_films[0])
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_last = now
	if _t > 1.0 and _due == "" and _wait == 0:
		_worst = maxf(_worst, ms)
		if _env("FRAMES") == "1" and ms > 25.0:
			print("  %.2f s: %.1f ms" % [_t, ms])
	while not _do.is_empty() and _t >= float(_do[0][0]):
		_act(str(_do.pop_front()[1]))
	if _due != "":
		_wait += 1
		if _wait >= 3:
			if DisplayServer.get_name() != "headless":
				get_root().get_texture().get_image().save_png(OUT + "hos_%s.png" % _due)
			_due = ""
			_wait = 0
			_shots.pop_front()
			if not _shots.is_empty():
				_look(_shots[0])
			_last = Time.get_ticks_usec()
		return false
	if not _shots.is_empty() and _t >= float(_shots[0][0]):
		_due = str(_shots[0][1])
		return false
	if _shots.is_empty() and _films.is_empty() and _do.is_empty() and _t > float(_env("SECS", "0")):
		print("%.0f%% of it down, %d parts standing, %d hunks lying, worst frame %.1f ms" % [100.0 * float(_hos.call("ruin")), _hos.call("standing"), _hos.call("wrecks").size(), _worst])
		quit()
		return true
	return false

func _film(s: Array) -> void:
	_cam.global_position = s[4]
	_cam.look_at(s[5], Vector3.UP)
	var got: Array = s[6]
	if _t < float(s[1]) + float(s[3]) * got.size() + 0.001:
		return
	var im := get_root().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var w := int(_env("W", "480"))
	im.resize(w, w * im.get_height() / im.get_width(), Image.INTERPOLATE_LANCZOS)
	got.append(im)
	if float(s[1]) + float(s[3]) * got.size() <= float(s[2]) + 0.001:
		return
	var cols := int(_env("COLS", "5"))
	var h := im.get_height()
	var all := Image.create((w + 4) * cols, (h + 4) * ceili(float(got.size()) / cols), false, Image.FORMAT_RGB8)
	for i in got.size():
		all.blit_rect(got[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * (w + 4), i / cols * (h + 4)))
	all.save_png(OUT + "film_%s.png" % s[0])
	print("%.1f s: filmed %s, %d pictures" % [_t, s[0], got.size()])
	_films.pop_front()

func _look(s: Array) -> void:
	_cam.global_position = s[2]
	_cam.look_at(s[3], Vector3.UP)

func _act(what: String) -> void:
	var a := what.split(":")
	print("%.1f s: %s" % [_t, what])
	match a[0]:
		"storm":
			_hos.call("storm_on")
			var w := get_first_node_in_group("storm")
			if w != null:
				w.call("step_up", 4)
		"fall":
			var id := int(a[1])
			if id < 0:
				id = _hos.call("pick", Vector3(0, 0, 19), Vector3.FORWARD)
			print("  part %d: down in %.1f s" % [id, _hos.call("bring_down", id, 1.6, 4)])
		"all":
			_hos.call("last_fall", float(a[1]), Vector3(0, 0, 19))
		"lull":
			_hos.call("lull", 3.0)
			for w in get_nodes_in_group("storm"):
				w.call("step_up", 0)
		"up":
			_hos.call("turn_up")
		"rewind":
			print("  back up and hanging in %.1f s" % _hos.call("rewind"))
		"hung":
			_hos.call("rewind", true)
		"volley":
			print("  goes from %.2f s to %.2f s" % [(_hos.get("risen").call("volley", int(a[1])) as Vector2).x, (_hos.get("risen").get("_volleys").back().shots.size()) * 0.085 + 0.95])
		"topple":
			var g := a[1].split(".")
			print("  down in %.1f s" % _hos.get("risen").call("topple", int(g[0]), int(g[1]), g.size() > 2))
		"ice":
			if _ice == null:
				var dp: Node3D = load("res://scripts/downpour.gd").new()
				current_scene.add_child(dp)
				dp.call("set_upward", true)
				_ice = load("res://scripts/rain_sky.gd").new()
				current_scene.add_child(_ice)
				_ice.call("set_up", _hos, dp)
			if a.size() > 1:
				_ice.set("f", float(a[1]))
		"drop":
			print("  all down in %.1f s" % _ice.call("fall"))
		"noice":
			_ice.call("let_go")
		"letgo":
			_hos.get("risen").call("let_go")
		"level":
			_hos.set("_level_to", float(a[1]))
			_hos.set("_level_rate", 1.0)
