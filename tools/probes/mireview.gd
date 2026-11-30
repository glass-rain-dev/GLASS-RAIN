extends SceneTree
# Views of the Mire placed along its way (run windowed): VIEWS="name:s,across,y:s2,across2,y2;..."
# - the eye at (s, across, y), looking at (s2, across2, y2). STORM forces the weather. Bots removed.
# Files: mire_<tag>_<name>.png.
var _t0 := 0
var _m: Node
var _cam: Camera3D
var _views: Array = []
var _i := 0
var _f := 0
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 10)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	for v in OS.get_environment("VIEWS").split(";", false):
		var parts := v.split(":")
		var a := parts[1].split(",")
		var b := parts[2].split(",")
		_views.append([parts[0], Vector3(float(a[0]), float(a[1]), float(a[2])), Vector3(float(b[0]), float(b[1]), float(b[2]))])

func _at(v: Vector3) -> Vector3:
	var ms: GDScript = load("res://scripts/main.gd")
	return ms.mire_pt(v.x, v.y, v.z)

func _process(_d: float) -> bool:
	if _cam != null:
		_cam.current = true
	if Time.get_ticks_msec() - _t0 < 6000:
		return false
	if _cam == null:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var p := get_first_node_in_group("player") as Node3D
		if p != null:
			p.set_physics_process(false)
		_cam = Camera3D.new()
		_cam.fov = 62.0
		_cam.far = 900.0
		_m.add_child(_cam)
		_show()
		return false
	_f += 1
	if _f < 8:
		return false
	_f = 0
	var tag := OS.get_environment("TAG") if OS.get_environment("TAG") != "" else "x"
	get_root().get_texture().get_image().save_png(OUT + "mire_%s_%s.png" % [tag, _views[_i][0]])
	_i += 1
	if _i >= _views.size():
		print("MIREVIEW done")
		quit()
		return true
	_show()
	return false

func _show() -> void:
	var v: Array = _views[_i]
	_cam.global_position = _at(v[1])
	_cam.look_at(_at(v[2]), Vector3.UP)
