extends SceneTree
# THE RAIN's water on a bare stage, for looking at (windowed; a few seconds, no
# map): the skin round a hunk of the hospital (wreck.gd), his claw
# (rain_claw.gd) and his flood (rain_flood.gd), under a gale's light.
#   SHOW=hunk,claw,grip,flood  which (default all): claw is it coming at you,
#      grip is it shut round someone, seen from beside and from their own eyes
#   out/water_<show><n>.png      LIGHT=1 the calm's light      SKIN=0 the hunks bare
const OUT := "res://tools/probes/out/"
const Wreck = preload("res://scripts/wreck.gd")
const Claw = preload("res://scripts/rain_claw.gd")
const Flood = preload("res://scripts/rain_flood.gd")
const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")
var _root: Node3D
var _hos: Node3D
var _cam: Camera3D
var _todo: Array = []             # [name, set it up, seconds until the picture, camera, looking at]
var _t := 0.0
var _up := false
var _things: Array = []
var _hold := 0

func _env(k: String, d := "") -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_root = Node3D.new()
	get_root().add_child.call_deferred(_root)
	current_scene = _root
	_make.call_deferred()

func _make() -> void:
	var calm := _env("LIGHT") == "1"
	var env := Environment.new()
	Build.props(env, {background_mode = Environment.BG_COLOR, background_color = Color(0.45, 0.47, 0.52) if calm else Color(0.03, 0.035, 0.045),
		ambient_light_source = Environment.AMBIENT_SOURCE_COLOR, ambient_light_color = Color(0.62, 0.65, 0.75), ambient_light_energy = 0.62 if calm else 0.3,
		tonemap_mode = Environment.TONE_MAPPER_AGX, glow_enabled = true, glow_intensity = 0.7, glow_hdr_threshold = 1.0,
		adjustment_enabled = true, adjustment_saturation = 1.1})
	var we := WorldEnvironment.new()
	we.environment = env
	_root.add_child(we)
	var sun := DirectionalLight3D.new()
	Build.props(sun, {rotation = Vector3(-0.95, 0.6, 0.0), light_energy = 1.05 if calm else 0.32, light_color = Color(0.9, 0.93, 1.0), shadow_enabled = true})
	_root.add_child(sun)
	for i in 14:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(5.0, 9.0 + 3.0 * (i % 3), 2.0)
		bm.material = Build.mat({albedo_color = Color(0.4, 0.4, 0.43)})
		b.mesh = bm
		b.position = Vector3(-33.0 + 5.1 * i, 4.0, -24.0)
		_root.add_child(b)
		for k in 6:
			var w := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(1.1, 1.0, 0.1)
			wm.material = Build.mat({albedo_color = Color(0.1, 0.12, 0.15), emission_enabled = (i * 7 + k * 3) % 5 == 0, emission = Color(1.0, 0.85, 0.6), emission_energy_multiplier = 0.5})
			w.mesh = wm
			w.position = Vector3(-33.0 + 5.1 * i + (-1.3 if k % 2 == 0 else 1.3), 1.4 + 2.4 * (k / 2), -22.95)
			_root.add_child(w)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(90.0, 90.0)
	pm.material = Build.mat({albedo_color = Color(0.32, 0.2, 0.21), roughness = 0.22})
	fl.mesh = pm
	_root.add_child(fl)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar _mat\nvar level := 0.0\nvar at := Vector3.ZERO\nfunc ripple(_a, _b): pass\nfunc _puffs(_a, _b, _c): pass\nfunc _scatter(_a, _b, _c): pass\nfunc smash(_a, _b): pass\nfunc on_tiles(p, _m): return absf(p.x) < 30.0 and absf(p.z) < 26.0\nfunc claw_from(): return at\nfunc claw_has(_o): pass\n"
	s.reload()
	_hos = Node3D.new()
	_hos.set_script(s)
	_root.add_child(_hos)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/hospital.gdshader")
	m.set_shader_parameter("grain", Tex.masonry_grain())
	_hos.set("_mat", m)
	_cam = Camera3D.new()
	_cam.fov = 64.0
	_root.add_child(_cam)
	_cam.current = true
	for k in _env("SHOW", "hunk,claw,grip,flood").split(","):
		match k:
			"hunk":
				_todo.append(["hunk1", _hunks, 1.2, Vector3(0.0, 2.0, 8.0), Vector3(0.0, 2.2, 0.0)])
				_todo.append(["hunk2", null, 0.1, Vector3(-4.4, 1.7, 4.4), Vector3(-4.4, 2.4, 0.0)])
			"claw":
				_todo.append(["claw1", _claw.bind(0.06), 0.4, Vector3(1.0, 1.7, 8.5), Vector3(0.0, 2.4, 0.0)])
				_todo.append(["claw2", null, 0.1, Vector3(9.0, 3.4, 2.0), Vector3(-1.0, 2.0, -3.5)])
			"grip":
				_todo.append(["grip1", _grip, 0.4, Vector3(5.2, 7.4, 3.4), Vector3(0.0, 6.3, -0.8)])
				_todo.append(["grip2", null, 0.1, Vector3.INF, Vector3(-1.0, 1.0, -9.0)])
			"flood":
				_todo.append(["flood1", _flood, 1.15, Vector3(1.0, 1.7, 7.0), Vector3(0.0, 1.0, -10.0)])
				_todo.append(["flood2", null, 0.2, Vector3(11.0, 5.4, 9.0), Vector3(-2.0, 0.6, -4.0)])
	_up = true

func _clear() -> void:
	for n in _things:
		if is_instance_valid(n):
			n.queue_free()
	_things = []

func _hunks() -> void:
	for i in 3:
		var w := Wreck.new()
		w.v = [0, 2, 4][i]
		w.hos = _hos
		_hos.add_child(w)
		w.global_position = Vector3(-4.4 + 4.4 * i, 2.4, 0.0)
		w.rotation = Vector3(0.2, 0.6 + i, 0.1)
		if _env("SKIN") != "0":
			w.take(_hos)
			w._cover = 0.55 if i == 1 else 1.0
			w._cover_to = w._cover
			w._skin_mat.set_shader_parameter("cover", w._cover)
		_things.append(w)

func _new_claw(from: Vector3, at: Vector3, way: Vector3, shut: float) -> Node3D:
	_hos.set("at", from)
	var c := Claw.new()
	c.hos = _hos
	c.rain = _hos
	_hos.add_child(c)
	c.set_physics_process(false)
	c._at = at
	c._dir = way.normalized()
	c._shut = shut
	c._make()
	c._bow = Vector3(1.2, 2.4, 0.4)
	c._draw()
	_things.append(c)
	return c

func _claw(shut: float) -> void:
	_new_claw(Vector3(-3.0, 2.2, -13.0), Vector3(0.0, 2.2, 0.0), Vector3(0.12, 0.0, 1.0), shut)

const YOU := Vector3(0.0, 6.5, 0.0)       # your feet
func _grip() -> void:
	var from := Vector3(-1.0, 2.6, -9.0)
	var way := (YOU + Vector3(0.0, 0.45, 0.0) - from).normalized()
	var c := _new_claw(from, YOU - Vector3(0.0, 0.5, 0.0), way, 1.0)
	c.set("_under", 1.0)
	c.set("_tight", 0.5)
	c.call("_draw")
	var man := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.32
	cm.height = 1.8
	cm.material = Build.mat({albedo_color = Color(0.12, 0.12, 0.13)})
	man.mesh = cm
	man.position = YOU + Vector3(0.0, 0.9, 0.0)
	_root.add_child(man)
	man.name = "man"
	_things.append(man)

func _flood() -> void:
	var hunks: Array = []
	for i in 2:
		var w := Wreck.new()
		w.v = i
		w.hos = _hos
		_hos.add_child(w)
		w.global_position = Vector3(-3.0 + 6.0 * i, 1.6, -18.0)
		w.take(_hos)
		w._cover = 1.0
		w._skin_mat.set_shader_parameter("cover", 1.0)
		_things.append(w)
		hunks.append(w)
	var f := Flood.new()
	f.run(_hos, Vector3(0.0, 0.0, -22.0), Vector3(0.0, 0.0, 20.0), hunks)
	_things.append(f)

func _process(d: float) -> bool:
	if not _up:
		return false
	if _hold > 0:
		_hold += 1
		if _hold == 4:
			get_root().get_texture().get_image().save_png(OUT + "water_%s.png" % _todo.pop_front()[0])
			_hold = 0
			_t = 0.0
			paused = false
		return false
	if _todo.is_empty():
		quit()
		return true
	var s: Array = _todo[0]
	if _t == 0.0:
		if s[1] != null:
			_clear()
			(s[1] as Callable).call()
		var man := _root.get_node_or_null("man") as Node3D
		if man != null:
			man.visible = s[3] != Vector3.INF
		_cam.global_position = s[3] if s[3] != Vector3.INF else YOU + Vector3(0.0, 1.7, 0.0)
		_cam.look_at(s[4], Vector3.UP)
	for c in _things:
		if is_instance_valid(c) and c is Claw:
			c._t += d
			c._draw()
	_t += d
	if _t >= float(s[2]):
		_hold = 1
		paused = true
	return false
