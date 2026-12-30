extends SceneTree
# The Stronghold alone, up in a few seconds: what fort_art.gd builds, under its
# own sky, light and weather, graded and darkened at the corners as in play,
# with no garrison, player, navmesh or HUD (windowed). STORM=0..4 the run's
# storm (the typhoon's is always 4). VIEWS=name:x,y,z:tx,ty,tz;... FOV (default 64), TY=1 the
# typhoon's, RAIN=0..4 how wet, WAIT seconds before the first picture (default
# 1), LIFT=x the exposure times x, to look into the dark, FLAT=1 even light and
# no fog, to see shapes by, PARTS=castle,land,base only those of it (default
# all). Pictures: out/fb_<name>.png. Prints how long each part took to build,
# its triangles and draws, how many are wound against their normals, and the
# frame's mean brightness.
const Art = preload("res://scripts/fort_art.gd")
const FortKit = preload("res://scripts/fortkit.gd")

# main.gd, asleep but for its fires: what the map's scripts ask of it is its own.
class Stage extends "res://scripts/main.gd":
	func _ready() -> void:
		pass
	func _process(delta: float) -> void:
		_fire_tick(delta)
	func _exit_tree() -> void:
		pass

var _views: Array = []
var _i := -1
var _t := 0.0
var _cam: Camera3D
var _you: Node3D
var _hold := 0
var _art: Art

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	for v in _env("VIEWS", "spawn:-6,-5.8,153:0,6,94").split(";", false):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])

func _initialize() -> void:
	var ty := _env("TY", "0") == "1"
	var stage := Stage.new()
	stage.set("_level", 0)
	stage.set("_typhoon", ty)
	root.add_child(stage)
	stage._build_materials()
	var nav := NavigationRegion3D.new()
	stage.add_child(nav)
	stage._navregion = nav
	var art := Art.new(stage, nav, FortKit.new(nav), ty)
	var env := art.air()
	stage._grade(env)
	env.tonemap_exposure *= float(_env("LIFT", "1"))
	if _env("FLAT", "0") == "1":
		Build.props(env, {fog_enabled = false, volumetric_fog_enabled = false, ambient_light_energy = 1.6})
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	current_scene = stage
	for part in _env("PARTS", "land,castle,base,storm").split(","):
		if (part == "storm" and not ty) or not art.has_method(part):
			continue
		var t0 := Time.get_ticks_msec()
		art.call(part)
		print("BENCH %s in %d ms" % [part, Time.get_ticks_msec() - t0])
	art.rained(int(_env("RAIN", "4" if ty else _env("STORM", "0"))))
	_wound(art.kit)
	art.done()
	_art = art
	_cam = Camera3D.new()
	_cam.fov = float(_env("FOV", "64"))
	_cam.far = 1600.0
	_you = Node3D.new()
	_you.add_to_group("player")
	stage.add_child(_you)
	_you.add_child(_cam)
	_cam.current = true
	_aim(0)
	if _env("FLAT", "0") != "1":
		stage._world_env = we
		stage._add_storm()
	_corners(stage)
	_aim(0)
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_t = -float(_env("WAIT", "1"))

const Build = preload("res://scripts/build.gd")

# Every triangle laid whose face looks the other way from its normals, by what it is made of.
func _wound(kit: RefCounted) -> void:
	var bad := {}
	var by := {}
	var all := 0
	for key: Vector3i in kit.bins:
		var b: RefCounted = kit.bins[key]
		all += b.i.size() / 3
		for q in range(0, b.i.size(), 3):
			var kd := "%d/%d" % [key.x, int(b.u[b.i[q]].x + 0.5)]
			by[kd] = int(by.get(kd, 0)) + 1
		for q in range(0, b.i.size(), 3):
			var i0: int = b.i[q]
			var i1: int = b.i[q + 1]
			var i2: int = b.i[q + 2]
			var g: Vector3 = (b.v[i2] - b.v[i0]).cross(b.v[i1] - b.v[i0])
			if g.length() > 0.0004 and g.dot(b.n[i0] + b.n[i1] + b.n[i2]) < 0.0:
				var id := "%d/%d" % [key.x, int(b.u[i0].x + 0.5)]
				if not bad.has(id):
					bad[id] = [0, b.v[i0]]
				bad[id][0] += 1
	print("BENCH %dk triangles laid; wound wrong: %s" % [all / 1000, str(bad)])
	var ks := by.keys()
	ks.sort_custom(func(p: String, q: String) -> bool: return int(by[p]) > int(by[q]))
	print("BENCH of them (material/kind): ", ", ".join(ks.slice(0, 9).map(func(p: String) -> String: return "%s %dk" % [p, int(by[p]) / 1000])))

func _aim(i: int) -> void:
	_i = i
	_hold = 0
	_you.position = (_views[i][1] as Vector3) - Vector3(0.0, 1.7, 0.0)
	_cam.look_at_from_position(_views[i][1], _views[i][2])

# The dark corners every map has (main.gd `_build_hud`).
func _corners(stage: Node) -> void:
	var g := Gradient.new()
	g.set_offset(0, 0.45)
	g.set_color(0, Color(0.0, 0.0, 0.0, 0.0))
	g.set_offset(1, 1.0)
	g.set_color(1, Color(0.0, 0.0, 0.0, 0.55))
	var t := GradientTexture2D.new()
	Build.props(t, {gradient = g, fill = GradientTexture2D.FILL_RADIAL, fill_from = Vector2(0.5, 0.5), fill_to = Vector2(0.5, 0.0), width = 256, height = 256})
	var r := TextureRect.new()
	r.texture = t
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	var l := CanvasLayer.new()
	stage.add_child(l)
	l.add_child(r)

func _process(delta: float) -> bool:
	_t += delta
	if _t < 0.0:
		_aim(0)          # (nothing is in the tree yet while _initialize runs)
		return false
	_hold += 1
	if _hold < 14:
		return false
	var im := root.get_texture().get_image()
	im.save_png("res://tools/probes/out/fb_%s.png" % _views[_i][0])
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
