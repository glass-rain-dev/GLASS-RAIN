extends SceneTree
# Boots one map (env LVL, STAGE) headless and reports when it is built and its
# navmesh is up, and how many enemies it spawned. Run it per map to smoke-test
# a change: any SCRIPT ERROR / ERROR lines come out on the console with it.
# KINDS=1 also prints the garrison counted by kind.
var _t0 := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_t0 = Time.get_ticks_msec()
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if not has_meta("built") and get_first_node_in_group("player") != null:
		set_meta("built", s)
	var map := get_root().get_world_3d().navigation_map
	if has_meta("built") and NavigationServer3D.map_get_iteration_id(map) > 0 and not has_meta("nav"):
		set_meta("nav", s)
	if has_meta("nav") and s > float(get_meta("nav")) + 2.0:
		print("BOOT L%s ok: built %.1f s, navmesh %.1f s, %d enemies" % [OS.get_environment("LVL"), float(get_meta("built")), float(get_meta("nav")), get_nodes_in_group("bots").size()])
		if OS.get_environment("KINDS") != "":
			var n := {}
			for b in get_nodes_in_group("bots"):
				var k := "rifle"
				for f in ["is_brute", "is_runner", "is_gargoyle", "is_warden", "is_sniper", "is_signaller", "is_artillery", "is_sentry", "is_elite", "is_subop", "is_minelayer", "is_erilim"]:
					if b.get(f) == true:
						k = f.substr(3)
				if b.get("is_brute") == true and b.get("is_elite") == true:
					k = "elite_brute"
				n[k] = int(n.get(k, 0)) + 1
			print("BOOT kinds ", n)
		quit()
		return true
	if s > 60.0:
		print("BOOT L%s TIMEOUT (built %s)" % [OS.get_environment("LVL"), str(has_meta("built"))])
		quit()
		return true
	return false
