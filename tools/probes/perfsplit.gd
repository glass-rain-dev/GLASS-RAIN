extends SceneTree
# Where a frame of a fight goes (windowed, --disable-vsync, nothing else
# running: LVL, STG the stage (15 is wave 16), TYPHOON, INFECTED, WARM s before
# it measures (default 32: a map booted straight composes its music and makes
# its sounds first, on the threads the physics uses), SECS (default 10), AT=x,y,z
# to stand there). You are kept alive and stand still. It prints the
# frame's mean, 95th and worst; for a physics tick each script's time and the
# bodies' step after them; for a frame the scripts' _process and the rest (the
# drawing, and waiting on it); then the nodes that run, by script. Its Split is
# for any probe (playrun.gd SPLIT=1).
class Mark extends Node:
	var on_phys: Callable
	var on_proc: Callable
	func _physics_process(_d: float) -> void: on_phys.call()
	func _process(_d: float) -> void: on_proc.call()

# The clockwork, for any probe: Split.new(tree), then say() now and then. Each
# script's nodes are given a band of the tick to themselves (their physics
# priority), with a clock at the end of each, so a tick comes out by script.
class Split extends RefCounted:
	const BANDS := ["player.gd", "main.gd", "bot.gd", "mangler.gd", "projectile.gd", "chunks.gd", "shell.gd", "weather.gd", "acoustics.gd", "OTHER"]
	var tree: SceneTree
	var own := 0                 # (the probe adds its own cost here)
	var _us := {}
	var _ticks := 0
	var _n := 0
	var _t := 0.0
	var _at := 0                 # the clock at the last mark of the tick
	var _end := 0                # when the tick's scripts were done
	var _pr := 0
	func _init(st: SceneTree) -> void:
		tree = st
		tree.node_added.connect(_band)
		for n in tree.root.find_children("*", "", true, false):
			_band(n)
		_mark(-4000, _tick_begin, _proc_begin)
		_mark(4000, _tick_end, _proc_end)
		for i in BANDS.size():
			_mark(100 * i + 99, _band_end.bind(BANDS[i]), func() -> void: pass)
	func _mark(at: int, phys: Callable, proc: Callable) -> void:
		var m := Mark.new()
		m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.process_physics_priority = at
		m.process_priority = at
		m.on_phys = phys
		m.on_proc = proc
		tree.root.add_child.call_deferred(m)
	func _band(n: Node) -> void:
		if n is Mark:
			return
		var s: Script = n.get_script()
		var i := BANDS.find(s.resource_path.get_file()) if s != null else -1
		n.process_physics_priority = 100 * (i if i >= 0 else BANDS.size() - 1)
	func _add(k: String, us: int) -> void:
		_us[k] = int(_us.get(k, 0)) + us
	func _tick_begin() -> void:
		var n := Time.get_ticks_usec()
		if _end > 0: _add("bodies", n - _end)
		_at = n
	func _band_end(k: String) -> void:
		var n := Time.get_ticks_usec()
		_add(k, n - _at)
		_at = n
	func _tick_end() -> void:
		_end = Time.get_ticks_usec()
		_ticks += 1
	func _proc_begin() -> void:
		var n := Time.get_ticks_usec()
		if _end > 0: _add("bodies", n - _end)
		_end = 0
		_pr = n
	func _proc_end() -> void:
		_add("process", Time.get_ticks_usec() - _pr)
	func frame(d: float) -> void:
		_n += 1
		_t += d
	func secs() -> float:
		return _t
	func say() -> String:
		_add("bodies", -own)      # (the probe's _process runs between the last tick and the nodes')
		var n := float(maxi(_n, 1))
		var k := float(maxi(_ticks, 1)) * 1000.0
		var used := float(own)
		var scripts := 0.0
		var by := []
		for b: String in _us:
			used += _us[b]
			if b not in ["bodies", "process"]:
				scripts += _us[b] / k
				if _us[b] / k >= 0.05: by.append("%s %.2f" % [b.trim_suffix(".gd"), _us[b] / k])
		var out := "frame %.1f ms, %.2f ticks a frame | a tick: scripts %.2f ms (%s), bodies and navigation %.2f | a frame: _process %.2f, the probe %.2f, drawing and the rest %.2f" % [
			_t * 1000.0 / n, _ticks / n, scripts, ", ".join(by), int(_us.get("bodies", 0)) / k, int(_us.get("process", 0)) / 1000.0 / n, own / 1000.0 / n, _t * 1000.0 / n - used / 1000.0 / n]
		_us.clear(); _ticks = 0; _n = 0; _t = 0.0; own = 0
		return out

var _m: Node
var _t0 := 0
var _sp: Split
var _frames: Array[float] = []
var _made := false
func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", 0))); ms.set("_stage", int(_env("STG", 15)))
	ms.set("_dbg_boss", "none"); ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null: return false
	p.set("_hp", 100000.0)
	if not _made:
		_made = true; _sp = Split.new(self); Engine.max_fps = 0
		var at := OS.get_environment("AT").split(",", false)
		if at.size() == 3: p.global_position = Vector3(float(at[0]), float(at[1]), float(at[2]))
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t < _env("WARM", 32):
		if _sp.secs() > 1.0: _sp.say()
		_sp.frame(d)
		return false
	if _frames.is_empty(): _sp.say()
	_sp.frame(d)
	_frames.append(d * 1000.0)
	if t < _env("WARM", 32) + _env("SECS", 10): return false
	_frames.sort()
	var n := _frames.size()
	var alive := 0; var dead := 0; var inf := 0
	for b in get_nodes_in_group("bots"):
		if b.get("_dead") == true: dead += 1
		else: alive += 1
		if b.get("infested") == true: inf += 1
	print("SPLIT L%d stg %d typhoon %s: p95 %.1f ms, worst %.1f; alive %d, dead %d, infected %d" % [int(_env("LVL", 0)), int(_env("STG", 15)), str(load("res://scripts/main.gd").get("_typhoon")), _frames[int(n * 0.95)], _frames[-1], alive, dead, inf])
	print("SPLIT %s" % _sp.say())
	var by := {}
	for x in get_root().find_children("*", "", true, false):
		if x.is_physics_processing() or x.is_processing():
			var k: String = (x.get_script() as Script).resource_path.get_file() if x.get_script() != null else x.get_class()
			by[k] = int(by.get(k, 0)) + 1
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a] > by[b])
	print("SPLIT running: %s" % ", ".join(ks.slice(0, 14).map(func(k): return "%s %d" % [k, by[k]])))
	print("SPLIT nodes: bodies %d, audio players %d, particles %d, decals %d" % [get_root().find_children("*", "RigidBody3D", true, false).size(), get_root().find_children("*", "AudioStreamPlayer3D", true, false).size(), get_root().find_children("*", "CPUParticles3D", true, false).size() + get_root().find_children("*", "GPUParticles3D", true, false).size(), get_root().find_children("*", "Decal", true, false).size()])
	quit()
	return true
