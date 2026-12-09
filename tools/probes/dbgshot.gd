extends SceneTree
# Photos of the debug deploy panel (run windowed: --resolution 1280x720): boots
# the title screen, opens DEBUG MENU, and shoots it at the top and scrolled to
# the bottom. Env PERKS=key:tier,... sets perk tiers first (to see the STORY
# limit grey things out); DEPLOY=1 then presses DEPLOY and prints what the run
# was handed. Files: tools/probes/out/dbg_top.png, dbg_bottom.png.
var _t0 := 0
var _step := 0
var _scroll: ScrollContainer
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", -1)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	if current_scene != null and current_scene.get("_menu_loading") != null:
		_t0 = Time.get_ticks_msec()          # (from the LOADING card's going: main.gd `_warm_up`)
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if s < 6.0:
		return false
	match _step:
		0:
			for b in get_root().find_children("*", "Button", true, false):
				if (b as Button).text == "DEBUG MENU":
					(b as Button).pressed.emit()
			var m := current_scene
			for pair in OS.get_environment("PERKS").split(",", false):
				var kv := pair.split(":")
				var segs: Dictionary = (m.get("_dbg_ui") as Dictionary)["perks"]
				m.call("_dbg_seg_set", segs[kv[0]], int(kv[1]))
			for n in get_root().find_children("*", "ScrollContainer", true, false):
				if (n as Control).is_visible_in_tree():
					_scroll = n
			_step = 1
		1, 2, 3:
			_step += 1
		4:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/dbg_top.png")
			if _scroll:
				_scroll.scroll_vertical = 100000
			_step = 5
		5, 6, 7:
			_step += 1
		8:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/dbg_bottom.png")
			if OS.get_environment("DEPLOY") != "":
				# what DEPLOY hands the run (read before the scene reloads)
				current_scene.call("_debug_deploy")
				var ms: Script = load("res://scripts/main.gd")
				var up: Array = (ms.get("_upgrades") as Dictionary).keys()
				up.sort()
				print("DBGDEPLOY owned ", ms.get("_owned"), " story ", ms.get("_story"))
				print("DBGDEPLOY upgrades ", up)
			print("DBGSHOT done")
			quit()
			return true
	return false
