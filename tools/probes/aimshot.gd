extends SceneTree
# A gun aimed down its sights, photographed (windowed; env GUN key, default
# atrifle, LVL default 4, HIP=1 from the hip instead): its sight picture against
# the screen's centre, out/aim_<gun>.png (a red cross marks the true centre). UPG=key,...
# holds those mods (wu_smg_dual: AKIMBO). K=0.5 photographs it on the way up, as
# the aim passes that (out/aim_<gun>_k.png).
var _t0 := 0
var _step := 0
var _f := 0
var _g: Node

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "4")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	for k in OS.get_environment("UPG").split(",", false):
		(ms.get("_upgrades") as Dictionary)[k] = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p == null or s < 6.0:
		return false
	p.set("_hp", 9999.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	match _step:
		0:
			p.call("_set_weapon_key", _env("GUN", "atrifle"))
			_step = 1
		1:
			if s > 9.0:
				for w in get_nodes_in_group("weapon"):
					if w.get("active"):
						_g = w
				if _env("HIP", "") == "":
					_act("aim", true)
				_step = 2
		2:
			_f += 1
			var part := float(_env("K", "0"))
			if _f > 90 or (part > 0.0 and float(_g.get("_aim")) >= part):
				var img := get_root().get_texture().get_image()
				var c := Vector2i(img.get_width() / 2, img.get_height() / 2)
				for k in range(-12, 13):
					if absi(k) > 3:
						img.set_pixelv(c + Vector2i(k, 0), Color(1, 0, 0))
						img.set_pixelv(c + Vector2i(0, k), Color(1, 0, 0))
				img.save_png("res://tools/probes/out/aim_%s%s.png" % [_env("GUN", "atrifle"), "_hip" if _env("HIP", "") != "" else ("_k" if part > 0.0 else "")])
				print("AIMSHOT %s aim %.2f" % [_env("GUN", "atrifle"), float(_g.get("_aim"))])
				quit()
				return true
	return false
