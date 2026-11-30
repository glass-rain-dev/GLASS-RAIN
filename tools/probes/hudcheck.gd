extends SceneTree
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _step := 0
var _g: Node
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 0); ms.set("_stage", 0); ms.set("_dbg_boss", "none")
	ms.set("_owned", {"pistol": true, "smg": true}); ms.set("_saved_weapon", "smg"); ms.set("_saved_ammo", {})
	ms.set("_upgrades", {"adrenaline": true, "adrenaline_2": true, "strider": true, "aegis": true, "aegis_2": true, "aegis_3": true, "fuse": true})
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	p.set("_hp", 150.0)
	if _step == 0 and t > 9.0:
		for b in get_nodes_in_group("bots"):
			(b as Node).queue_free()
		p.set("_adren_n", 6); p.set("_adren_t", 9.0)
		for w in (p.get("_weapons") as Array):
			if (w as Node).get_script() == load("res://scripts/smg.gd"):
				_g = w
		_g.set("_mag", 3)
		_g.call("_start_reload")
		print("HUD reloading: '%s'" % str((_g.get("_ammo_label")).get("text")))
		_g.call("add_reserve", 30)
		print("HUD after a pack mid-reload: '%s' | rush (fire rate & reload) %.2f, damage out x%.2f" % [str((_g.get("_ammo_label")).get("text")), float(load("res://scripts/main.gd").get("_rush")), float(p.call("damage_mult"))])
		_step = 1
		_t0 = Time.get_ticks_msec()
	elif _step == 1 and t > 0.4:
		get_root().get_texture().get_image().save_png(OUT + "hud_patch.png")
		print("HUD shot")
		quit()
	return false
