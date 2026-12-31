extends SceneTree
# Can the garrison's drop shells reach you wherever you stand? (headless, about
# 15 s a map.) They are the only way anyone comes in once you are down (main.gd
# THE DROP SHELLS), so every map has to pass this, plain and typhoon.
# LVL, TYPHOON; you are stood at N (default 60) places over the map (every
# garrison spot and landing ground, thinned evenly) and main asked for a site
# each time: how many have one within RESERVE_POD_DIST, how many only further
# off or nearer (and how far), and NONE, which must be nobody; then the longest
# any one asking took. WORST=n lists the n worst. USED=1 leaves an emptied casing
# on the first site found each time, as a long wave does.
const DropShell = preload("res://scripts/dropshell.gd")
var _m: Node
var _t0 := 0
var _pts: Array = []
var _i := 0
var _near := 0
var _far: Array = []
var _none: Array = []
var _slow := 0.0
var _sites := {}

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	root.add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 2500 or NavigationServer3D.map_get_iteration_id(root.get_world_3d().navigation_map) == 0:
		return false
	var pl := get_first_node_in_group("player") as CollisionObject3D
	if _pts.is_empty():
		for b in get_nodes_in_group("bots"):
			b.remove_from_group("bots")
			b.free()
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		var all: Array = []
		for k in (_m.get("_pools") as Dictionary):
			if k != "gargoyle":
				all.append_array((_m.get("_pools") as Dictionary)[k])
		for s: Array in (_m.get("POD_SITES") as Dictionary).get(int(OS.get_environment("LVL")), []):
			all.append(s[0])
		all.append(pl.global_position)
		all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z + a.x * 0.01 < b.z + b.x * 0.01)
		var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 60
		for i in mini(n, all.size()):
			_pts.append(all[i * all.size() / mini(n, all.size())])
		return false
	for j in 4:
		if _i >= _pts.size():
			return _done()
		var p: Vector3 = _pts[_i]
		_i += 1
		pl.global_position = p
		var t := Time.get_ticks_usec()
		var got: Array = _m.call("_open_pod_sites", pl, 4)
		_slow = maxf(_slow, float(Time.get_ticks_usec() - t) / 1000.0)
		if got.is_empty():
			_none.append(p)
			continue
		var d := (got[0][0] as Vector3).distance_to(p)
		for g: Array in got:
			_sites[(g[0] as Vector3).round()] = true
		if d >= 22.0 and d <= 70.0:
			_near += 1
		else:
			_far.append([d, p, got[0][0]])
	return false

func _done() -> bool:
	_far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("PODCOVER L%s%s: %d places, %d with a site in reach, %d further or nearer (furthest %.0f m), NONE %d; %d sites used; longest search %.1f ms" % [OS.get_environment("LVL"),
		" typhoon" if _m.get("_typhoon") else "", _pts.size(), _near, _far.size(), float(_far[0][0]) if not _far.is_empty() else 0.0, _none.size(), _sites.size(), _slow])
	for p: Vector3 in _none.slice(0, 6):
		print("PODCOVER   none at %s" % str(p.round()))
	for f: Array in _far.slice(0, int(OS.get_environment("WORST"))):
		print("PODCOVER   %.0f m: you at %s, down at %s" % [f[0], str((f[1] as Vector3).round()), str((f[2] as Vector3).round())])
	quit()
	return true
