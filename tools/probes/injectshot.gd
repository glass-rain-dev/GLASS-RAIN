extends SceneTree
# A medkit used (player.gd THE MEDKIT, injector.gd).
# Windowed (--resolution 1280x720): boots LVL (default 8) with GUN (default
# rifle) drawn, stops the player and the gun, and poses the injection at each
# time in AT (default 8 through it): one contact sheet, out/inject.png, 4 across;
# FULL=1 each picture whole as well, out/inject_<n>.png.
# Headless, with --fixed-fps 60: the real key pressed with the health at 60, the
# trigger, the melee and C4 held down through it: when the health came, when it
# was over, and WRONG for a round, a blow or a charge let go in it, or a kit
# spent for nothing. ACT=2 the sword. GUNS=rifle,pistol,... each in turn.
var _t0 := 0
var _step := 0
var _p: Node
var _ts: Array[float] = []
var _i := 0
var _wait := 0
var _sheet: Image
var _guns: PackedStringArray
var _g := 0
var _n := 0
var _was := {}
const TILE := Vector2i(640, 360)

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "rifle": true, "smg": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	ms.set("_saved_kits", 5)
	ms.set("_saved_c4", 3)
	_guns = (OS.get_environment("GUNS") if OS.get_environment("GUNS") != "" else "rifle,pistol,smg,shotgun,lmg,launcher,atrifle").split(",")
	if OS.get_environment("AT") != "":
		for s in OS.get_environment("AT").split(",", false):
			_ts.append(float(s))
	else:
		_ts = [0.06, 0.14, 0.24, 0.36, 0.42, 0.55, 0.74, 0.88]
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _gun() -> Node:
	for w in get_nodes_in_group("weapon"):
		if w.get("active"):
			return w
	return null

func _key(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player")
	if _p == null or s < 4.0:
		return false
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	return _shoot(s) if DisplayServer.get_name() != "headless" else _play()

func _shoot(s: float) -> bool:
	match _step:
		0:
			_p.set("_hp", 99999.0)
			_p.call("_set_weapon_key", OS.get_environment("GUN") if OS.get_environment("GUN") != "" else "rifle")
			_step = 1
		1:
			if s > 7.0:
				var w := _gun()
				w.set("_draw_t", w.get("_draw_time"))
				w.set_physics_process(false)
				_p.set_physics_process(false)
				_p.set("_hp", 60.0)
				_p.set("_inj_want", 0.3)
				_p.call("_inject_update", 0.0001)
				_sheet = Image.create(TILE.x * 4, TILE.y * int(ceil(float(_ts.size()) / 4.0)), false, Image.FORMAT_RGB8)
				_step = 2
		2:
			if _wait == 0:
				_p.set("_inj_t", _ts[_i] - 0.0001)
				_p.call("_inject_update", 0.0001)
			_wait += 1
			if _wait >= 4:
				_wait = 0
				var img := get_root().get_texture().get_image()
				if OS.get_environment("FULL") != "":
					img.save_png("res://tools/probes/out/inject_%d.png" % _i)
				img.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				_sheet.blit_rect(img, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * (_i % 4), TILE.y * (_i / 4)))
				_i += 1
				if _i >= _ts.size():
					_sheet.save_png("res://tools/probes/out/inject.png")
					print("INJECT %d pictures -> out/inject.png" % _ts.size())
					quit()
					return true
	return false

func _state() -> Dictionary:
	var g := _gun()
	return {"mag": g.get("_mag"), "swing": float(_p.get("_melee_t")) >= 0.0, "c4": _p.get("_c4"), "kits": _p.get("_medkits"), "hp": float(_p.get("_hp")), "throw": float(_p.get("_c4_anim")) >= 0.0}

func _play() -> bool:
	_n += 1
	match _step:
		0:
			if _g >= _guns.size():
				print("INJECT done")
				quit()
				return true
			_p.call("_set_weapon_key", _guns[_g])
			_p.set("_hp", 60.0)
			_p.set("_medkits", 3)
			_n = 0
			_step = 1
		1:
			if _n == 90:
				_was = _state()
				_key("heal", true)
			if _n == 91:
				for a: String in ["fire", "melee", "c4", "reload"]:
					_key(a, true)
			if _n == 93:
				_key("c4", false)          # (a tap of it: a throw)
				_key("heal", false)
			if _n > 91:
				var now := _state()
				var t := float(_p.get("_inj_t"))
				if now["hp"] > _was["hp"] and not _was.has("at"):
					_was["at"] = _n - 90
				if t >= 0.0:
					for k: String in ["mag", "swing", "c4", "throw"]:
						if now[k] != _was[k]:
							print("INJECT WRONG %s: %s in it (%s, was %s)" % [_guns[_g], k, str(now[k]), str(_was[k])])
							_was[k] = now[k]
				elif _n > 95:
					print("INJECT %s: health at %d ticks (%.0f -> %.0f), over at %d, kits %d -> %d" % [_guns[_g], int(_was.get("at", -1)), _was["hp"], now["hp"], _n - 90, _was["kits"], now["kits"]])
					for a: String in ["fire", "melee", "reload"]:
						_key(a, false)
					_n = 0
					_step = 2
		2:
			if _n == 50:
				var now := _state()
				print("INJECT %s after: rounds %d (was %d)" % [_guns[_g], now["mag"], _was["mag"]])
				_g += 1
				_step = 0
	return false
