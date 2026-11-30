extends SceneTree
# The SubOperatives' bars (windowed): boots LVL (default 0) at wave STG+1
# (default 18) with SUBOPS (default 4, SUBOPS_DROWNED default 2) set down,
# holds you unkillable, prints each one's name and health, puts HURT (default
# 0.35) of his health on the first two, and photographs it to out/subopbars.png.
var _t0 := 0
var _shot := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 18)
	ms.set("_dbg_boss", "none")
	if OS.get_environment("SUBOPS") == "":
		OS.set_environment("SUBOPS", "4")
	if OS.get_environment("SUBOPS_DROWNED") == "":
		OS.set_environment("SUBOPS_DROWNED", "2")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	p.set("_hp", 99999.0)
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > 7.0 and not _shot:
		_shot = true
		var subs := get_nodes_in_group("bots").filter(func(b: Node) -> bool: return b.get("is_subop") == true)
		var hurt := float(OS.get_environment("HURT")) if OS.get_environment("HURT") != "" else 0.35
		for i in subs.size():
			var b: Node = subs[i]
			print("SOBAR %s%s: hp %.0f of %.0f" % ["drowned " if b.get("drowned") else "", b.get_meta("so_name", "?"), float(b.get("_hp")), float(b.get("_hp_max"))])
			if i < 2:
				b.set("_hp", float(b.get("_hp")) * (1.0 - hurt * float(i + 1)))
	if _shot and t > 7.6:
		get_root().get_texture().get_image().save_png("res://tools/probes/out/subopbars.png")
		print("SOBAR saved out/subopbars.png")
		quit()
		return true
	return false
