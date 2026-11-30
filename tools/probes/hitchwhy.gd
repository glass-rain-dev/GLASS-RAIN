extends SceneTree
# What happens on a long frame (windowed; env LVL, STG default 3, SECS default
# 24, OVER ms default 80)? Boots the map with its garrison and the player held
# alive, and for every frame over OVER prints when, how long, and what changed
# since the frame before: soldiers, nodes, objects drawn, and the pipelines the
# renderer had to compile (Performance's PIPELINE_COMPILATIONS_*: a shader met
# for the first time).
var _m: Node
var _t0 := 0
var _last := 0
var _prev := {}
var _mons := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "1")))
	ms.set("_stage", int(_env("STG", "3")))
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	for n in ["PIPELINE_COMPILATIONS_CANVAS", "PIPELINE_COMPILATIONS_MESH", "PIPELINE_COMPILATIONS_SURFACE", "PIPELINE_COMPILATIONS_DRAW", "PIPELINE_COMPILATIONS_SPECIALIZATION"]:
		if ClassDB.class_has_integer_constant("Performance", n):
			_mons[n.replace("PIPELINE_COMPILATIONS_", "pc_").to_lower()] = ClassDB.class_get_integer_constant("Performance", n)
	_mons["nodes"] = Performance.OBJECT_NODE_COUNT
	_mons["drawn"] = Performance.RENDER_TOTAL_OBJECTS_IN_FRAME

func _snap() -> Dictionary:
	var d := {"bots": get_nodes_in_group("bots").size()}
	for k in _mons:
		d[k] = int(Performance.get_monitor(_mons[k]))
	return d

func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	var t := float(now - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 9999.0)
	var s := _snap()
	if _last > 0 and t > 6.0:
		var dt := now - _last
		if dt > int(_env("OVER", "80")):
			var ch := ""
			for k in s:
				if _prev.has(k) and s[k] != _prev[k]:
					ch += " %s %d->%d" % [k, _prev[k], s[k]]
			print("HITCH L%s at %.1f s: %d ms;%s" % [_env("LVL", "1"), t, dt, ch])
	_prev = s
	_last = now
	if t > float(_env("SECS", "24")):
		print("HITCH done")
		quit()
		return true
	return false
