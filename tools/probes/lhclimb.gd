extends SceneTree
# The Shoreline's lighthouse climbed (headless; env STG default 10, SECS
# default 60, AT=x,y,z where you stand, unkillable and still, default its top
# landing, where no one outside can see you; EVERY s between lines, default 4).
# Every EVERY s: the men inside the tower (in its shaft, by storey: every 5 m
# up) and on its gallery, and how many of those are crawling blind (under
# 0.6 m/s over the last second, not seeing you). At the end, each man who went
# in: the highest he got, his time inside, how much of it crawling, and where
# he is; and how many reached you.
const AXIS := Vector3(-48.0, 13.3, 60.5)
var _t0 := 0
var _p: Node3D = null
var _last := {}
var _speed := {}
var _in_t := {}
var _crawl_t := {}
var _top := {}
var _tick := 0.0
var _print := 0.0
var _at := Vector3(-48.0, 37.3, 58.5)
var _done := false

func _initialize() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 8)
	ms.set("_stage", int(_env("STG", "10")))
	ms.set("_dbg_boss", "none")
	var a := _env("AT", "").split(",", false)
	if a.size() == 3:
		_at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _r(p: Vector3) -> float:
	return Vector2(p.x - AXIS.x, p.z - AXIS.z).length()

func _inside(p: Vector3) -> bool:
	return _r(p) < 3.6 and p.y > AXIS.y + 0.2

func _on_gallery(p: Vector3) -> bool:
	return _r(p) < 6.6 and p.y > AXIS.y + 21.0

func _process(delta: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	_p.global_position = _at
	(_p as CharacterBody3D).velocity = Vector3.ZERO
	if t < 8.0:
		return false
	var men: Array = []
	for b in get_nodes_in_group("bots"):
		if b.get("_dead") != true and b.get("is_gargoyle") != true and b.get("is_boss") != true:
			men.append(b)
	_tick += delta
	if _tick >= 1.0:
		for b in men:
			var pos := (b as Node3D).global_position
			if _last.has(b):
				_speed[b] = pos.distance_to(_last[b]) / _tick
			_last[b] = pos
			if _inside(pos) or _on_gallery(pos):
				_in_t[b] = float(_in_t.get(b, 0.0)) + _tick
				_top[b] = maxf(float(_top.get(b, 0.0)), pos.y - AXIS.y)
				if float(_speed.get(b, 9.0)) < 0.6 and b.get("_can_see") != true:
					_crawl_t[b] = float(_crawl_t.get(b, 0.0)) + _tick
		_tick = 0.0
	_print += delta
	if _print >= float(_env("EVERY", "4")):
		_print = 0.0
		var storeys := {}
		var gal := 0
		var crawl := 0
		for b in men:
			var pos := (b as Node3D).global_position
			if _inside(pos):
				var k := int(floor((pos.y - AXIS.y) / 5.0))
				storeys[k] = int(storeys.get(k, 0)) + 1
			elif _on_gallery(pos):
				gal += 1
			else:
				continue
			if float(_speed.get(b, 9.0)) < 0.6 and b.get("_can_see") != true:
				crawl += 1
		var ks := storeys.keys()
		ks.sort()
		var s := ""
		for k in ks:
			s += " %d-%dm:%d" % [k * 5, k * 5 + 5, storeys[k]]
		print("LHCLIMB %4.0f s: inside%s | gallery %d | crawling blind %d | alive %d" % [t, s if s != "" else " none", gal, crawl, men.size()])
	if t > 8.0 + float(_env("SECS", "60")) and not _done:
		_done = true
		var near := 0
		for b in _in_t.keys():
			if not is_instance_valid(b):
				continue
			var pos := (b as Node3D).global_position
			if pos.distance_to(_at) < 4.0:
				near += 1
			print("LHCLIMB %s%s: up to %.1f m, %d s inside, %d s crawling blind; now at (%.1f, %.1f, %.1f) r %.1f, speed %.2f, sees %s" % [
				b.get("_kind"), " elite" if b.get("is_elite") == true else "", float(_top[b]), int(_in_t[b]), int(_crawl_t.get(b, 0.0)),
				pos.x, pos.y, pos.z, _r(pos), float(_speed.get(b, 0.0)), str(b.get("_can_see"))])
		print("LHCLIMBEND %d went in, %d within 4 m of you" % [_in_t.size(), near])
		quit()
	return false
