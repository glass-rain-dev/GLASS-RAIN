extends SceneTree
# Photos of an explosion's reach dome (run windowed): boots map LVL (default 8),
# clears the bots, sets off Fx.explosion with RADIUS (default 6.5) in front of
# a fixed camera and saves frames at the times in AT (seconds after the blast).
var _t0 := 0
var _m: Node
var _cam: Camera3D
var _boom := -1.0
var _shots: PackedFloat64Array
var _k := 0
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	for s in (OS.get_environment("AT") if OS.get_environment("AT") != "" else "0.08,0.2,0.32,0.5").split(","):
		_shots.append(float(s))

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _cam != null:
		_cam.current = true
	if s < 4.0:
		return false
	if _cam == null:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var p := get_first_node_in_group("player") as Node3D
		if p != null:
			p.set_physics_process(false)
			p.global_position = Vector3(0.0, -50.0, 0.0)
		_cam = Camera3D.new()
		_cam.fov = 60.0
		_m.add_child(_cam)
		_cam.global_position = Vector3(0.0, 3.0, 14.0)
		_cam.look_at(Vector3(0.0, 0.5, 0.0), Vector3.UP)
		return false
	if _boom < 0.0:
		_boom = s
		var fx: GDScript = load("res://scripts/fx.gd")
		fx.explosion(_m, Vector3(0.0, 0.4, 0.0), float(OS.get_environment("POWER")) if OS.get_environment("POWER") != "" else 1.0, Color(1.0, 0.55, 0.18), Vector3.ZERO,
			float(OS.get_environment("RADIUS")) if OS.get_environment("RADIUS") != "" else 6.5)
		return false
	if _k < _shots.size() and s - _boom >= _shots[_k]:
		get_root().get_texture().get_image().save_png(OUT + "dome_%d.png" % _k)
		_k += 1
	if _k >= _shots.size():
		print("DOMESHOT done")
		quit()
		return true
	return false
