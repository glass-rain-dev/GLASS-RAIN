extends SceneTree
# Photos of the debug deploy panel (run windowed: --resolution 1280x720): boots
# the title screen, opens DEBUG MENU, and shoots it at the top and scrolled to
# the bottom. Env PERKS=key:tier,... sets perk tiers first (to see the STORY
# limit grey things out); ROUND=n sets the wave, BOSS=key the boss (auto, none,
# random, badman, ...), MAP=i the map list's entry (0 AUTO, the default);
# KITS=n,... moves the medkit slider to each in turn with MEDICAL EXPERT put
# on, off and on again after it, printing it each time;
# DEPLOY=1 then presses DEPLOY and prints what the run was handed, the map and
# typhoon too; TALLY=n first asks AUTO for a map n times at that wave and boss
# and counts what it gave. Files: tools/probes/out/dbg_top.png, dbg_bottom.png.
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
			var ui: Dictionary = m.get("_dbg_ui")
			if OS.get_environment("ROUND") != "":
				(ui["round"] as HSlider).value = int(OS.get_environment("ROUND"))
			if OS.get_environment("BOSS") != "":
				var choices: Array = (load("res://scripts/main.gd") as Script).get_script_constant_map()["BOSS_CHOICES"]
				for i in choices.size():
					if choices[i][1] == OS.get_environment("BOSS"):
						(ui["boss"] as OptionButton).select(i)
			if OS.get_environment("MAP") != "":
				(ui["level"] as OptionButton).select(int(OS.get_environment("MAP")))
			var ks: HSlider = ui["kits"]
			print("DBGSHOT medkits %d of %d" % [int(ks.value), int(ks.max_value)])
			for v in OS.get_environment("KITS").split(",", false):
				ks.value = int(v)
				var line := "set to %s: %d of %d" % [v, int(ks.value), int(ks.max_value)]
				for on in [1, 0, 1]:
					m.call("_dbg_seg_set", ui["perks"]["medic"], on)
					m.call("_dbg_limits")
					line += ", MEDICAL EXPERT %s: %d of %d" % ["on" if on else "off", int(ks.value), int(ks.max_value)]
				print("DBGSHOT medkits ", line)
			print("DBGSHOT map entry %d: %s" % [(ui["level"] as OptionButton).selected, (ui["level"] as OptionButton).get_item_text((ui["level"] as OptionButton).selected)])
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
				var ui: Dictionary = current_scene.get("_dbg_ui")
				var round_n := int((ui["round"] as HSlider).value)
				var bkey: String = (load("res://scripts/main.gd") as Script).get_script_constant_map()["BOSS_CHOICES"][(ui["boss"] as OptionButton).selected][1]
				var names: Dictionary = (load("res://scripts/main.gd") as Script).get_script_constant_map()["MAP_NAMES"]
				var n := int(OS.get_environment("TALLY")) if OS.get_environment("TALLY") != "" else 0
				if n > 0:
					var count := {}
					for i in n:
						var got: Array = current_scene.call("_dbg_auto_map", bkey, round_n)
						var k := str(names[int(got[0])]) + (" - TYPHOON" if bool(got[1]) else "")
						count[k] = int(count.get(k, 0)) + 1
					print("DBGDEPLOY tally wave %d boss %s over %d: %s" % [round_n, bkey, n, count])
				current_scene.call("_debug_deploy")
				var ms: Script = load("res://scripts/main.gd")
				var up: Array = (ms.get("_upgrades") as Dictionary).keys()
				up.sort()
				print("DBGDEPLOY owned ", ms.get("_owned"), " story ", ms.get("_story"))
				print("DBGDEPLOY upgrades ", up)
				print("DBGDEPLOY medkits ", ms.get("_saved_kits"))
				print("DBGDEPLOY wave %d boss %s map %s typhoon %s" % [int(ms.get("_stage")) + 1, ms.get("_dbg_boss"), names.get(int(ms.get("_level")), ms.get("_level")), ms.get("_typhoon")])
			print("DBGSHOT done")
			quit()
			return true
	return false
