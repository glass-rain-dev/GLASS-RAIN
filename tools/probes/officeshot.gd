extends SceneTree
# The title's office (main.gd `_menu_office`, magdelaine.gd `live`) watched
# (windowed, --resolution 1280x720 --audio-driver Dummy): Magdelaine at her
# desk, her first play with the cradle brought on MAG_PLAY s after the title
# comes up (default 1). SHOTS=s,s,... photographs the scene that long after
# the title came up, out/office_<s>.png; CROP=x,y,w,h cuts each to that
# rectangle of the screen (2x up); NOUI=1 hides the menu. EYE, LOOK, FOV as
# menushot.gd. Every quarter second it prints what she is doing, where her
# right wrist is against where the play wants it (her reach: off by more
# than a centimetre or so, her hand will miss the ball), the end balls'
# angles, and each knock of the cradle with what it kept. SECS how long to
# watch (default the last shot + 1).
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _mag: Node
var _up := -1.0
var _shots: Array = []
var _hid := false
var _next_log := 0.0
var _last_amp := -1.0
var _knocks := 0
var _worst := 0.0

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	OS.set_environment("MENU", "office")
	if OS.get_environment("MAG_PLAY") == "":
		OS.set_environment("MAG_PLAY", "1")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", -1)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()
	for s in OS.get_environment("SHOTS").split(",", false):
		_shots.append(float(s))
	_shots.sort()

func _process(_delta: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) * 0.001
	var cam: Camera3D = _m.get("_menu_cam")
	if cam == null or _m.get("_menu_loading") != null:
		return false
	if _up < 0.0:
		_up = t
		for n in get_nodes_in_group("menu_live"):
			_mag = n
		print("OFFICE up at %.1f s, Magdelaine %s" % [t, "found" if _mag != null else "MISSING"])
	if OS.get_environment("EYE") != "":
		_m.set("_menu_eye", _v3(OS.get_environment("EYE")))
	if OS.get_environment("LOOK") != "":
		_m.set("_menu_look", _v3(OS.get_environment("LOOK")))
	if OS.get_environment("FOV") != "":
		cam.fov = float(OS.get_environment("FOV"))
	if OS.get_environment("NOUI") == "1" and not _hid:
		_hid = true
		for c in _m.get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = false
	var at := t - _up
	if _mag != null:
		_watch(at)
	if not _shots.is_empty() and at >= float(_shots[0]):
		var s: float = _shots.pop_front()
		var img := get_root().get_texture().get_image()
		var crop := OS.get_environment("CROP")
		if crop != "":
			var c := crop.split(",")
			img = img.get_region(Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3])))
			img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_LANCZOS)
		var name := "office_%.1f.png" % s
		img.save_png(OUT + name)
		print("OFFICE shot at %.1f s: out/%s" % [s, name])
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else (float(OS.get_environment("SHOTS").split(",")[-1]) + 1.0 if OS.get_environment("SHOTS") != "" else 16.0)
	if at >= secs:
		print("OFFICE done: %d knocks, her wrist at worst %.3f m off the play's mark" % [_knocks, _worst])
		quit()
	return false

func _watch(at: float) -> void:
	var act: Dictionary = _mag.get("_act")
	var cr: Dictionary = _mag.get("_cr")
	var amp := float(cr.get("amp", -1.0))
	if amp != _last_amp and amp > 0.0 and _last_amp > 0.0:
		_knocks += 1
		print("OFFICE  %.2f knock %d, the swing now %.3f rad%s" % [at, _knocks, amp, "  (the five together from here)" if float(cr.get("all", -1.0)) >= 0.0 else ""])
	_last_amp = amp
	var sk: Skeleton3D = _mag.get("_sk")
	var wrist := sk.get_bone_global_pose(6).origin       # (B_RHAND)
	var want := Vector3.INF
	var what := "still"
	if act.has("play"):
		what = "play"
		var k: Array = _mag.call("_key_at", float(_mag.get("_t")) - float(act["t0"]))
		want = k[0]
		_worst = maxf(_worst, wrist.distance_to(want))
	elif act.has("shift"):
		what = "shift"
	if at < _next_log:
		return
	_next_log = at + 0.25
	var balls: Array = _mag.get("_balls")
	var line := "OFFICE  %.2f %-5s wrist %s" % [at, what, str(wrist.snapped(Vector3.ONE * 0.001))]
	if want != Vector3.INF:
		line += " off %.3f" % wrist.distance_to(want)
	line += "  balls %.2f %.2f" % [(balls[0] as Node3D).rotation.z, (balls[4] as Node3D).rotation.z]
	print(line)
