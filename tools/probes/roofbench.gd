extends SceneTree
# The Rooftops' block alone, up in a few seconds: everything roof_art.gd builds,
# under its own sky and light, graded as the map is, with no garrison, player,
# navmesh or weather (windowed). VIEWS=name:x,y,z:tx,ty,tz;... FOV (default 64),
# TY=1 the typhoon's block, RAIN=0..4 how wet, WAIT seconds before the first
# picture (default 1), LIFT=x the exposure times x, to look into the dark.
# TEAR=s,... (run it with --fixed-fps 60) builds the plain block to be broken and
# tears it as THE RAIN does in Egret's scene (roof_storm.gd `begin`): each view
# that many seconds in, out/rb_<name>_<s>.png.
# Pictures: out/rb_<name>.png. Prints how long it took to build, its triangles
# and draws, and the frame's mean brightness.
const Art = preload("res://scripts/roof_art.gd")
const FortKit = preload("res://scripts/fortkit.gd")
const Storm = preload("res://scripts/roof_storm.gd")

# What roof_storm.gd asks of main.gd.
class Stage extends Node3D:
	var _flood_y := 0.0
	var _flood_rects: Array = []
	func _gale_dir() -> Vector3:
		return Vector3(cos(5.398), 0.0, sin(5.398))
	func _bake_nav() -> void:
		print("BENCH torn")

var _views: Array = []
var _i := -1
var _t := 0.0
var _cam: Camera3D
var _hold := 0
var _art: Art
var _tear: Array = []        # the times still to photograph it at
var _storm: Storm

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	for v in _env("VIEWS", "spawn:-30,12.7,57.5:-24,14,0").split(";", false):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])

func _initialize() -> void:
	var stage := Stage.new()
	root.add_child(stage)
	var nav := Node3D.new()
	stage.add_child(nav)
	var t0 := Time.get_ticks_msec()
	var ty := _env("TY", "0") == "1"
	var art := Art.new(stage, nav, FortKit.new(nav), ty)
	var env := art.air()
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 2)
	ms.set("_typhoon", ty)
	var m: Node = ms.new()
	m.call("_grade", env)
	env.tonemap_exposure *= float(_env("LIFT", "1"))
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	for s in _env("TEAR", "").split(",", false):
		_tear.append(float(s))
	art.block(not _tear.is_empty())
	current_scene = stage
	if ty or not _tear.is_empty():
		_storm = Storm.new(stage, art)
		stage.add_child(_storm)
		if ty:
			_storm.whole()
	art.rained(int(_env("RAIN", "4" if ty else "0")))
	art.done()
	m.free()
	_art = art
	print("BENCH built in %d ms" % (Time.get_ticks_msec() - t0))
	_cam = Camera3D.new()
	_cam.fov = float(_env("FOV", "64"))
	_cam.far = 1200.0
	stage.add_child(_cam)
	_cam.current = true
	_aim(0)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_t = -float(_env("WAIT", "1"))

func _aim(i: int) -> void:
	_i = i
	_hold = 0
	_cam.look_at_from_position(_views[i][1], _views[i][2])

func _process(delta: float) -> bool:
	_t += delta
	if _t < 0.0:
		return false
	_hold += 1
	if not _tear.is_empty():
		return _film()
	if _hold < 14:
		return false
	var im := root.get_texture().get_image()
	im.save_png("res://tools/probes/out/rb_%s.png" % _views[_i][0])
	var small := im.duplicate() as Image
	small.resize(32, 20, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for y in 20:
		for x in 32:
			sum += small.get_pixel(x, y).get_luminance()
	print("BENCH %s  %dk triangles, %d draws, mean %.3f" % [_views[_i][0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), sum / 640.0])
	if _i + 1 < _views.size():
		_aim(_i + 1)
		return false
	_art.let_go()
	return true

# The block torn: each view at each of TEAR's times.
func _film() -> bool:
	if not _storm.on:
		if _hold < 14:
			return false
		_storm.begin(3, 4)
		_i = -1
	if _i < 0:
		if _storm.t >= float(_tear[0]) or _storm.over:
			_aim(0)
		return false
	if _hold < 3:
		return false
	root.get_texture().get_image().save_png("res://tools/probes/out/rb_%s_%s.png" % [_views[_i][0], str(_tear[0])])
	if _i + 1 < _views.size():
		_aim(_i + 1)
		return false
	print("BENCH torn %.1f s: %d moving, %d to come, over %s" % [_storm.t, _storm.bits.size(), _storm.todo.size(), str(_storm.over)])
	_tear.pop_front()
	_i = -1
	if _tear.is_empty():
		_art.let_go()
		return true
	return false
