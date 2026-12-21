extends SceneTree
# The story's boss order (env STG the 0-based stage, LVL the map): which boss
# came, and which maps the next-map picker would allow for that stage.
var _t0 := 0
var _m: Node
var _ms: Script

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(OS.get_environment("LVL")))
	_ms.set("_stage", int(OS.get_environment("STG")))
	_ms.set("_story", true)
	_ms.set("_dbg_boss", "auto")
	_ms.set("_debug_run", true)
	_ms.set("_boss_log", [])
	_ms.set("_played", {false: [], true: []})
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 6000:
		return false
	var boss := "none"
	for c in _m.get_children():
		if c.get("is_boss") != null:
			boss = str(c.get_script().resource_path).get_file()
	print("STORYBOSS wave %d on map %d: %s; the map picker allows %s" % [int(_ms.get("_stage")) + 1, int(_ms.get("_level")), boss, _m.call("_map_pool")])
	quit()
	return true
