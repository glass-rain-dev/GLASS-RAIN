extends SceneTree
# Who is in the group "bots" (headless; LVL, STG, AT seconds in, default 30):
# the living on foot, the drones, the dead (corpses stay in the group), and
# what a wave keeps alive at once, every 5 s from boot to AT.
var _t0 := 0
var _next := 5.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 10)
	ms.set("_stage", (int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 14) - 1)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 99999.0)
	if t >= _next:
		_next += 5.0
		var alive := 0
		var drones := 0
		var dead := 0
		for b in get_nodes_in_group("bots"):
			if bool(b.get("_dead")):
				dead += 1
			elif b.get("is_gargoyle") == true:
				drones += 1
			else:
				alive += 1
		print("CENSUS %4.0f s  on foot %3d  drones %2d  dead %3d  (group %d)" % [t, alive, drones, dead, get_nodes_in_group("bots").size()])
	if t > (float(OS.get_environment("AT")) if OS.get_environment("AT") != "" else 30.0):
		quit()
		return true
	return false
