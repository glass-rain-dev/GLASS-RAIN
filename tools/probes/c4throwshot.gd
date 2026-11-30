extends SceneTree
# The C4 throw, frozen and photographed (windowed: --resolution 1280x720): boots
# LVL (default 4) with GUN (default rifle) drawn, stops the player and the gun,
# and poses the throw (player.gd _c4_anim_update) at each time in T (default 8
# of them through C4_ANIM). One contact sheet, out/c4throw.png, 4 across, each
# frame's time burnt in as a bar along its top.
var _t0 := 0
var _step := 0
var _p: Node
var _ts: Array[float] = []
var _i := 0
var _wait := 0
var _sheet: Image
const TILE := Vector2i(400, 225)

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "rifle": true, "atrifle": true})
	ms.set("_saved_c4", 3)
	if OS.get_environment("T") != "":
		for s in OS.get_environment("T").split(",", false):
			_ts.append(float(s))
	else:
		for k in 8:
			_ts.append(0.06 + 0.075 * float(k))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player")
	if _p == null:
		return false
	_p.set("_hp", 99999.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	match _step:
		0:
			if s > 6.0:
				_p.call("_set_weapon_key", OS.get_environment("GUN") if OS.get_environment("GUN") != "" else "rifle")
				_step = 1
		1:
			if s > 10.0:
				for w in get_nodes_in_group("weapon"):
					if w.get("active"):
						w.set("_draw_t", w.get("_draw_time"))
						w.set_physics_process(false)
				_p.set_physics_process(false)
				_sheet = Image.create(TILE.x * 4, TILE.y * int(ceil(float(_ts.size()) / 4.0)), false, Image.FORMAT_RGB8)
				_step = 2
		2:
			if _wait == 0:
				_p.set("_c4_anim", maxf(_ts[_i] - 0.001, 0.0))
				_p.set("_c4_thrown", _ts[_i] > float(_p.get("C4_RELEASE")))
				_p.call("_c4_anim_update", 0.001)
			_wait += 1
			if _wait >= 4:
				_wait = 0
				var img := get_root().get_texture().get_image()
				if OS.get_environment("FULL") != "":
					img.save_png("res://tools/probes/out/c4throw_%d.png" % _i)
				img.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				var u := _ts[_i] / float(_p.get("C4_ANIM"))
				for x in int(float(TILE.x) * u):
					for y in 5:
						img.set_pixel(x, y, Color(1.0, 0.75, 0.2))
				_sheet.blit_rect(img, Rect2i(Vector2i.ZERO, TILE), Vector2i(TILE.x * (_i % 4), TILE.y * (_i / 4)))
				_i += 1
				if _i >= _ts.size():
					_sheet.save_png("res://tools/probes/out/c4throw.png")
					print("C4THROW %d frames -> out/c4throw.png" % _ts.size())
					quit()
					return true
	return false
