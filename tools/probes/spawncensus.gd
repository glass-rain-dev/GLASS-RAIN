extends SceneTree
# Who a wave spawns, map by map: every combat map built at waves 1, 6 (twice,
# to compare two rolls of the same wave) and 12, in the story (so wave 6 is an
# ordinary wave), counting the garrison by kind and fingerprinting where they
# stood.
const MAPS := [0, 1, 2, 4, 5, 6, 8, 9, 10]
const RUNS := [[0, "a"], [5, "a"], [5, "b"], [5, "c"], [11, "a"]]
var _ms: Script
var _m: Node
var _i := 0
var _t0 := 0

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_story", true)
	_ms.set("_dbg_boss", "none")
	_next()

func _job() -> Array:
	return [MAPS[_i / RUNS.size()], RUNS[_i % RUNS.size()]]

func _next() -> void:
	if _m != null:
		_m.queue_free()
		_m = null
	if _i >= MAPS.size() * RUNS.size():
		quit()
		return
	var j := _job()
	_ms.set("_level", j[0])
	_ms.set("_stage", int(j[1][0]))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _kind(b: Node) -> String:
	var s := b.get_script() as Script
	if s != null and s.resource_path.ends_with("mangler.gd"):
		return "mangler"
	for k in ["is_brute", "is_runner", "is_gargoyle", "is_warden", "is_sniper", "is_signaller", "is_artillery", "is_sentry"]:
		if b.get(k) == true:
			return k.substr(3)
	return "rifle"

func _process(_d: float) -> bool:
	if _m == null:
		return false
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 150.0)
	if Time.get_ticks_msec() - _t0 < 1500:
		return false
	var counts := {}
	var spots := []
	var total := 0
	for b in get_nodes_in_group("bots"):
		var k := _kind(b)
		counts[k] = int(counts.get(k, 0)) + 1
		total += 1
		var q := (b as Node3D).global_position
		spots.append("%d,%d" % [roundi(q.x), roundi(q.z)])
	spots.sort()
	var keys := counts.keys()
	keys.sort()
	var line := ""
	for k in keys:
		line += "%s %d  " % [k, counts[k]]
	var j := _job()
	var pl: Dictionary = _m.get("_muster_plan")
	print("CENSUS map %2d wave %2d%s  %-8s %-5s %-5s budget %5.1f  on map %2d +%d held | %s" % [j[0], int(j[1][0]) + 1, j[1][1], pl.get("theme", "?"), pl.get("mood", "?"), pl.get("spread", "?"), float(pl.get("budget", 0.0)), total, (pl.get("reserve", []) as Array).size(), line])
	_i += 1
	_next()
	return false
