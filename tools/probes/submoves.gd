extends SceneTree
# A SubOperative's moves filmed (windowed, --resolution 1280x720): boots LVL
# (default 8, open ground), clears the garrison, stands one SubOperative (DROWNED=1
# a drowned one) AWAY m (default 14) before you, lets him settle, then for each of
# MOVES (default dash,hop,back,leap,run) slows time to SLOW (default 0.2), makes
# the move and takes FRAMES (default 10) pictures from his side over the move's
# SECS (game seconds, per move below), the camera following him, cropped round
# him into one strip each: out/sm_<move>.png. Moves: dash (along the floor, the
# afterimages), hop (aside, a cartwheel), hop0 (aside, none), back (leap back off
# you, back over), back2 (with the second jump), leap (a leap across with a second
# jump: a front somersault off it), leap1 (a single leap, the split), run (his
# run along the navmesh), land (dropped from 3 m: the crouch). Prints each frame's
# state (air, flip, tuck, crouch, dash, speed).
var _t0 := 0
var _m: Node
var _p: Node3D
var _b: Node3D
var _cam: Camera3D
var _moves: PackedStringArray
var _mi := -1
var _phase := 0          # 0 boot, 1 settle, 2 filming
var _t := 0.0
var _shots: Array = []
var _next_shot := 0.0
var _secs := 0.8
var _dir := Vector3.ZERO
var _frames := 10
var _slow := 0.2
var _game := 0.0
var _last_ms := 0
var _to := Vector3.FORWARD

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()
	_moves = _env("MOVES", "dash,hop,back,leap,run").split(",")
	_frames = int(_env("FRAMES", "10"))
	_slow = float(_env("SLOW", "0.2"))

func _floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0))
	q.collision_mask = 1
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p

func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if _last_ms > 0:
		_game += float(now - _last_ms) * 0.001 * Engine.time_scale
	_last_ms = now
	var el := (now - _t0) / 1000.0
	if _phase == 0:
		if el < 6.0:
			return false
		var map := get_root().get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			return false
		_p = get_first_node_in_group("player") as Node3D
		_p.set("_hp", 1000000.0)
		_p.set_physics_process(false)
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		for n in get_root().find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		var fwd := -_p.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var at := NavigationServer3D.map_get_closest_point(map, _p.global_position + fwd * float(_env("AWAY", "14")))
		_m.call("_spawn_bot", at, false, false, false, false, false, false, false, false, _env("DROWNED", "0") == "1", false, false, true)
		_cam = Camera3D.new()
		_cam.fov = 50.0
		get_root().add_child(_cam)
		_cam.make_current()
		_phase = 1
		_t = el
		return false
	if _b == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_subop"):
				_b = b
		if _b == null:
			return false
	if not is_instance_valid(_b):
		print("SM he is gone")
		return true
	# keep him from making moves of his own between ours
	_b.set("_so_hop_cd", 99.0)
	if _phase == 1:
		_b.set("_so_rush_t", 0.0)
		_b.set("_so_plant_t", 99.0)
		_b.set("_so_goal", _b.global_position)
		_b.set("_so_pick_t", 99.0)
		_aim_cam(Vector3.RIGHT)
		if el - _t < 2.0:
			return false
		_mi += 1
		if _mi >= _moves.size():
			print("SM done")
			return true
		_start(_moves[_mi])
		_phase = 2
		_shots = []
		_game = 0.0
		_next_shot = 0.0
		Engine.time_scale = _slow
		return false
	# filming
	_aim_cam(_dir)
	if _game >= _next_shot and _shots.size() < _frames:
		_next_shot += _secs / float(_frames - 1)
		var img := get_root().get_texture().get_image()
		var sp := _cam.unproject_position(_b.global_position + Vector3(0, 1.2, 0))
		_shots.append([img, sp])
		var v: Vector3 = _b.velocity
		print("SM %s %d t=%.2f air=%s flip=%.2f tuck=%.2f crouch=%.2f dash=%.2f v=%.1f vy=%.1f floor=%s" % [_moves[_mi], _shots.size(), _game,
			_b.get("_so_air"), float(_b.get("_so_flip_t")), float(_b.call("_so_tuck")), float(_b.call("_so_crouch")),
			float(_b.get("_so_dash_t")), Vector2(v.x, v.z).length(), v.y, _b.call("is_on_floor")])
	if _shots.size() >= _frames:
		_sheet(_moves[_mi])
		Engine.time_scale = 1.0
		_phase = 1
		_t = el
	return false

func _aim_cam(d: Vector3) -> void:
	var side := d.cross(Vector3.UP).normalized()
	if side.length() < 0.5:
		side = Vector3.RIGHT
	if side.dot(_to) < 0.0:
		side = -side          # (on your side of him: his front three-quarter)
	var c := _b.global_position + Vector3(0, 1.1, 0)
	_cam.global_position = c + (side + d * 0.35).normalized() * 7.5 + Vector3(0, 0.6, 0)
	_cam.look_at(c, Vector3.UP)

func _start(move: String) -> void:
	var b := _b
	var ppos := _p.global_position
	var to := ppos - b.global_position
	to.y = 0.0
	to = to.normalized()
	_to = to
	var aside := Vector3(-to.z, 0.0, to.x)
	b.set("_so_plant_t", 99.0)
	_secs = 0.8
	match move:
		"dash":
			_dir = aside
			if not b.call("_so_dash", aside):
				_dir = -aside
				print("SM dash one way blocked: ", b.call("_so_dash", -aside))
			_secs = 0.5
		"hop", "hop0":
			_dir = aside
			b.velocity = aside * float(b.get("SUBOP_HOP")) + Vector3.UP * float(b.get("SUBOP_HOP_UP"))
			b.set("_so_second", 0.0)
			b.set("_so_land_y", b.global_position.y)
			b.call("move_and_slide")
			b.call("_so_launch", 0.6)
			if move == "hop":
				b.call("_so_flip_start", 1.0)
			_secs = 0.6
		"back", "back2":
			_dir = -to
			b.velocity = -to * float(b.get("SUBOP_BACK")) + Vector3.UP * float(b.get("SUBOP_BACK_UP"))
			b.set("_so_second", float(b.get("SUBOP_JUMP")) * 0.7 if move == "back2" else 0.0)
			b.set("_so_land_y", b.global_position.y)
			b.call("move_and_slide")
			b.call("_so_launch", 0.35)
			if move == "back":
				b.call("_so_flip_start", 1.0)
			_secs = 1.15 if move == "back2" else 0.65
		"leap", "leap1":
			_dir = aside
			b.velocity = aside * 9.0 + Vector3.UP * float(b.get("SUBOP_JUMP"))
			b.set("_so_second", 7.0 if move == "leap" else 0.0)
			b.set("_so_land_y", b.global_position.y)
			b.call("move_and_slide")
			b.call("_so_launch", 1.2)
			_secs = 1.2 if move == "leap" else 0.8
		"run":
			_dir = aside
			var map := get_root().get_world_3d().navigation_map
			b.set("_so_goal", NavigationServer3D.map_get_closest_point(map, b.global_position + aside * 30.0))
			b.set("_so_pick_t", 99.0)
			b.set("_repath_t", 0.0)
			_secs = 1.0
		"land":
			_dir = aside
			b.global_position += Vector3.UP * 3.0
			b.velocity = Vector3.ZERO
			b.set("_so_land_y", b.global_position.y - 3.0)
			b.call("move_and_slide")
			b.call("_so_launch", 0.6)
			_secs = 0.9
	print("SM start ", move, " in view ", b.call("_in_view"))

func _sheet(move: String) -> void:
	var w := 300
	var h := 420
	var out := Image.create(w * _shots.size(), h, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		var img: Image = _shots[i][0]
		img.convert(Image.FORMAT_RGB8)
		var sp: Vector2 = _shots[i][1]
		var r := Rect2i(int(sp.x) - w / 2, int(sp.y) - h / 2, w, h)
		r.position.x = clampi(r.position.x, 0, img.get_width() - w)
		r.position.y = clampi(r.position.y, 0, img.get_height() - h)
		out.blit_rect(img, r, Vector2i(i * w, 0))
	var path := "res://tools/probes/out/sm_%s%s.png" % [move, "_d" if _env("DROWNED", "0") == "1" else ""]
	out.save_png(path)
	print("SM saved ", path)
