extends SceneTree
# Photographs of Wynard's poses (windowed: --resolution 1280x720), frozen in the
# Auditorium (LVL 5) with a work light on him. POSES (default all of them):
#   guard_walk   the ward up, walking
#   sky0 sky1a sky1b sky2 sky3   the rising cut: coiled, going up half way and at
#                its top, coming down, landed
#   crouch       the leap's crouch
#   flip20 flip40 flip60 plunge   the leap in the air (u 0.2, 0.4, 0.6, 0.85)
#   plunged      the opening where it came down
#   bound        the leaping cut at the top of its arc
#   hop hoprush  going over something low, from a walk and in a lunge
# VIEW side (default) or three or front. Each to out/wyn_<pose>_<view>.png.
var _t0 := 0
var _m: Node
var _w: Node3D
var _cam: Camera3D
var _poses: PackedStringArray
var _view := "side"
var _i := -1
var _wait := 0
var _at := Vector3(1.0, 0.0, 2.0)
var _ready_t := -1.0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 5)
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "wynard")
	ms.set("_debug_run", true)
	var p := OS.get_environment("POSES")
	_poses = (p if p != "" else "guard_walk,sky0,sky1a,sky1b,sky2,sky3,crouch,flip20,flip40,flip60,plunge,plunged,bound").split(",")
	if OS.get_environment("VIEW") != "":
		_view = OS.get_environment("VIEW")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _pose(name: String) -> void:
	var w := _w
	var lift := 0.0
	w.set("_air", false)
	w.set("_plunged", false)
	w.set("_bound", false)
	w.set("velocity", Vector3.ZERO)
	w.set("_hot", false)
	match name:
		"guard_walk":
			w.set("_state", "guard")
			w.set("velocity", -w.global_transform.basis.z * 3.2)
		"sky0", "sky1a", "sky1b", "sky2", "sky3":
			w.set("_state", "skyward")
			w.set("_sky_phase", {"sky0": 0, "sky1a": 1, "sky1b": 1, "sky2": 2, "sky3": 3}[name])
			w.set("_fly_time", 0.26)
			w.set("_fly_t", 0.13 if name == "sky1a" else 0.25)
			if name.begins_with("sky1"):
				w.set("_air", true)
				lift = 0.6 if name == "sky1a" else 1.3
			elif name == "sky2":
				lift = 1.3
		"crouch":
			w.set("_state", "leap")
		"flip20", "flip40", "flip60", "plunge":
			w.set("_state", "leap")
			w.set("_air", true)
			w.set("_fly_apex", 6.0)
			w.set("_fly_time", 0.9)
			var u: float = {"flip20": 0.2, "flip40": 0.4, "flip60": 0.6, "plunge": 0.85}[name]
			w.set("_fly_t", 0.9 * u)
			lift = 4.0 * 6.0 * u * (1.0 - u) * 0.5      # (halved, to keep him in the frame)
		"plunged":
			w.set("_state", "recover")
			w.set("_plunged", true)
		"hop", "hoprush":
			w.set("_state", "rush" if _poses[_i] == "hoprush" else "stalk")
			w.set("_hop", true)
			w.set("_air", true)
			w.set("_fly_time", 0.5)
			w.set("_fly_t", 0.25)
			lift = 1.2
		"bound":
			w.set("_state", "swing")
			w.set("_bound", true)
			w.set("_air", true)
			w.set("_combo", 2)
			w.set("_swing_n", 0)
			w.set("_fly_time", 0.42)
			w.set("_fly_t", 0.21)
			w.set("_swing_t", 0.21)
			lift = 1.5
	w.global_position = _at + Vector3(0.0, lift, 0.0)
	w.rotation.y = 0.0
	for k in 40:
		w.call("_animate", 0.05)
	var c := _at + Vector3(0.0, 1.6 + lift * 0.5, 0.0)
	var eye: Vector3 = {"side": Vector3(8.0, 0.4, 0.0), "three": Vector3(5.5, 0.6, -5.5), "front": Vector3(0.0, 0.5, -8.0)}.get(_view, Vector3(8.0, 0.4, 0.0))
	_cam.global_position = c + eye
	_cam.look_at(c, Vector3.UP)

func _process(_d: float) -> bool:
	if _w == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_boss"):
				_w = b
			elif not b.is_queued_for_deletion():
				b.queue_free()
		if _w == null:
			if _s() > 15.0:
				print("WSHOT no Wynard")
				quit()
				return true
			return false
		_ready_t = _s()
	for b in get_nodes_in_group("bots"):
		if not b.get("is_boss") and not b.is_queued_for_deletion():
			b.queue_free()
	if _s() - _ready_t < 3.0:
		return false
	if _cam == null:
		_w.set_physics_process(false)
		_cam = Camera3D.new()
		_cam.fov = 50.0
		_m.add_child(_cam)
		_cam.make_current()
		var lamp := OmniLight3D.new()
		_work_light(lamp)
		_m.add_child(lamp)
		lamp.global_position = _at + Vector3(4.0, 4.0, -3.0)
		var fill := OmniLight3D.new()
		fill.light_energy = 1.2
		fill.omni_range = 18.0
		_m.add_child(fill)
		fill.global_position = _at + Vector3(-5.0, 2.0, 3.0)
		var pl := get_first_node_in_group("player") as Node3D
		if pl != null:
			pl.global_position = _at + Vector3(0.0, 0.2, 30.0)
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			var path := "res://tools/probes/out/wyn_%s_%s.png" % [_poses[_i], _view]
			get_root().get_texture().get_image().save_png(path)
			print("WSHOT ", path)
		return false
	_i += 1
	if _i >= _poses.size():
		quit()
		return true
	_pose(_poses[_i])
	_wait = 4
	return false

func _work_light(l: OmniLight3D) -> void:
	l.light_energy = 3.0
	l.omni_range = 22.0
	l.shadow_enabled = true
