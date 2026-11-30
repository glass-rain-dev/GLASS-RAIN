extends SceneTree
# The rain round cover (weather.gd; windowed, --resolution 1280x720): env LVL,
# STORM (the state, 1..4), VIEWS="name:x,y,z:tx,ty,tz;..." (the camera; you are
# stood under it, 1.7 m down, so the rain's column and its cover map ride with
# the view), SETTLE (seconds a view is held for the rain to fill in, default
# 2.5). Each view is saved to out/rain_<name>.png, with a RAINCOVER line saying
# whether the weather thinks you are roofed. PERF=1 then times it from the
# first view: standing still, stepped 2.5 m every frame (the cover map redrawn
# every frame: the worst of it), and stepped every 0.3 s (a sprint): frame
# time and the render's CPU and GPU time. Bots are removed; the frame cap and
# vsync are off for the timing (run with --disable-vsync as well).
# NOCOVER=1 takes the cover map away (the rain through every roof, to set
# beside it); ZOOM="x,y,w,h" also saves that part of each view twice the size,
# to rain_<name>_z.png. FIND=r (headless will do) prints cover to photograph
# within r m of where you spawned, then quits.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _phase := 0
var _cam: Camera3D
var _p: Node3D
var _views: Array = []
var _i := 0
var _held := 0.0
var _settle := 2.5
var _last := 0
var _acc := {}
var _step_t := 0.0
var _flip := false
func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _init() -> void:
	for v in OS.get_environment("VIEWS").split(";"):
		var p := v.split(":")
		_views.append([p[0], _v3(p[1]), _v3(p[2])])
	if OS.get_environment("SETTLE") != "":
		_settle = float(OS.get_environment("SETTLE"))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _stand(at: Vector3, look: Vector3) -> void:
	_p.global_position = at - Vector3(0.0, 1.7, 0.0)
	_cam.global_position = at
	_cam.look_at(look, Vector3.UP)
	_cam.current = true
# FIND=r: cover to photograph within r m of where you spawned: a floor with a
# roof 2.4..7 m over it and open sky 4..8 m off, at about the same floor level.
func _find(r: float) -> void:
	var space := (_p as Node3D).get_world_3d().direct_space_state
	var o := _p.global_position
	var found := 0
	var x := -r
	while x <= r and found < 16:
		var z := -r
		while z <= r and found < 16:
			var at := o + Vector3(x, 0.0, z)
			var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, o.y + 60.0, at.z), Vector3(at.x, o.y - 30.0, at.z)))
			if not top.is_empty():
				var roof: float = (top.position as Vector3).y
				var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, roof - 0.4, at.z), Vector3(at.x, roof - 9.0, at.z)))
				if not under.is_empty() and (under.normal as Vector3).y > 0.8:
					var floor_y: float = (under.position as Vector3).y
					if roof - floor_y > 2.4 and roof - floor_y < 7.0:
						for k in 8:
							var dir := Vector3(cos(k * PI / 4.0), 0.0, sin(k * PI / 4.0))
							var out := Vector3(at.x, floor_y, at.z) + dir * 6.0
							var sky := space.intersect_ray(PhysicsRayQueryParameters3D.create(out + Vector3.UP * 60.0, out + Vector3.DOWN * 3.0))
							var eye := Vector3(at.x, floor_y + 1.5, at.z)
							var seen := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, out + Vector3.UP * 1.5)).is_empty() and \
								space.intersect_ray(PhysicsRayQueryParameters3D.create(out + Vector3.UP * 1.5, eye)).is_empty()
							if seen and not sky.is_empty() and absf((sky.position as Vector3).y - floor_y) < 0.6:
								print("RAINCOVER cover: floor %s roof %.1f, open sky toward %s" % [str(Vector3(at.x, floor_y, at.z).snapped(Vector3.ONE * 0.1)), roof, str(((sky.position as Vector3)).snapped(Vector3.ONE * 0.1))])
								found += 1
								break
			z += 3.0
		x += 3.0
func _storm() -> Node:
	return get_first_node_in_group("storm")
func _process(d: float) -> bool:
	var now := Time.get_ticks_msec()
	if _phase == 0:
		if now - _t0 < 4000:
			return false
		_p = get_first_node_in_group("player") as Node3D
		if _p == null:
			return false
		for b in get_nodes_in_group("bots"): b.queue_free()
		_p.set_physics_process(false)
		_p.set_process_input(false)
		_p.visible = false
		_cam = Camera3D.new()
		_cam.fov = 75.0
		current_scene.add_child(_cam)
		print("RAINCOVER storm node: %s, state %s; you spawned at %s" % [_storm() != null, _storm().get("state") if _storm() else -1, str(_p.global_position.snapped(Vector3.ONE * 0.1))])
		if OS.get_environment("FIND") != "":
			_find(float(OS.get_environment("FIND")))
			quit()
			return true
		if OS.get_environment("NOCOVER") == "1" and _storm() != null and _storm().get("_cover") is Node:
			(_storm().get("_cover") as Node).queue_free()   # the old way, to set beside it: every drop through every roof
			_storm().set("_cover", null)
		_phase = 1
		_held = 0.0
		var v0: Array = _views[0]
		_stand(v0[1], v0[2])
		return false
	if _phase == 1:
		_held += d
		if _held < _settle:
			return false
		var v: Array = _views[_i]
		var img := get_root().get_texture().get_image()
		img.save_png(OUT + "rain_%s.png" % v[0])
		if OS.get_environment("ZOOM") != "":
			var z := OS.get_environment("ZOOM").split(",")
			var part := img.get_region(Rect2i(int(z[0]), int(z[1]), int(z[2]), int(z[3])))
			part.resize(part.get_width() * 2, part.get_height() * 2, Image.INTERPOLATE_NEAREST)
			part.save_png(OUT + "rain_%s_z.png" % v[0])
		var st := _storm()
		var cov = st.get("_cover") if st else null
		print("RAINCOVER view %s: roofed %s, sheltered %s, cover at %s" % [v[0], st.get("_roofed"), st.get("_sheltered"),
			str((cov as Node3D).global_position) if cov is Node3D else "none"])
		_i += 1
		_held = 0.0
		if _i < _views.size():
			var nv: Array = _views[_i]
			_stand(nv[1], nv[2])
			return false
		if OS.get_environment("PERF") != "1":
			quit()
			return true
		var v0: Array = _views[0]
		_stand(v0[1], v0[2])
		Engine.max_fps = 0
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		RenderingServer.viewport_set_measure_render_time(get_root().get_viewport_rid(), true)
		_phase = 2
		_held = 0.0
		_last = 0
		return false
	# timing: 1.5 s to settle, then 4 s in each of three ways of standing
	_held += d
	var mode: String = ["still", "every frame", "every 0.3 s"][mini(2, int(maxf(_held - 1.5, 0.0) / 4.0))] if _held >= 1.5 else ""
	if _held >= 13.5:
		for k in ["still", "every frame", "every 0.3 s"]:
			var a: Array = _acc.get(k, [0, 0.0, 0.0, 0.0])
			var n := maxf(float(a[0]), 1.0)
			print("RAINCOVER L%s state %s, %s: frame %.2f ms, render CPU %.2f ms, GPU %.2f ms (%d frames)" % [
				OS.get_environment("LVL"), OS.get_environment("STORM"), k, float(a[1]) / n, float(a[2]) / n, float(a[3]) / n, int(a[0])])
		quit()
		return true
	if mode != "":
		var v0: Array = _views[0]
		var step := false
		if mode == "every frame":
			step = true
		elif mode == "every 0.3 s":
			_step_t -= d
			if _step_t <= 0.0:
				_step_t = 0.3
				step = true
		if step:
			_flip = not _flip
			_stand((v0[1] as Vector3) + Vector3(2.5 if _flip else 0.0, 0.0, 0.0), (v0[2] as Vector3) + Vector3(2.5 if _flip else 0.0, 0.0, 0.0))
		if _last > 0:
			var a: Array = _acc.get(mode, [0, 0.0, 0.0, 0.0])
			var vp := get_root().get_viewport_rid()
			a[0] = int(a[0]) + 1
			a[1] = float(a[1]) + float(Time.get_ticks_usec() - _last) / 1000.0
			a[2] = float(a[2]) + RenderingServer.viewport_get_measured_render_time_cpu(vp)
			a[3] = float(a[3]) + RenderingServer.viewport_get_measured_render_time_gpu(vp)
			_acc[mode] = a
	_last = Time.get_ticks_usec()
	return false
