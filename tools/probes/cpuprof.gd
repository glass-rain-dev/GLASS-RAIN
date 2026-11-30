extends SceneTree
# Where the CPU goes (env LVL, STG wave, SECS measured, OFF list): boots map LVL
# at wave STG with the garrison up, holds the player (alive, standing, looking
# toward the garrison), waits WARM seconds, then measures SECS seconds: frame
# time (avg, 95th, worst), the engine's process / physics / navigation time,
# objects, draw calls, physics bodies awake. OFF=bots,anim,weather,fx,music,
# main switches a subsystem's processing off to see what it costs (bots: their
# AI and motion; anim: only their skeleton posing; main: main.gd's own
# _process). Run windowed for render cost, with --disable-vsync to measure
# the work rather than the vsync wait. CAP=n sets the frame cap (0 off) over
# the saved setting. Prints one CPUPROF line (and BOTPROF when bot.gd is
# instrumented with _prof calls).
var _t0 := 0
var _m: Node
var _ft: Array[float] = []
var _proc := 0.0
var _phys := 0.0
var _nav := 0.0
var _n := 0
var _last := 0
var _off: PackedStringArray
var _applied := false
var _secs := 8.0
var _warm := 14.0
var _phys0 := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 10)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_off = OS.get_environment("OFF").split(",", false)
	if OS.get_environment("SECS") != "":
		_secs = float(OS.get_environment("SECS"))
	if OS.get_environment("WARM") != "":
		_warm = float(OS.get_environment("WARM"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _apply_off() -> void:
	if OS.get_environment("CAP") != "":
		Engine.max_fps = int(OS.get_environment("CAP"))   # (over the saved setting main applied)
	for b in get_nodes_in_group("bots"):
		if "bots" in _off:
			b.set_physics_process(false)
			b.set_process(false)
		elif "anim" in _off and b.has_method("_animate"):
			b.set("_anim_off", true)
	if "weather" in _off:
		for n in get_root().find_children("*", "", true, false):
			if n is GPUParticles3D or n is CPUParticles3D:
				(n as Node).set("emitting", false)
			if str(n.get_script().resource_path if n.get_script() else "").ends_with("weather.gd"):
				n.set_process(false)
				n.set_physics_process(false)
	if "main" in _off:
		_m.set_process(false)
	if "music" in _off:
		for n in get_root().find_children("*", "AudioStreamPlayer", true, false):
			(n as AudioStreamPlayer).stop()

func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p != null:
		p.set("_hp", 100000.0)
	if t < _warm:
		return false
	if not _applied:
		_applied = true
		_apply_off()
		Engine.set_meta("prof", {})
		_phys0 = Engine.get_physics_frames()
		_last = now
		return false
	if t < _warm + 1.0:
		_last = now
		return false
	_ft.append(float(now - _last) / 1000.0)
	_last = now
	_proc += Performance.get_monitor(Performance.TIME_PROCESS)
	_phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	_nav += Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS)
	_n += 1
	if t > _warm + 1.0 + _secs:
		var pd: Dictionary = Engine.get_meta("prof", {})
		var ticks := float(Engine.get_physics_frames() - _phys0)
		var parts := PackedStringArray()
		var tot := 0
		for k in pd:
			if not str(k).ends_with("#"):
				tot += int(pd[k])
				parts.append("%s %.0f us/tick (%.1f us each)" % [k, float(pd[k]) / ticks, float(pd[k]) / maxf(float(pd[k + "#"]), 1.0)])
		if not pd.is_empty():
			print("BOTPROF %.2f ms of bot code per physics tick: %s" % [float(tot) / ticks / 1000.0, ", ".join(parts)])
		_ft.sort()
		var avg := 0.0
		for f in _ft:
			avg += f
		avg /= float(_ft.size())
		var p95: float = _ft[int(_ft.size() * 0.95)]
		print("CPUPROF L%s stg%s off=[%s] frames %d | frame avg %.2f ms p95 %.2f worst %.2f | process %.2f physics %.2f nav %.2f ms | bots %d nodes %d objs %d draws %d phys-awake %d pairs %d" % [
			OS.get_environment("LVL"), OS.get_environment("STG"), ",".join(_off), _ft.size(), avg, p95, _ft[-1],
			_proc / _n * 1000.0, _phys / _n * 1000.0, _nav / _n * 1000.0,
			get_nodes_in_group("bots").size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
			int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))])
		quit()
		return true
	return false
