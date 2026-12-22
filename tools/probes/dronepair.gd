extends SceneTree
# Two drones set down close together (headless): LVL (default 8), GAP metres
# apart (default 1.7: main.gd _free_spawn keeps spawns 1.6 apart), HOLD=s the
# garrison held (default 4, as while your pod opens), then on for SECS (default
# 8); KIND gargoyle, minelayer or erilim. Every half second how high each is
# over where it was put, and its speed: in the logs of real runs pairs of them
# were found 200 m up a few seconds into a wave (main.gd _stray_watch).
var _m: Node
var _t := 0.0
var _next := 0.0
var _put := false
var _ds: Array = []
var _y0 := 0.0
var _top := 0.0
var _side := 0.0
var _from: Array = []
var _sc: Script
func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d
func _init() -> void:
	_sc = load("res://scripts/main.gd")
	_sc.set("_level", int(_env("LVL", 8.0)))
	_sc.set("_stage", 2)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
func _process(d: float) -> bool:
	_t += d
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 9999.0)
	if not _put:
		if _t < 1.5:
			return false
		_put = true
		for b in get_nodes_in_group("bots"):
			b.free()
		var hold := int(_env("HOLD", 4.0) * 1000.0)
		_sc.call("hold_enemies", hold)
		var at := p.global_position + Vector3(0.0, _env("UP", 12.0), -20.0)
		_y0 = at.y
		_m.set("_used_spawns", [])
		var kind := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "gargoyle"
		for i in 2:
			var was := get_nodes_in_group("bots")
			_m.call("spawn_add", at + Vector3(_env("GAP", 1.7) * float(i), 0.0, 0.0), kind)
			for b in get_nodes_in_group("bots"):
				if not b in was:
					_ds.append(b)
					_from.append((b as Node3D).global_position)
		_t = 0.0
		return false
	var line := ""
	for i in _ds.size():
		var b = _ds[i]
		if is_instance_valid(b):
			var n := b as CharacterBody3D
			var f: Vector3 = _from[i]
			if _t < _env("HOLD", 4.0) - 0.1:
				_side = maxf(_side, Vector2(n.global_position.x - f.x, n.global_position.z - f.z).length())
			_top = maxf(_top, n.global_position.y - _y0)
			line += "  %+7.1f m (%5.1f m/s, floor %s)" % [n.global_position.y - _y0, n.velocity.length(), n.is_on_floor()]
	if _t >= _next:
		_next += 0.5
		print("PAIR %5.1f%s" % [_t, line])
	if _t > _env("SECS", 8.0):
		print("PAIR highest: %.1f m; furthest slid sideways while held: %.1f m" % [_top, _side])
		return true
	return false
