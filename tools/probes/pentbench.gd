extends SceneTree
# The Penthouse alone, up in a few seconds: everything pent_art.gd builds, under
# its own sky and light, graded as the map is, with no garrison, player or
# navmesh (windowed). VIEWS=name:x,y,z:tx,ty,tz;... FOV (default 64), TY=1 the
# typhoon's, STORM=0..4 the weather (default 0; 4 with TY), WAIT seconds before
# the first picture (default 1), LIFT=x the exposure times x, BASE=x that much
# flat light on everything (to see by before the light is baked), FLASH=x the
# lightning held at x, NOFOG=1, NOGLOW=1, NOSSR=1, SSRQ=0..3, ALL=1 every room drawn whether seen or not.
# Pictures: out/pb_<name>.png. Prints how long it took to build, its triangles
# and draws, and the frame's mean brightness.
const Art = preload("res://scripts/pent_art.gd")
const FortKit = preload("res://scripts/fortkit.gd")

class Stage extends Node3D:
	var _storm_light: DirectionalLight3D
	var _pent_sky: ShaderMaterial
	var _flood_y := 0.0
	var _flood_rects: Array = []

var _views: Array = []
var _i := -1
var _t := 0.0
var _cam: Camera3D
var _hold := 0
var _art: Art

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	for v in _env("VIEWS", "foyer:-30,1.7,30:20,1.6,30").split(";", false):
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
	ms.set("_level", 6)
	ms.set("_typhoon", ty)
	var m: Node = ms.new()
	m.call("_grade", env)
	env.tonemap_exposure *= float(_env("LIFT", "1"))
	if _env("NOFOG", "") == "1":
		env.volumetric_fog_enabled = false
	if _env("NOGLOW", "") == "1":
		env.glow_enabled = false
	if _env("NOSSR", "") == "1":
		env.ssr_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var t1 := Time.get_ticks_msec()
	art.place()
	var t2 := Time.get_ticks_msec()
	current_scene = stage
	art.done()
	if art.has_method("weather"):
		art.call("weather", int(_env("STORM", "4" if ty else "0")))
	if _env("BASE", "") != "":
		var b := float(_env("BASE", "0"))
		art.tell("base_light", Vector3(b, b, b))
	art.tell("flash", float(_env("FLASH", "0")))
	m.free()
	_art = art
	print("BENCH laid in %d ms, drawn in %d (made ready in %d)" % [t2 - t1, Time.get_ticks_msec() - t2, t1 - t0])
	_cam = Camera3D.new()
	_cam.fov = float(_env("FOV", "64"))
	_cam.far = 1600.0
	stage.add_child(_cam)
	_cam.current = true
	if _env("ALL", "") == "1":
		art._seen = PackedInt32Array()
	_aim(0)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	RenderingServer.environment_set_ssr_roughness_quality(int(_env("SSRQ", "1")))
	_t = -float(_env("WAIT", "1"))

func _aim(i: int) -> void:
	_i = i
	_hold = 0
	_cam.look_at_from_position(_views[i][1], _views[i][2])
	if _i > 0 and _env("ALL", "") != "1":
		_art.look_from(_views[i][1])

func _process(delta: float) -> bool:
	_t += delta
	if _t < 0.0 or _art.life._f < _art.life.hold + 3:         # (the rooms' reflections come first)
		return false
	_hold += 1
	if _hold < 20:
		return false
	var im := root.get_texture().get_image()
	im.save_png("res://tools/probes/out/pb_%s.png" % _views[_i][0])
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
