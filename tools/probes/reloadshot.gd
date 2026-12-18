extends SceneTree
# A gun's reload, frozen and photographed (windowed: --resolution 1280x720):
# boots LVL (default 4, the Homestead: daylight on snow) with every gun owned,
# draws GUN (a weapon key: lmg by default), stops its clock, and
# steps the reload to each fraction in U (default 16 of them, 0.03..0.97),
# posing it with the gun's own _animate. DRY=1 is the reload from empty (the
# long one), otherwise the hot swap. Saves one contact sheet,
# out/reload_<dry|hot>.png (4 across, each frame's label burnt in as a bar
# whose length is u), and with EACH=1 every frame whole as out/rl_NN.png.
# CROP=x,y,w,h picks the part of the 1280x720 frame the sheet shows (default
# 232,180,920,540: the frame is 1152 wide). LIVE=1 (headless will do) takes no
# pictures: it runs the reload in its own time, as the game does, with every
# sound and kick, and prints how it ended (the LMG's hand back on its grip).
# The anti-tank rifle (GUN=atrifle): DRY=1 from an open breech, otherwise topped
# up with a round chambered (EXTENDED MAGS); RACK=1 the bolt worked on a round
# left in it. The shotgun (GUN=shotgun): both barrels fired, two shells fed.
# The SMG (GUN=smg): DRY=1 from empty, the charging handle racked.
var _t0 := 0
var _step := 0
var _gun: Node
var _us: Array[float] = []
var _i := 0
var _wait := 0
var _live_at := 0.0      # LIVE: when the reload began (the map can be slow to load)
var _sheet: Image
var _crop := Rect2i(232, 180, 920, 540)
const TILE := Vector2i(430, 250)
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	if OS.get_environment("U") != "":
		for s in OS.get_environment("U").split(",", false):
			_us.append(float(s))
	else:
		for k in 16:
			_us.append(0.03 + 0.94 * float(k) / 15.0)
	if OS.get_environment("CROP") != "":
		var c := OS.get_environment("CROP").split(",")
		_crop = Rect2i(int(c[0]), int(c[1]), int(c[2]), int(c[3]))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	p.set("_hp", 99999.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	match _step:
		0:
			if s > 6.0:
				var a := OS.get_environment("GUN") if OS.get_environment("GUN") != "" else "lmg"
				p.call("_set_weapon_key", a)
				_step = 1
		1:
			# (the swap done and the gun long up: only then is its clock stopped. The
			# player is left running: stopped mid-swap it holds the gun down by your knee.)
			if s > 10.0:
				for w in get_nodes_in_group("weapon"):
					if w.get("active"):
						_gun = w
				if OS.get_environment("LIVE") != "":
					var full := 60 if _gun.get("RD") != null else 5      # (hot: part-spent, whatever the gun)
					_gun.set("_mag", 0 if OS.get_environment("DRY") != "" else full)
					_gun.set("_draw_t", 10.0)                              # (drawn: a reload is refused mid-draw)
					_gun.call("_start_reload")
					print("RELOADSHOT live: reloading %s, hot %s, %.1f s" % [str(_gun.get("_reloading")), str(_gun.get("_reload_hot")), float(_gun.get("_reload_time"))])
					_live_at = s
					_step = 3
					return false
				_gun.set("_draw_t", _gun.get("_draw_time"))   # (drawn, however slow the first frames were)
				_gun.set_physics_process(false)
				p.set_process_input(false)
				p.set_process_unhandled_input(false)
				var rows := int(ceil(float(_us.size()) / 4.0))
				_sheet = Image.create(TILE.x * 4, TILE.y * rows, false, Image.FORMAT_RGB8)
				_step = 2
		2:
			var dry := OS.get_environment("DRY") != ""
			var u := _us[_i]
			var lmg := _gun.get("RD") != null
			_gun.set("_reloading", true)
			if lmg:
				var time := float(_gun.get("RELOAD_DRY") if dry else _gun.get("RELOAD_HOT"))
				var bp: Dictionary = _gun.get("RD") if dry else _gun.get("RH")
				_gun.set("_reload_hot", not dry)
				_gun.set("_reload_time", time)
				_gun.set("_reload_t", u * time)
				_gun.set("_new_belt", u >= float(bp["drop"]))
			elif _gun.get("RELOAD_TWO") != null:
				# (the shotgun: both barrels fired, two shells fed)
				var time := float(_gun.get("RELOAD_TWO"))
				_gun.set("_reload_time", time)
				_gun.set("_reload_t", u * time)
			elif _gun.get("R_SEAT") != null and OS.get_environment("RACK") != "":
				# (the anti-tank rifle, RACK=1: the bolt worked on a round left in it)
				var time := float(_gun.get("RACK_TIME"))
				_gun.set("_reloading", false)
				_gun.set("_mag", 1)
				_gun.set("_open", true)
				_gun.set("_rack_time", time)
				_gun.set("_rack_t", u * time)
			elif _gun.get("R_SEAT") != null:
				# (the anti-tank rifle: DRY=1 from an open breech; otherwise topped up
				# with a round chambered, the bolt left shut: EXTENDED MAGS)
				var time := float(_gun.get("RELOAD_TIME"))
				_gun.set("_mag", 0 if dry else 1)
				_gun.set("_reload_empty", dry)
				_gun.set("_reload_time", time)
				_gun.set("_reload_t", u * time)
			else:
				# (the pistol: from empty its slide is locked back until it is dropped)
				var time := float(_gun.get("RELOAD_EMPTY") if dry else _gun.get("RELOAD_TACTICAL"))
				_gun.set("_reload_empty", dry)
				_gun.set("_mag", 0 if dry else 5)
				_gun.set("_reload_time", time)
				_gun.set("_reload_t", u * time)
				if _gun.get("RE") is Array:
					_gun.set("_dropped", dry and u >= float((_gun.get("RE") as Array)[5]))
			for q in (60 if _wait == 0 else 1):      # (the cant is eased in time: let it arrive)
				if lmg or _gun.get_method_argument_count("_animate") == 2:   # (the LMG's and the SMG's take `held`)
					_gun.call("_animate", 0.016, false)
				else:
					_gun.call("_animate", 0.016)
			_wait += 1
			if _wait >= 4:
				_wait = 0
				var img := get_root().get_texture().get_image()
				if OS.get_environment("EACH") != "":
					img.save_png("res://tools/probes/out/rl_%02d.png" % _i)
				var part := img.get_region(_crop)
				part.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
				part.convert(Image.FORMAT_RGB8)
				# the label: a bar along the top whose length is u, ticked every tenth
				for x in int(float(TILE.x) * u):
					for y in 5:
						part.set_pixel(x, y, Color(1.0, 0.75, 0.2))
				for k in range(1, 10):
					for y in 9:
						part.set_pixel(TILE.x * k / 10, y, Color(1.0, 1.0, 1.0))
				_sheet.blit_rect(part, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * (_i % 4), TILE.y * (_i / 4)))
				_i += 1
				if _i >= _us.size():
					_sheet.save_png("res://tools/probes/out/reload_%s.png" % ("dry" if dry else "hot"))
					print("RELOADSHOT %d frames -> out/reload_%s.png" % [_us.size(), "dry" if dry else "hot"])
					quit()
					return true
		3:
			if s > _live_at + float(_gun.get("_reload_time")) + 1.5:
				var sup: Node3D = _gun.get("_support")
				print("RELOADSHOT live: done. reloading %s, mag %s, hand off its grip by %.4f m, cover %.3f, handle %.3f" % [str(_gun.get("_reloading")), str(_gun.get("_mag")),
					(sup.transform.origin if sup != null else Vector3.ZERO).length(), float((_gun.get("_cover") as Node3D).rotation.x) if _gun.get("_cover") != null else 0.0,
					float((_gun.get("_handle") as Node3D).position.z) if _gun.get("_handle") != null else 0.0])
				quit()
				return true
	return false
