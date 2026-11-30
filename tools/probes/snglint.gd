extends SceneTree
# The marksman's scope glint (bot.gd _glint_tick), windowed (--resolution
# 1280x720): boots LVL (default 8, open ground), clears the garrison, stands one
# marksman AWAY m (default 60) in front of you and lets him fight; you stand
# still, unkillable, looking at him. Every half second it prints whether he
# sees you, whether he is laying on for a shot, and the glint's strength; at
# each of SHOTS (seconds, default 1.5,3.0,4.2) a picture from your eye, and a
# crop round him blown up 4x: out/snglint_<t>.png and out/snglint_<t>_zoom.png.
# SIDE=deg stands him that far off your line (his glass then looks past you).
var _t0 := 0
var _m: Node
var _p: Node3D
var _s: Node3D
var _mark := 0.0
var _shots: PackedFloat64Array
var _next := 0
var _log := 0.0
var _spawned := false

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	var sh := OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "1.5,3.0,4.2"
	for v in sh.split(","):
		_shots.append(float(v))

func _floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 40, 0), p + Vector3(0, -40, 0))
	q.collision_mask = 1
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 1000000.0)
	if not _spawned:
		if t < 10.0:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		for n in get_root().find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		f = f.normalized().rotated(Vector3.UP, deg_to_rad(float(OS.get_environment("SIDE")) if OS.get_environment("SIDE") != "" else 0.0))
		var at := _floor_at(_p.global_position + f * (float(OS.get_environment("AWAY")) if OS.get_environment("AWAY") != "" else 60.0))
		_m.call("_spawn_bot", at, false, false, false, false, false, true)
		_p.set_process_input(false)
		_p.set_physics_process(false)
		_spawned = true
		return false
	if not is_instance_valid(_s):
		for b in get_nodes_in_group("bots"):
			if b.get("is_sniper") == true:
				_s = b
				_mark = t
		return false
	var cam: Camera3D = _p.get("_cam")
	_p.call("force_look", _s.global_position + Vector3(0, 1.9, 0))
	var u := t - _mark
	if u - _log >= 0.5:
		_log = u
		print("SNG %4.1f s  sees %s  aiming %s  glint %.2f  %.0f m" % [u, str(_s.get("_can_see")), str(_s.get("_sniper_aiming")), float(_s.get("_glint_a")), _s.global_position.distance_to(_p.global_position)])
	if _next < _shots.size() and u >= _shots[_next]:
		var img := get_root().get_texture().get_image()
		var tag := "%.1f" % _shots[_next]
		img.save_png("res://tools/probes/out/snglint_%s.png" % tag)
		var sp := get_root().get_camera_3d().unproject_position(_s.global_position + Vector3(0, 1.6, 0))
		var r := Rect2i(int(sp.x) - 80, int(sp.y) - 60, 160, 120).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var z := img.get_region(r)
		z.resize(r.size.x * 4, r.size.y * 4, Image.INTERPOLATE_NEAREST)
		z.save_png("res://tools/probes/out/snglint_%s_zoom.png" % tag)
		print("SNG shot %s (aiming %s, glint %.2f)" % [tag, str(_s.get("_sniper_aiming")), float(_s.get("_glint_a"))])
		_next += 1
		if _next >= _shots.size():
			quit()
			return true
	return false
