extends SceneTree
# Photos of a brute (run windowed: --resolution 1280x720): boots map LVL
# (default 0), clears the garrison, stands a brute and a rifleman (for scale)
# side by side, freezes them, and for each pose in POSES (patrol, aim, walk,
# fire; dead: killed for real and photographed once he has fallen) poses them
# and shoots VIEWS (three, front, side, rside, back, hands, rhands, low, top, face, rface;
# farNN: from his front NN metres off at the game's own field of view, e.g. far25).
# KIND=rifle photographs a plain rifleman (the mainline soldier) as the subject.
# BURN=1 sets them alight (DRAGON'S BREATH's film, well taken). AWAY sets how far out from the player they stand (default 30 m); INFESTED=1
# spawns them as THE HOST's raised dead; KIND=signalman (elite, artillery, sniper, subop with DROWNED=1 the drowned one, runner: POSES also run, charge, swing, cut, lunge) stands him in
# the brute's place; KIND=brute ELITE=1 the elite brute, a plain brute beside him. Env TAG
# names the set. Files: tools/probes/out/brute_<tag>_<pose>_<view>.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _b: Node3D           # the brute
var _r: Node3D           # the rifleman beside him
var _cam: Camera3D
var _poses: PackedStringArray
var _views: PackedStringArray
var _tag := "now"
var _stage := 0
var _i := 0
var _j := 0
var _wait := 0
var _base := Vector3.ZERO
var _fwd := Vector3.FORWARD

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_poses = (OS.get_environment("POSES") if OS.get_environment("POSES") != "" else "patrol,aim,walk").split(",")
	_views = (OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "three,side,hands").split(",")
	if OS.get_environment("TAG") != "":
		_tag = OS.get_environment("TAG")

func _floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0))
	q.collision_mask = 1
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p

func _setup() -> void:
	var player := get_first_node_in_group("player") as Node3D
	player.set("_hp", 1000000.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var pf := -player.global_transform.basis.z
	pf.y = 0.0
	_fwd = pf.normalized()
	_base = _floor_at(player.global_position + _fwd * float(OS.get_environment("AWAY") if OS.get_environment("AWAY") != "" else "30"))
	var side := _fwd.cross(Vector3.UP).normalized()
	var inf := OS.get_environment("INFESTED") != ""     # THE HOST's raised dead
	var kind := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "brute"
	var eb := kind == "brute" and OS.get_environment("ELITE") == "1"      # the elite brute
	_m.call("_spawn_bot", _base, kind == "brute", false, kind == "runner", false, false, kind == "sniper", kind == "signalman", kind == "artillery",
		OS.get_environment("DROWNED") == "1", inf, kind == "elite" or eb, kind == "subop")
	_m.call("_spawn_bot", _base - side * (5.5 if eb else 4.0), eb, false, false, false, false, false, false, false, false, inf)   # (beside the elite brute, a plain one)

func _grab() -> void:
	if OS.get_environment("KIND") == "rifle":
		# (two plain riflemen: the first is the subject)
		var two := get_nodes_in_group("bots")
		_b = two[0]
		_r = two[1]
	for b in get_nodes_in_group("bots") if OS.get_environment("KIND") != "rifle" else []:
		if OS.get_environment("ELITE") == "1" and OS.get_environment("KIND") in ["", "brute"]:
			if b.get("is_elite"):
				_b = b
			else:
				_r = b
		elif b.get("is_brute") or b.get("is_signalman") or b.get("is_elite") or b.get("is_artillery") or b.get("is_sniper") or b.get("is_runner") or b.get("is_subop"):
			_b = b
		else:
			_r = b
	for b: Node3D in [_b, _r]:
		if OS.get_environment("BURN") == "1":
			b.call("ignite", 60.0)
			for k in 30:
				(b.get("_fire") as RefCounted).call("tick", 0.05, 60.0, Vector3.ZERO)
		b.set_physics_process(false)
		b.set_process(false)
		b.set("_player", null)
		b.rotation.y = atan2(_fwd.x, _fwd.z)      # facing back toward the player's spot
	if _b.get("is_runner"):
		# (a runner readies on a man within reach and in sight: a stand-in 3 m before him)
		var tgt := Node3D.new()
		get_root().add_child(tgt)
		tgt.global_position = _b.global_position - _b.global_transform.basis.z * 3.0 + Vector3(0, 1.2, 0)
		_b.set("_player", tgt)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	get_root().add_child(_cam)
	_cam.make_current()

func _pose(name: String) -> void:
	if name == "dead":
		# killed for real: he falls and the Maul drops (the frames run before the photo)
		for v: Node3D in [_b, _r]:
			v.set_physics_process(true)
			v.set_process(true)
			v.call("take_damage", float(OS.get_environment("KILL") if OS.get_environment("KILL") != "" else "500"), v.global_position + Vector3(0, 1.4 * float(v.get("_scale")), 0))
		_wait = int(OS.get_environment("DEADWAIT")) if OS.get_environment("DEADWAIT") != "" else 400
		return
	for b: Node3D in [_b, _r]:
		var face: Vector3 = -(b as Node3D).global_transform.basis.z
		var aim: Vector3 = (b as Node3D).global_position + face * 14.0 + Vector3(0, 1.4, 0)
		b.set("_aim_pos", aim)
		b.set("_aim_init", true)
		b.set("_can_see", name != "patrol" and name != "walk")
		b.velocity = Vector3.ZERO
		if name == "walk":
			b.velocity = face * (3.0 * float(b.get("_scale")))
		if name == "run" or name == "charge":
			b.velocity = face * (10.5 if b.get("is_runner") else 6.0)
			b.set("_can_see", name == "charge")
		if name == "ready":
			b.set("_can_see", true)
		for k in 120:
			b.call("_animate", 1.0 / 60.0)
		if (name == "swing" or name == "cut") and b.get("is_runner"):
			# (the runner's cut, caught as the blade goes through: swing at 0.3 of it, cut at 0.5)
			b.set("_ready_amt", 1.0)
			b.set("_swing_t", float(b.get("RUNNER_CUT_TIME")) * (0.7 if name == "swing" else 0.5))
			b.call("_animate", 1.0 / 60.0)
		if name == "lunge" and b.get("is_runner"):
			b.set("_ready_amt", 1.0)
			b.set("_lunge_t", float(b.get("RUNNER_LUNGE_TIME")) * 0.6)
			b.velocity = face * 12.5 + Vector3.UP * 2.0
			for k in 6:
				b.call("_animate", 1.0 / 60.0)
		if name == "fire":
			# the shot's own recoil, caught near its peak (~0.12 s on)
			if b.get("is_brute"):
				b.set("_gun_recoil", 0.5)
				b.call("_brute_recoil")
			else:
				b.set("_kickv", 6.0)
				b.set("_gun_recoil", 0.25)
			for k in 7:
				b.call("_animate", 1.0 / 60.0)
		b.velocity = Vector3.ZERO

func _view(name: String) -> void:
	var c := _b.global_position + Vector3(0, 1.6, 0)
	var f := -_b.global_transform.basis.z
	var r := _b.global_transform.basis.x
	var off := f * 6.0 + r * 3.0 + Vector3(0, 0.5, 0)
	_cam.fov = 50.0
	if name.begins_with("far"):
		# as you would see him in play: the game's field of view (player.gd FOV), from
		# eye height, FARnn metres off his front (far15, far25, far40)
		_cam.fov = preload("res://scripts/player.gd").FOV
		_cam.global_position = _b.global_position + f * float(name.substr(3)) + Vector3(0, 1.7, 0)
		_cam.look_at(_b.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		return
	match name:
		"front": off = f * 6.5 + Vector3(0, 0.3, 0)
		"side": off = r * -6.5 + Vector3(0, 0.2, 0)
		"rside": off = r * 6.5 + Vector3(0, 0.2, 0)
		"back": off = -f * 5.5 - r * 2.5 + Vector3(0, 0.8, 0)
		"low": off = f * 4.0 - r * 2.0 + Vector3(0, -0.8, 0)
		"hands":
			c = _b.global_position + Vector3(0, 1.75, 0) + f * 0.4
			off = f * 2.2 - r * 1.4 + Vector3(0, 0.4, 0)
		"rhands":
			c = _b.global_position + Vector3(0, 1.75, 0) + f * 0.4
			off = f * 2.2 + r * 1.6 + Vector3(0, 0.4, 0)
		"close":
			c = _b.global_position + Vector3(0, 1.15 * float(_b.get("_scale")), 0)
			off = f * 2.6 + r * 1.2 + Vector3(0, 0.25, 0)
		"rclose":
			c = _b.global_position + Vector3(0, 1.15 * float(_b.get("_scale")), 0)
			off = -f * 2.4 - r * 1.1 + Vector3(0, 0.35, 0)
		"eyes":
			c = _b.global_position + Vector3(0, 1.69 * float(_b.get("_scale")), 0)
			off = f * 1.1 + r * 0.25 + Vector3(0, 0.02, 0)
		"face":
			c = _b.global_position + Vector3(0, 1.66 * float(_b.get("_scale")), 0)
			off = f * 1.8 - r * 0.6 + Vector3(0, 0.1, 0)
		"rface":
			c = _b.global_position + Vector3(0, 1.62 * float(_b.get("_scale")), 0)
			off = f * 1.1 + r * 1.0 + Vector3(0, 0.05, 0)
		"top":
			c = _b.global_position + Vector3(0, 2.0, 0)
			off = f * 1.5 + Vector3(0, 3.5, 0)
	_cam.global_position = c + off
	_cam.look_at(c, Vector3.UP)

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	match _stage:
		0:
			if get_first_node_in_group("player") != null and s > 10.0:
				_setup()
				_stage = 1
				_wait = 20
		1:
			_wait -= 1
			if _wait <= 0:
				_grab()
				_stage = 2
		2:
			if _j == 0:
				_wait = 0
				_pose(_poses[_i])
			_view(_views[_j])
			_wait = maxi(_wait, 6)
			_stage = 3
		3:
			_wait -= 1
			if _wait <= 0:
				var path := "%sbrute_%s_%s_%s.png" % [OUT, _tag, _poses[_i], _views[_j]]
				get_root().get_texture().get_image().save_png(path)
				print("SHOT ", path)
				_j += 1
				if _j >= _views.size():
					_j = 0
					_i += 1
				if _i >= _poses.size():
					quit()
					return true
				_stage = 2
	return false
