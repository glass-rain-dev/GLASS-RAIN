extends SceneTree
# The title screen's backdrop photographed (windowed, --resolution 1280x720):
# env MENU the scene (penthouse, homestead, auditorium; main.gd MENU_SCENES),
# SECS how long after boot (default 8), NOUI=1 hides the menu's layers for a
# clean picture, LEAN=u has the runner on the Auditorium's back wall u seconds
# into drawing his knife (bot.gd _lean) when it is taken, EYE=x,y,z and LOOK=x,y,z move the camera and FOV sets its
# field of view (a framing tried out without an edit). Saves out/menu_<scene>.png and prints when the backdrop
# came up, the frame time then, and how many men stand in it. LOAD=1 also
# photographs the LOADING card shown while the backdrop is built and the game
# warmed up (out/menu_loading.png) and prints when it went, whether the menu
# was up, and what the warm-up took (main.gd `_warm_up`; WARM=0 skips it).
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _done := false
var _up := -1.0
var _hid := 0
var _card := 0
var _card_gone := false

func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", -1)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(delta: float) -> bool:
	if _done:
		return false
	var t := float(Time.get_ticks_msec() - _t0) * 0.001
	var card: CanvasLayer = _m.get("_menu_loading")
	if OS.get_environment("LOAD") == "1":
		if card != null:
			_card += 1
			if _card == 2:
				get_root().get_texture().get_image().save_png(OUT + "menu_loading.png")
				print("MENUSHOT the card up at %.1f s, out/menu_loading.png" % t)
		elif _card > 0 and not _card_gone:
			_card_gone = true
			var menu_up := false
			for c in _m.get_children():
				if c is CanvasLayer and (c as CanvasLayer).layer == 1:
					menu_up = (c as CanvasLayer).visible
			print("MENUSHOT the card gone at %.1f s, the menu up: %s" % [t, str(menu_up)])
			print("MENUSHOT warm-up: %s" % str(_m.get("_warm_report")))
	var cam: Camera3D = _m.get("_menu_cam")
	if cam != null and card == null and _up < 0.0:     # (up once the LOADING card has gone)
		_up = t
		print("MENUSHOT %s up at %.1f s" % [str(_m.get("_menu_scene")), t])
	if cam != null and OS.get_environment("EYE") != "":
		_m.set("_menu_eye", _v3(OS.get_environment("EYE")))
	if cam != null and OS.get_environment("LOOK") != "":
		_m.set("_menu_look", _v3(OS.get_environment("LOOK")))
	if cam != null and OS.get_environment("FOV") != "":
		cam.fov = float(OS.get_environment("FOV"))
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 8.0
	if _up >= 0.0 and OS.get_environment("LEAN") != "" and _hid == 0 and t < _up + secs:
		for b in get_nodes_in_group("bots"):
			if b.has_method("_leans") and b.call("_leans"):
				b.set("_lean_u", float(OS.get_environment("LEAN")))
	if _up < 0.0 or t < _up + secs:
		return false
	if OS.get_environment("NOUI") == "1" and _hid < 3:
		_hid += 1                    # (hidden, then two frames drawn without them)
		for c in _m.get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = false
		return false
	_done = true
	var men := 0
	for b in get_nodes_in_group("bots"):
		men += 1
	var name := str(_m.get("_menu_scene"))
	get_root().get_texture().get_image().save_png(OUT + "menu_" + name + ".png")
	print("MENUSHOT %s: %d in the bots group, frame %.1f ms, out/menu_%s.png" % [name, men, delta * 1000.0, name])
	print("MENUSHOT the update check answered: %s" % str(load("res://scripts/updates.gd").get("_checked")))
	quit()
	return true
