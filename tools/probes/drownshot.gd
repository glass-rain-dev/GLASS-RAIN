extends SceneTree
# ACT II's drowned beside the living (windowed: --resolution 1280x720
# --audio-driver Dummy). On LVL (default 8) the garrison cleared, a pair of each
# of KINDS (rifle, runner, brute, sniper, warden, signalman, artillery, elite,
# drone, minelayer, erilim, mangler), the living one on the left and the drowned
# one on the right, held still and posed. VIEWS: near, or farNN (NN metres off,
# at the game's own field of view, from your eye). WARN=0..1 lights the drones'
# water as if about to fire; DEAD=1 kills the pair and photographs them 0.25 s
# and 1.2 s after instead. Out to out/drown_<kind>_<view>.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _p: Node3D
var _cam: Camera3D
var _step := 0
var _f := 0
var _at := Vector3.ZERO
var _fw := Vector3.FORWARD
var _kinds: PackedStringArray
var _views: PackedStringArray
var _k := 0
var _v := 0
var _pair: Array = []
var _mark := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	OS.set_environment("ACT", "2")
	OS.set_environment("DROWNED_SHARE", "0")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_kinds = _env("KINDS", "rifle,runner,brute,drone,erilim,mangler").split(",")
	_views = _env("VIEWS", "near,far15,far30").split(",")
	change_scene_to_file("res://main.tscn")
	_t0 = Time.get_ticks_msec()

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 8, 0), p + Vector3(0, -20, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _shot(name: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + name)
	print("DROWNSHOT ", name)

func _air() -> bool:
	return _kinds[_k] in ["drone", "minelayer", "erilim"]

func _wide() -> float:
	return {"erilim": 9.0, "mangler": 4.5, "brute": 2.6}.get(_kinds[_k], 1.9)

func _spot(i: int) -> Vector3:
	var side := _fw.cross(Vector3.UP)
	var p := _floor(_at + _fw * 34.0 + side * (_wide() * (float(i) - 0.5)))
	if _air():
		p.y = _floor(_at + _fw * 34.0).y + (3.0 if _kinds[_k] == "erilim" else 1.0)
	return p

func _spawn() -> void:
	for b in get_nodes_in_group("bots"):
		b.free()
	var k := _kinds[_k]
	for i in 2:
		var wet := i == 1
		var p := _spot(i) + Vector3.UP * 0.1
		if k == "mangler":
			var m := CharacterBody3D.new()
			m.set_script(load("res://scripts/mangler.gd"))
			m.set("drowned", wet)
			m.position = p
			_m.add_child(m)
		else:
			_m.call("_spawn_bot", p, k == "brute", false, k == "runner", k == "drone", k == "warden", k == "sniper", k == "signalman",
				k == "artillery", wet, false, k == "elite", false, k == "minelayer", k == "erilim")
	_pair = []
	for b in get_nodes_in_group("bots"):
		_pair.append(b)

func _pose() -> void:
	for i in _pair.size():
		var b: Node3D = _pair[i]
		b.global_position = _spot(1 if b.get("drowned") else 0)
		b.rotation.y = atan2(_fw.x, _fw.z) + (0.35 if _air() else 0.2) + (PI if _kinds[_k] == "mangler" else 0.0)
		b.set_physics_process(false)
		if b.get("drowned") and b.get("_film") != null and _air():
			b.get("_film").set_shader_parameter("warn", float(_env("WARN", "0")))

func _place(v: String) -> void:
	var mid := (_spot(0) + _spot(1)) * 0.5
	if v.begins_with("far"):
		_cam.fov = preload("res://scripts/player.gd").FOV
		_cam.global_position = _floor(mid - _fw * float(v.substr(3))) + Vector3.UP * 1.7
		_cam.look_at(mid + Vector3.UP * (1.4 if not _air() else 1.0), Vector3.UP)
		return
	_cam.fov = 50.0
	var back := {"erilim": 15.0, "mangler": 9.0, "brute": 5.6, "drone": 3.6, "minelayer": 3.6}.get(_kinds[_k], 4.2) as float
	var up := {"erilim": 1.5, "mangler": 3.2, "drone": 1.3, "minelayer": 1.3}.get(_kinds[_k], 1.35) as float
	_cam.global_position = mid - _fw * back + Vector3.UP * (up + 0.4)
	_cam.look_at(mid + Vector3.UP * up, Vector3.UP)

func _process(_d: float) -> bool:
	if _p == null or not is_instance_valid(_p):
		_p = get_first_node_in_group("player") as Node3D
		return false
	if Time.get_ticks_msec() - _t0 < 8000:
		return false
	_f += 1
	match _step:
		0:
			_m = current_scene
			for n in get_root().find_children("*", "CanvasLayer", true, false):
				(n as CanvasLayer).visible = false
			_fw = -_p.global_transform.basis.z
			_fw.y = 0.0
			_fw = _fw.normalized()
			_at = _floor(_p.global_position)
			_p.process_mode = Node.PROCESS_MODE_DISABLED
			_cam = Camera3D.new()
			_m.add_child(_cam)
			_step = 1
			_f = 0
		1:
			_spawn()
			_step = 2
			_f = 0
		2:
			if _f == 12:
				_pose()
				_place(_views[_v])
				_cam.make_current()
			if _f == 24 and _env("DEAD", "") == "1":
				for b: Node in _pair:
					b.set_physics_process(true)
					b.call("take_damage", 99999.0, (b as Node3D).global_position + Vector3.UP * 1.2)
				_mark = Time.get_ticks_msec()
				_step = 3
			elif _f == 26:
				_shot("drown_%s_%s.png" % [_kinds[_k], _views[_v]])
				_v += 1
				_f = 11
				if _v >= _views.size():
					_next()
		3:
			var t := Time.get_ticks_msec() - _mark
			if _v == 0 and t > 250:
				_shot("drown_%s_dead0.png" % _kinds[_k])
				_v = 1
			elif _v == 1 and t > 1200:
				_shot("drown_%s_dead1.png" % _kinds[_k])
				_next()
	return false

func _next() -> void:
	_v = 0
	_k += 1
	_step = 1
	if _k >= _kinds.size():
		quit()
