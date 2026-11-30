extends SceneTree
# The map's no-spawn places (main.gd _no_spawn), and whether AT="x,y,z" is in one (LVL).
var _m: Node
var _t0 := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 3000:
		return false
	var p := OS.get_environment("AT").split(",")
	var at := Vector3(float(p[0]), float(p[1]), float(p[2]))
	print("NOSPAWN places: %s" % str(_m.get("_no_spawn")))
	print("NOSPAWN %s in one: %s" % [str(at), str(_m.call("_no_spawn_at", at))])
	quit()
	return true
