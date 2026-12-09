extends SceneTree
# ADRENALINE across maps (windowed, --resolution 1280x720): boots LVL (default
# 0) with ADRENALINE at TIER (default 2) and Main._saved_adren = STACKS stacks
# with SECS seconds left, as if carried from the last map; prints what the
# player picked up and, 3 s on, what is left (it should have run down 3 s and
# kept its stacks), then photographs the countdown over the health
# (out/adren_hud.png). MENU=1 instead boots the title screen, opens PATCH NOTES
# and photographs it (out/notes.png).
# WISH=1..3 holds DEATH WISH at that tier as well, at HPK (default 0.4) of your
# health with KITS medkits (default 1): its count is printed and photographed
# with the rest (STACKS=0 for it alone).
var _t0 := 0
var _step := 0
var _p: Node
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	if OS.get_environment("MENU") != "":
		ms.set("_level", -1)
	else:
		ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
		ms.set("_stage", 0)
		ms.set("_dbg_boss", "none")
		ms.set("_debug_run", true)
		var t := int(OS.get_environment("TIER")) if OS.get_environment("TIER") != "" else 2
		var up := {"adrenaline": true}
		if t >= 2: up["adrenaline_2"] = true
		if t >= 3: up["adrenaline_3"] = true
		var wt := int(OS.get_environment("WISH")) if OS.get_environment("WISH") != "" else 0
		if wt >= 1: up["berserker"] = true
		if wt >= 2: up["berserker_2"] = true
		if wt >= 3: up["berserker_3"] = true
		ms.set("_upgrades", up)
		var n := float(OS.get_environment("STACKS")) if OS.get_environment("STACKS") != "" else 6.0
		var s := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 37.0
		ms.set("_saved_adren", Vector2(n, s))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	if OS.get_environment("MENU") != "" and current_scene != null and current_scene.get("_menu_loading") != null:
		_t0 = Time.get_ticks_msec()          # (from the LOADING card's going: main.gd `_warm_up`)
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if OS.get_environment("MENU") != "":
		if s > 5.0 and _step == 0:
			for b in get_root().find_children("*", "Button", true, false):
				if (b as Button).text == "PATCH NOTES":
					(b as Button).pressed.emit()
			_step = 1
		elif _step >= 1 and _step < 5:
			_step += 1
		elif _step == 5:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/notes.png")
			print("ADREN notes shot")
			quit()
			return true
		return false
	if _p == null:
		_p = get_first_node_in_group("player")
		if _p == null:
			return false
		print("ADREN on arrival: %d stacks, %.1f s left" % [int(_p.get("_adren_n")), float(_p.get("_adren_t"))])
		_t0 = Time.get_ticks_msec()
		return false
	if OS.get_environment("WISH") != "":
		_p.set("_hp", float(_p.get("_hp_max")) * (float(OS.get_environment("HPK")) if OS.get_environment("HPK") != "" else 0.4))
		_p.set("_medkits", int(OS.get_environment("KITS")) if OS.get_environment("KITS") != "" else 1)
	else:
		_p.set("_hp", 99999.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	if s > 3.0 and _step == 0:
		var ms: Script = load("res://scripts/main.gd")
		print("ADREN 3 s on: %d stacks, %.1f s left; carried %s" % [int(_p.get("_adren_n")), float(_p.get("_adren_t")), str(ms.get("_saved_adren"))])
		print("ADREN hud: %s" % (_p.get("_adren_ui") as Label).text)
		print("ADREN wish: %s (shown %s)" % [(_p.get("_wish_ui") as Label).text, str((_p.get("_wish_ui") as Label).visible)])
		if DisplayServer.get_name() != "headless":
			get_root().get_texture().get_image().save_png("res://tools/probes/out/adren_hud.png")
		quit()
		return true
	return false
