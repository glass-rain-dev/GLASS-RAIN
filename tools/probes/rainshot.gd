extends SceneTree
# Photos of THE RAIN (run windowed): boots his boss stage on map LVL (default
# 8), clears his men, freezes him solid and, for each pose in POSES (any of
# rain.gd POSES: float, float_b, float_c, dart, slam_tell, slam_hit,
# spear_tell, spear_rush, barrage_tell, barrage_cast, summon_tell, summon_rise,
# bolts_tell, bolts_fire, fall, scream, hail), sets it and shoots it from VIEWS
# (front, three, side, back, face, chest, hand, wide, low). GHOST=1 shows him
# as he is when he is not solid; PHASE=1 his second bar; LOOK=1 his head
# snapped round onto you; KEEP=1 leaves his heart and held rain running; LIVE=s lets him run
# for that long first (his energies settled round him). Files:
# out/rain_<tag>_<pose>_<view>.png. SEQ=from,to instead shoots him thrown from
# one pose into another, a picture a redraw, from the first of VIEWS:
# out/rain_<tag>_seq0.png (still in `from`), seq1 (the frame he is thrown in),
# seq2.. (in `to`, what hangs off him swinging).
var _t0 := 0
var _m: Node
var _h: Node3D
var _cam: Camera3D
var _poses: PackedStringArray
var _views: PackedStringArray
var _i := 0
var _j := 0
var _f := 0
var _seq: PackedStringArray
var _seq_i := -1
const OUT := "res://tools/probes/out/"
func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 24)
	ms.set("_dbg_boss", "rain")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_poses = _env("POSES", "float,slam_tell").split(",")
	_views = _env("VIEWS", "three,side").split(",")
	if _env("SEQ", "") != "":
		_seq = _env("SEQ", "").split(",")

func _pose(name: String) -> void:
	_h.set("_st", "drift")
	_h.set("_face_lock", false)
	_h.call("_set_pose", name)
	seed(7)
	if _env("LOOK", "") != "":
		_h.set("_look", 9)             # (his head snapped round onto you)
	for k in 3:
		_h.call("_redraw")
	if _env("GHOST", "") != "":
		_h.call("_ghost", true)

func _view(name: String) -> void:
	var c := _h.global_position + Vector3(0, 1.75, 0)
	var yaw: float = _h.get("_yaw")
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dk := float(_env("DIST", "1.0"))
	var off := fwd * 5.0 + Vector3(0, 0.3, 0)
	match name:
		"three": off = fwd * 4.2 + right * 2.8 + Vector3(0, 0.4, 0)
		"side": off = right * 5.2 + Vector3(0, 0.2, 0)
		"back": off = -fwd * 4.6 + right * 1.8 + Vector3(0, 0.6, 0)
		"wide": off = fwd * 9.0 + right * 4.0 + Vector3(0, 1.0, 0)
		"low": off = fwd * 3.4 + right * 1.6 + Vector3(0, -1.3, 0)
		"face":
			c = _h.call("_head_c")
			off = fwd * 1.1 + right * 0.35 + Vector3(0, 0.05, 0)
		"chest":
			c = _h.call("_chest_c")
			off = fwd * 1.5 + right * 0.7 + Vector3(0, 0.1, 0)
		"hand":
			c = (_h.get("_j")["wr_l"] as Node3D).global_position
			off = fwd * 0.9 - right * 0.5 + Vector3(0, 0.1, 0)
	_cam.global_position = c + off * dk
	_cam.look_at(c, Vector3.UP)

func _process(_d: float) -> bool:
	if _cam != null:
		_cam.current = true
	var now := Time.get_ticks_msec() - _t0
	if _h == null:
		if now < 7000 + int(float(_env("LIVE", "0")) * 1000.0):
			return false
		for b in get_nodes_in_group("bots"):
			if b.get_script() != null and str(b.get_script().resource_path).ends_with("rain.gd"):
				_h = b
			else:
				b.queue_free()
		if _h == null:
			print("RAINSHOT no rain"); quit(); return true
		if _env("PHASE", "") != "":
			_h.set("_ph", 1)
		_h.set_physics_process(false)
		if _env("KEEP", "") == "":
			_h.set_process(false)
		_h.call("_ghost", false)
		var p := get_first_node_in_group("player") as Node3D
		if p != null:
			p.set_physics_process(false)
		_cam = Camera3D.new()
		_cam.fov = 50.0
		_m.add_child(_cam)
		var fill := OmniLight3D.new()
		fill.light_energy = float(_env("FILL", "0.7"))
		fill.omni_range = 14.0
		_cam.add_child(fill)
		if _seq.size() == 2:
			_seq_i = 0
			_pose(_seq[0])
		else:
			_pose(_poses[0])
		_view(_views[0])
		return false
	_f += 1
	if _f < int(_env("WAITF", "6")):
		return false
	_f = 0
	if _seq_i >= 0:
		get_root().get_texture().get_image().save_png(OUT + "rain_%s_seq%d.png" % [_env("TAG", "x"), _seq_i])
		_seq_i += 1
		if _seq_i > 5:
			print("RAINSHOT done")
			quit()
			return true
		if _seq_i == 1:
			_h.call("_set_pose", _seq[1])
		_h.call("_redraw")
		return false
	get_root().get_texture().get_image().save_png(OUT + "rain_%s_%s_%s.png" % [_env("TAG", "x"), _poses[_i], _views[_j]])
	_j += 1
	if _j >= _views.size():
		_j = 0
		_i += 1
		if _i >= _poses.size():
			print("RAINSHOT done")
			quit()
			return true
		_pose(_poses[_i])
	_view(_views[_j])
	return false
