extends SceneTree
# Photos of a blast's reach and falloff bands (windowed): env LVL (default 0),
# R the reach (default 6.5, the launcher's), EDGE the rim's share of the heart's
# damage (default 0.19, the launcher's), AT the moment (s) after it goes off
# (default 0.24: domes at full size). The blast lands 10 m ahead of where you
# spawn; views: eye (from where you stand), high (from above), full (the whole
# explosion, fire and all, from where you stand).
const OUT := "res://tools/probes/out/"
const Fx = preload("res://scripts/fx.gd")
var _t0 := 0
var _cam: Camera3D
var _at := Vector3.ZERO
var _eye := Vector3.ZERO
var _views := ["eye", "high", "full"]
var _i := 0
var _shot_t := -1.0
func _env(k: String, d: float) -> float:
	return float(OS.get_environment(k)) if OS.get_environment(k) != "" else d
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", 0.0)))
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _cam == null:
		if t < 4.0:
			return false
		for b in get_nodes_in_group("bots"): b.queue_free()
		var p := get_first_node_in_group("player") as Node3D
		p.set_physics_process(false)
		p.set_process_input(false)
		var fw := -p.global_basis.z
		fw.y = 0.0
		fw = fw.normalized()
		_eye = p.global_position + Vector3(0.0, 1.7, 0.0)
		var want := p.global_position + fw * 10.0
		var q := PhysicsRayQueryParameters3D.create(want + Vector3(0.0, 4.0, 0.0), want + Vector3(0.0, -8.0, 0.0))
		var hit := (current_scene as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		_at = (hit.position as Vector3) if not hit.is_empty() else want
		_cam = Camera3D.new()
		_cam.fov = 75.0
		current_scene.add_child(_cam)
		return false
	if _shot_t < 0.0:
		var v: String = _views[_i]
		if v == "high":
			_cam.global_position = _at + Vector3(0.0, 13.0, 9.0)
		else:
			_cam.global_position = _eye
		_cam.look_at(_at, Vector3.UP)
		_cam.current = true
		var r := _env("R", 6.5)
		var at := _at + Vector3(0.0, 0.3, 0.0)
		if v == "full":
			Fx.explosion(current_scene, at, 1.0, Color(1.0, 0.55, 0.18), Vector3.UP, r, _env("EDGE", 0.19))
		else:
			Fx.blast_dome(current_scene, at, r, Color(1.0, 0.55, 0.18), true, _env("EDGE", 0.19))
		_shot_t = t + _env("AT", 0.24)
		return false
	if t < _shot_t:
		return false
	get_root().get_texture().get_image().save_png(OUT + "blast_%s.png" % _views[_i])
	_i += 1
	_shot_t = -1.0
	if _i >= _views.size():
		quit()
		return true
	return false
