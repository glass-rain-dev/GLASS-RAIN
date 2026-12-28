extends SceneTree
# A runner's motion filmed, a bare stage and no map, up in seconds (windowed,
# --resolution 1280x720): each of DO (default run,charge,close,leap,cut) is a
# strip of FRAMES (8) pictures, a row for each of VIEWS (side, three, front, eye:
# eye is what you see of him from where you stand, at the game's field of view),
# out/rf_<TAG>_<do>.png. run: flat out and far from you; charge: flat out within
# reach of you, on guard; close: the last 13 m of it into the cut; leap: thrown
# from 5 m; cut: stood before you; stand: stood with nothing in sight; lean:
# against a wall with his knife put away, as on the title (_film_lean). His own _animate is stepped at 60 a second and
# he is moved by hand. Prints how far his knife's point, his fists and his head
# travel a tick at most (a pop shows as a jump), and KIND=rifle films a rifleman.
const Bot = preload("res://scripts/bot.gd")
const Soldier = preload("res://scripts/soldier.gd")
const Player = preload("res://scripts/player.gd")
const W := 250
const H := 340
var _b: Node3D
var _p: Node3D
var _cam: Camera3D

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.46, 0.52)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.environment.ambient_light_energy = 0.9
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.7, 0.0)
	sun.light_energy = 1.6
	world.add_child(sun)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	body.add_child(shape)
	body.position.y = -0.5
	world.add_child(body)
	# a floor ruled every metre, so a foot that skates is seen to
	var tiles := MultiMeshInstance3D.new()
	tiles.multimesh = MultiMesh.new()
	tiles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var tile := BoxMesh.new()
	tile.size = Vector3(0.97, 0.02, 0.97)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.3, 0.31, 0.33)
	tile.material = tm
	tiles.multimesh.mesh = tile
	tiles.multimesh.instance_count = 1600
	for i in 1600:
		tiles.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(i % 40 - 20, -0.01, i / 40 - 30)))
	world.add_child(tiles)
	_p = Node3D.new()
	world.add_child(_p)
	seed(int(_env("SEED", "5")))
	_b = Bot.new()
	if _env("KIND", "runner") == "runner":
		_b.set("is_runner", true)
	_b.set("force_kit", int(_env("KIT", "0")))
	world.add_child(_b)
	_b.set_physics_process(false)
	_b.set_process(false)
	_b.set("_player", _p)
	_cam = Camera3D.new()
	world.add_child(_cam)
	_cam.make_current()
	await process_frame
	for what in _env("DO", "run,charge,close,leap,cut").split(","):
		if what == "lean":
			await _film_lean(world)
		else:
			await _film(what)
	quit()

# One tick of him: `v` m/s toward you (-Z), `up` his height's speed.
func _tick(v: float, up: float, sees: bool) -> void:
	var dt := 1.0 / 60.0
	_b.set("_can_see", sees)
	_b.velocity = Vector3(0.0, up, -v)
	_b.global_position += _b.velocity * dt
	_b.global_position.y = maxf(_b.global_position.y, 0.0)
	_b.set("_aim_pos", _p.global_position + Vector3(0.0, 1.4, 0.0))
	_b.set("_aim_init", true)
	if float(_b.get("_lunge_t")) > 0.0:
		_b.set("_lunge_t", float(_b.get("_lunge_t")) - dt)
	_b.call("_animate", dt)

func _film(what: String) -> void:
	var frames := int(_env("FRAMES", "8"))
	var views := _env("VIEWS", "side,three,front,eye").split(",")
	var pace: float = _b.get("RUNNER_MOVE_SPEED") if _b.get("is_runner") else 5.0
	var every := 3                         # ticks between pictures
	var ahead := 40.0
	_b.set("_swing_t", 0.0)
	_b.set("_lunge_t", 0.0)
	_b.set("_ready_amt", 0.0)
	_b.global_position = Vector3.ZERO
	match what:
		"close":
			ahead = 13.0
			every = 9
		"leap":
			ahead = 5.4
			every = 4
		"cut":
			ahead = 2.2
			every = 3
	# up to speed first
	for k in 150:
		_p.global_position = _b.global_position + Vector3(0.0, 0.0, -(ahead if what != "charge" else 7.0) - pace / 60.0)
		_tick(0.0 if what in ["cut", "stand"] else pace, 0.0, what in ["charge", "cut", "leap"])
	_b.global_position = Vector3.ZERO
	_p.global_position = Vector3(0.0, 0.0, -ahead)
	var up := 0.0
	if what == "leap":
		up = float(_b.get("RUNNER_LUNGE_UP"))
		_b.set("_lunge_t", float(_b.get("RUNNER_LUNGE_TIME")))
	if what == "cut":
		_b.set("_swing_t", float(_b.get("RUNNER_CUT_TIME")))
	var sheet := Image.create(W * frames, H * views.size(), false, Image.FORMAT_RGB8)
	var last := {}
	var most := {}
	for f in frames:
		for vi in views.size():
			_look(views[vi])
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i((img.get_width() - W) / 2, (img.get_height() - H) / 2, W, H), Vector2i(f * W, vi * H))
		for k in every:
			var dist := _b.global_position.distance_to(_p.global_position)
			var v := pace
			if what == "charge":
				_p.global_position = _b.global_position + Vector3(0.0, 0.0, -7.0)
			elif what in ["cut", "stand"] or (what == "close" and dist < 2.6):
				v = 0.0
				if what == "close" and float(_b.get("_swing_t")) <= 0.0 and not last.has("struck"):
					last["struck"] = true
					_b.set("_swing_t", float(_b.get("RUNNER_CUT_TIME")))
			elif what == "leap":
				v = float(_b.get("RUNNER_LUNGE_SPEED")) if up > -4.0 else 0.0
				up -= 22.0 / 60.0
				if _b.global_position.y <= 0.0 and up < 0.0:
					up = 0.0
					if not last.has("struck"):
						last["struck"] = true
						_b.set("_swing_t", float(_b.get("RUNNER_CUT_TIME")))
			_tick(v, up, not what in ["run", "stand"])
			_measure(last, most)
	var path := "res://tools/probes/out/rf_%s_%s.png" % [_env("TAG", "now"), what]
	sheet.save_png(path)
	var line := ""
	for n in most:
		line += "  %s %.3f" % [n, most[n]]
	print("RF %-7s most in a tick (m, his own space):%s" % [what, line])

# Leaning on a wall, as on the title (bot.gd _lean): AT the seconds into his
# drawing the knife that are filmed (-1: his arms folded), then all of it
# stepped through for the most anything moves in a tick.
func _film_lean(world: Node3D) -> void:
	var wall := MeshInstance3D.new()
	wall.mesh = BoxMesh.new()
	(wall.mesh as BoxMesh).size = Vector3(5.0, 4.0, 0.3)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.42, 0.3, 0.26)
	wall.material_override = wm
	world.add_child(wall)
	_b.global_position = Vector3.ZERO
	_b.velocity = Vector3.ZERO
	_p.global_position = Vector3(0.0, 0.0, -9.0)
	_b.set("ambient", true)
	_b.set("amb_watch", Vector3(2.0, 1.6, -5.0))
	_b.set("amb_wall", Vector3(0.0, 0.0, 0.43 * float(_b.get("_scale"))))
	wall.position = Vector3(0.0, 2.0, 0.43 * float(_b.get("_scale")) + 0.15)
	var ats := _env("AT", "-1,0.6,1.0,1.4,2.1,3.2,6.1,7.4,8.4").split(",")
	var views := _env("VIEWS", "side,three,front,lside").split(",")
	var sheet := Image.create(W * ats.size(), H * views.size(), false, Image.FORMAT_RGB8)
	for f in ats.size():
		_b.set("_lean_u", float(ats[f]))
		for k in 60:
			_lean_tick(0.0)
		for vi in views.size():
			_look(views[vi])
			_cam.fov = 23.0
			if views[vi] == "chest":
				_cam.fov = 6.5
			await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i((img.get_width() - W) / 2, (img.get_height() - H) / 2, W, H), Vector2i(f * W, vi * H))
	sheet.save_png("res://tools/probes/out/rf_%s_lean.png" % _env("TAG", "now"))
	var last := {}
	var most := {}
	_b.set("_lean_u", 0.0)
	for k in 60:
		_lean_tick(0.0)
	for k in int(float(_b.get("LEAN_PLAY")) * 60.0):
		_lean_tick(1.0 / 60.0)
		_measure(last, most)
	var line := ""
	for n in most:
		line += "  %s %.3f" % [n, most[n]]
	print("RF lean    most in a tick (m, his own space):%s" % line)

func _lean_tick(dt: float) -> void:
	_b.set("_lean_u", float(_b.get("_lean_u")) + dt)
	var at: Vector3 = _b.get("amb_watch")
	at = at.lerp((_b.get("_gunarm") as Node3D).global_transform * Vector3(0.22, -0.13, -0.36), float(_b.call("_lean_eyes")))
	_b.set("_aim_pos", (_b.get("_aim_pos") as Vector3).lerp(at, 0.08))
	_b.set("_aim_init", true)
	_b.call("_animate", 1.0 / 60.0)

func _measure(last: Dictionary, most: Dictionary) -> void:
	var sk: Skeleton3D = _b.get("_sk")
	for part in [["knife", Soldier.GUN, Vector3(0, 0, -0.2)], ["fist", Soldier.HAND_R, Vector3.ZERO], ["guard", Soldier.HAND_L, Vector3.ZERO], ["head", Soldier.HEAD, Vector3.ZERO]]:
		var at: Vector3 = sk.get_bone_global_pose(part[1]) * (part[2] as Vector3)
		if last.has(part[0]):
			most[part[0]] = maxf(float(most.get(part[0], 0.0)), at.distance_to(last[part[0]]))
		last[part[0]] = at

func _look(view: String) -> void:
	var c := _b.global_position + Vector3(0, 1.15, 0)
	_cam.fov = 30.0
	match view:
		"side": _cam.global_position = c + Vector3(11.5, 0.2, 0)
		"lside": _cam.global_position = c + Vector3(-11.5, 0.2, 0)
		"three": _cam.global_position = c + Vector3(6.5, 0.6, -9.5)
		"front": _cam.global_position = c + Vector3(0.0, 0.3, -11.5)
		"chest":                               # (his chest from close to)
			c.y += 0.3
			_cam.global_position = c + Vector3(-1.0, 0.9, -11.5)
		"back": _cam.global_position = c + Vector3(3.0, 0.8, 11.0)
		"eye":
			_cam.fov = Player.FOV
			_cam.global_position = _p.global_position + Vector3(0, 1.7, 0)
			if _cam.global_position.distance_to(c) > 30.0:
				_cam.global_position = c + Vector3(0, 0.55, -14.0)
	_cam.look_at(c, Vector3.UP)
