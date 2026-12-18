extends SceneTree
# What blast smoke round your eye costs the GPU (windowed: --resolution
# 1920x1080 --disable-vsync, nothing else running; env LVL default 16). The
# garrison is cleared, you stand at the spawn, and a gunner's round goes off
# every EVERY s (default 0.5) in a ring 1.5 to 5 m round you, the same ring
# each run, for SECS (default 8): the GPU's time a frame with nothing going
# off, then under it (half, the dearest tenth, the worst). PIXEL=1 lights the
# smoke at every pixel, as it was until 2026-12-18. SHOT=s saves the picture s
# into it, out/blast_L<LVL>_<p or v>.png.
const Fx = preload("res://scripts/fx.gd")
var _m: Node
var _t0 := 0
var _phase := 0
var _next := 0.0
var _i := 0
var _idle := []
var _g := []
var _shot := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	OS.set_environment("HIFI", _env("HIFI", "0"))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "16")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _spread(a: Array) -> String:
	a.sort()
	return "half %.1f, a tenth over %.1f, worst %.1f ms" % [a[a.size() / 2], a[int(a.size() * 0.9)], a[-1]]

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var rid := get_root().get_viewport_rid()
	if _phase == 0:
		if t < 7.0:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		p.set_physics_process(false)
		p.set_process_input(false)
		Engine.max_fps = 0
		RenderingServer.viewport_set_measure_render_time(rid, true)
		if _env("PIXEL", "") == "1":
			for k: String in ["smoke", "dust"]:
				(Fx._sprite(k, "smoke", false, true).material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_phase = 1
		_t0 = Time.get_ticks_msec()
		return false
	if t < 2.0:
		return false
	var g := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if t < 4.0:
		_idle.append(g)
		return false
	t -= 4.0
	if t >= _next:
		_next += float(_env("EVERY", "0.5"))
		var a := float(_i) * 2.4
		Fx.explosion(_m, p.global_position + Vector3(cos(a), 0.0, sin(a)) * (1.5 + 0.7 * float(_i % 6)) + Vector3(0.0, 0.2, 0.0), 1.15, Color(1.0, 0.55, 0.18), Vector3.ZERO, 5.2, 0.15)
		_i += 1
	_g.append(g)
	if not _shot and _env("SHOT", "") != "" and t > float(_env("SHOT", "0")):
		_shot = true
		get_root().get_texture().get_image().save_png("res://tools/probes/out/blast_L%s_%s.png" % [_env("LVL", "16"), "p" if _env("PIXEL", "") == "1" else "v"])
	if t > float(_env("SECS", "8")):
		print("BLASTCOST L%s smoke lit by the %s: idle %.1f ms; under fire %s, %d frames" % [_env("LVL", "16"), "pixel" if _env("PIXEL", "") == "1" else "vertex", _idle.reduce(func(x, y): return x + y, 0.0) / maxf(1.0, _idle.size()), _spread(_g), _g.size()])
		quit()
		return true
	return false
