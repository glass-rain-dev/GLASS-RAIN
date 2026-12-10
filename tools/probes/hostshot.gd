extends SceneTree
# Photos of THE HOST (run windowed): boots its boss stage on map LVL (default 8),
# clears the adds, freezes it and, for each pose in POSES (stand, walk, quad,
# air, kneel, wind, lash, emerge, flare, arch), sets it and shoots it from VIEWS (front,
# three, side, back, face, crown, wide). Files: host_<tag>_<pose>_<view>.png.
# POSES feed puts the spine it raises the dead with out into a body FEEDAT
# metres off (default 9) on its right front, mid-feed (FEEDLEN of the way out,
# default 1); VIEWS feed (wide, along it) and root (close, where it leaves the back).
var _t0 := 0
var _m: Node
var _h: Node3D
var _cam: Camera3D
var _poses: PackedStringArray
var _views: PackedStringArray
var _i := 0
var _j := 0
var _f := 0
var _feed_to := Vector3.ZERO
const OUT := "res://tools/probes/out/"
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 19)
	ms.set("_dbg_boss", "host")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_poses = (OS.get_environment("POSES") if OS.get_environment("POSES") != "" else "stand,walk,quad").split(",")
	_views = (OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "three,side").split(",")

func _pose(name: String) -> void:
	for k: String in ["_quad", "_air", "_kneel", "_sink", "_lash", "_arch"]:
		_h.set(k, 0.0)
	_h.set("_state", "burst" if name == "flare" else "hunt")
	if name == "arch":
		_h.set("_arch", 1.0)
	_h.set("_spd", 0.0)
	var spd := 0.0
	match name:
		"walk":
			spd = 7.5
		"quad":
			_h.set("_quad", 1.0)
		"air":
			_h.set("_air", 1.0)
		"kneel":
			_h.set("_kneel", 1.0)
		"emerge":
			_h.set("_kneel", 1.0); _h.set("_sink", 0.45)
		"wind":
			_h.set("_lash", -1.0)
		"lash":
			_h.set("_lash", 0.6)
	_h.set("_spd", spd)
	_h.set("_gait_w", 1.0 if spd > 0.0 else 0.0)
	for k in 90:
		_h.call("_pose", 1.0 / 60.0)
	var fwd := -_h.global_transform.basis.z
	var fd := float(OS.get_environment("FEEDAT")) if OS.get_environment("FEEDAT") != "" else 9.0
	_feed_to = _h.global_position + (fwd * 0.8 + _h.global_transform.basis.x * 0.6).normalized() * fd + Vector3(0, 0.5, 0)
	# (its first spine of FEEDS, hostspine.gd, since QUEEN OF CORPSES)
	if (_h.get("_feeds") as Array).is_empty():
		_h.call("_make_feeds")
	var sp: Node = (_h.get("_feeds") as Array)[0]
	sp.set("phase", 2 if name == "feed" else 0)
	sp.set("length", (float(OS.get_environment("FEEDLEN")) if OS.get_environment("FEEDLEN") != "" else 1.0) if name == "feed" else 0.0)
	sp.set("to", _feed_to)
	_h.set("_t", 3.7)
	var root: Array = _h.call("_spine_root", 0)
	sp.call("draw", root[0], root[1])
	if spd > 0.0:
		_h.set("_gait", float(OS.get_environment("GAIT")) if OS.get_environment("GAIT") != "" else 0.1)
		_h.call("_pose", 0.0)

func _view(name: String) -> void:
	var c := _h.global_position + Vector3(0, 1.9, 0)
	var fwd := -_h.global_transform.basis.z
	var right := _h.global_transform.basis.x
	var dk := float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 1.0
	var off := fwd * 6.5 + Vector3(0, 0.4, 0)
	match name:
		"three": off = (fwd * 5.2 + right * 3.6) + Vector3(0, 0.6, 0)
		"side": off = right * 7.0 + Vector3(0, 0.2, 0)
		"back": off = -fwd * 6.0 + right * 2.4 + Vector3(0, 1.0, 0)
		"top": off = Vector3(0.5, 22.0, 6.0)
		"creep": off = (fwd * 9.0 + right * 6.0) + Vector3(0, 3.5, 0)
		"wide": off = (fwd * 11.0 + right * 5.0) + Vector3(0, 1.5, 0)
		"low": off = (fwd * 4.0 + right * 2.0) + Vector3(0, -1.2, 0)
		"feed":
			c = (_h.global_position + _feed_to) * 0.5 + Vector3(0, 3.0, 0)
			var ch := (_feed_to - _h.global_position)
			off = ch.cross(Vector3.UP).normalized() * (ch.length() * 1.1 + 6.0) + Vector3(0, 2.0, 0)
		"root":
			c = _h.global_position + Vector3(0, 3.0, 0) - fwd * 0.6
			off = -fwd * 2.6 + right * 2.8 + Vector3(0, 1.4, 0)
		"face":
			c = _h.global_position + Vector3(0, 3.3, 0)
			off = fwd * 1.25 + right * 0.35 + Vector3(0, 0.05, 0)
		"crown":
			c = _h.global_position + Vector3(0, 3.4, 0)
			off = -fwd * 1.3 + right * 0.9 + Vector3(0, 0.6, 0)
		"temple":
			c = _h.global_position + Vector3(0, 3.4, 0)
			off = right * 1.3 + fwd * 0.4 + Vector3(0, 0.1, 0)
		"nape":
			c = _h.global_position + Vector3(0, 3.3, 0)
			off = -fwd * 1.2 + right * 0.3 + Vector3(0, 0.15, 0)
		"neck":
			c = _h.global_position + Vector3(0, 3.1, 0)
			off = fwd * 1.6 + right * 1.1 + Vector3(0, 0.2, 0)
		"chest":
			c = _h.global_position + Vector3(0, 2.7, 0)
			off = fwd * 1.8 + right * 0.8 + Vector3(0, 0.1, 0)
	_cam.global_position = c + off * dk
	_cam.look_at(c, Vector3.UP)

func _process(_d: float) -> bool:
	if _cam != null:
		_cam.current = true
	var now := Time.get_ticks_msec() - _t0
	if _h == null:
		if now < 4000:
			return false
		for b in get_nodes_in_group("bots"):
			if b.get_script() != null and str(b.get_script().resource_path).ends_with("host.gd"):
				_h = b
			else:
				b.queue_free()
		if _h == null:
			print("HOSTSHOT no host"); quit(); return true
		if OS.get_environment("HPOS") != "":
			var hp := OS.get_environment("HPOS").split(",")
			_h.global_position = Vector3(float(hp[0]), float(hp[1]), float(hp[2]))
		if OS.get_environment("CREEP") != "":
			var cr = _h.get("_creep")
			if cr != null:
				cr.add_patch(_h.global_position, float(OS.get_environment("CREEP")), -1.0, 0.0)
				cr.add_patch(_h.global_position + Vector3(9, 0, -10), 4.5, -1.0, 0.0)
		_h.set_physics_process(false)
		_h.set_process(false)
		_h.rotation.y = 0.0
		var p := get_first_node_in_group("player") as Node3D
		if p != null:
			p.global_position = _h.global_position + Vector3(0, 0, -9)   # where it looks
			p.set_physics_process(false)
		_cam = Camera3D.new()
		_cam.fov = 50.0
		_m.add_child(_cam)
		var fill := OmniLight3D.new()
		fill.light_energy = float(OS.get_environment("FILL")) if OS.get_environment("FILL") != "" else 0.5
		fill.omni_range = 16.0
		_cam.add_child(fill)
		_pose(_poses[0])
		_view(_views[0])
		return false
	_f += 1
	if _f < (int(OS.get_environment("WAITF")) if OS.get_environment("WAITF") != "" else 6):
		return false
	_f = 0
	var tag := OS.get_environment("TAG") if OS.get_environment("TAG") != "" else "x"
	get_root().get_texture().get_image().save_png(OUT + "host_%s_%s_%s.png" % [tag, _poses[_i], _views[_j]])
	_j += 1
	if _j >= _views.size():
		_j = 0
		_i += 1
		if _i >= _poses.size():
			print("HOSTSHOT done")
			quit()
			return true
		_pose(_poses[_i])
	_view(_views[_j])
	return false
