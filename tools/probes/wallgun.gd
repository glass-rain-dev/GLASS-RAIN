extends SceneTree
# What you hold against a wall (player.gd _held_clear, _lift_tick). A bare deck in
# the air over LVL (default 8) with a pale wall on it, you before it.
# Windowed: GUNS=rifle,pistol,... (default all), DISTS=1.6,0.9,0.45 (from your
# eye to the wall), a picture each: out/wall_<gun>_<n>.png. WHERE=front (default),
# side (it runs along your right hand), post (a thin post ahead and right), floor
# (looking down at the deck). DO=fire, aim, reload or melee holds that. UPG=key,...
# FORCE=0.2: in the open, the same picture at true size and drawn at that share of
# it (out/wall_<gun>_a.png, _b.png), and how far apart the two are.
# Headless: SWEEP=n: each gun, you turned and set n ways about the wall and the post;
# how many of its parts' corners had something between them and your eye, with the
# least it was drawn at, and what the sweeps cost.
var _t0 := 0
var _p: Node3D
var _cam: Camera3D
var _box: StaticBody3D
var _post: StaticBody3D
var _guns: PackedStringArray
var _dists: PackedStringArray
var _i := 0
var _j := 0
var _wait := 0.0
var _st := 0
const DECK := Vector3(0.0, 60.0, 20.0)

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	for k in OS.get_environment("UPG").split(",", false):
		(ms.get("_upgrades") as Dictionary)[k] = true
	_guns = _env("GUNS", "pistol,smg,rifle,shotgun,launcher,lmg,atrifle").split(",")
	_dists = _env("DISTS", "1.6,0.9,0.45").split(",")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()

func _solid(size: Vector3, at: Vector3, col: Color) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.9
	bm.material = mat
	mi.mesh = bm
	b.add_child(mi)
	current_scene.add_child(b)
	b.global_position = at
	return b

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _place(d: float) -> void:
	var where := _env("WHERE", "front")
	var eye := DECK + Vector3(0.0, 0.5, 0.0)
	_p.global_position = eye
	_p.set("velocity", Vector3.ZERO)
	_p.rotation = Vector3.ZERO
	_cam.rotation.x = -1.2 if where == "floor" else 0.0
	_box.global_position = DECK + (Vector3(d + 0.2, 2.0, -2.5) if where == "side" else Vector3(0.0, 2.0, -d - 0.2))
	_box.rotation.y = PI * 0.5 if where == "side" else 0.0
	_post.global_position = DECK + Vector3(0.22, 2.0, -d)
	if where == "post" or where == "floor":
		_box.global_position.y -= 30.0
	if where != "post":
		_post.global_position.y -= 30.0

# How many corners of what is held have something between them and the eye.
func _clipped() -> Vector2i:
	var bad := 0
	var all := 0
	var eye := _cam.global_position
	var space := _p.get_world_3d().direct_space_state
	for n: MeshInstance3D in (_p.get("_hand") as Node3D).find_children("*", "MeshInstance3D", true, false):
		if not n.is_visible_in_tree() or n.mesh == null:
			continue
		var bb := n.mesh.get_aabb()
		for c in 8:
			var at := n.global_transform * bb.get_endpoint(c)
			if (_cam.global_transform.affine_inverse() * at).z > -_cam.near:
				continue                    # (behind the eye: never drawn)
			all += 1
			var q := PhysicsRayQueryParameters3D.create(eye, at, 1, [(_p as CollisionObject3D).get_rid()])
			if not space.intersect_ray(q).is_empty():
				bad += 1
	return Vector2i(bad, all)

func _shot(name: String) -> Image:
	var img := get_root().get_texture().get_image()
	img.save_png("res://tools/probes/out/%s.png" % name)
	return img

func _process(d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player")
	if _p == null or s < 5.0:
		return false
	_cam = _p.get("_cam")
	_p.set("_hp", 9999.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	if _box == null:
		_solid(Vector3(24.0, 1.0, 24.0), DECK + Vector3(0.0, -0.5, 0.0), Color(0.34, 0.34, 0.36))
		_box = _solid(Vector3(8.0, 4.0, 0.4), DECK, Color(0.72, 0.7, 0.66))
		_post = _solid(Vector3(0.07, 4.0, 0.07), DECK, Color(0.75, 0.4, 0.2))
		_p.call("_set_weapon_key", _guns[0])
		var lamp := OmniLight3D.new()       # (something to see it by)
		lamp.omni_range = 12.0
		lamp.light_energy = 1.6
		current_scene.add_child(lamp)
		lamp.global_position = DECK + Vector3(-1.6, 3.4, 1.5)
		_place(9.0)
		_wait = 1.2
	_wait -= d
	if _wait > 0.0:
		return false
	if _env("SWEEP", "") != "":
		return _sweep(int(_env("SWEEP", "300")))
	if _env("FORCE", "") != "":
		return _force()
	match _st:
		0:
			_place(float(_dists[_j]))
			if _env("DO", "") != "":
				_act(_env("DO", ""), true)
			_wait = float(_env("SETTLE", "0.9"))
			_st = 1
		1:
			var c := _clipped()
			_shot("wall_%s_%d%s" % [_guns[_i], _j, _env("TAG", "")])
			print("WALLGUN %s %s m: lift %.2f, drawn at %.2f, near %.4f, corners behind something %d of %d" % [_guns[_i], _dists[_j],
				float(_p.get("_lift_k")), float(_p.get("_held_k")), _cam.near, c.x, c.y])
			if _env("DO", "") != "":
				_act(_env("DO", ""), false)
			_j += 1
			if _j >= _dists.size():
				_j = 0
				_i += 1
				if _i >= _guns.size():
					quit()
					return true
				_p.call("_set_weapon_key", _guns[_i])
			_place(float(_dists[_j]))
			_wait = 0.3 if _env("DO", "") != "" else 0.05
			_st = 0
	return false

func _force() -> bool:
	match _st:
		0:
			_place(9.0)
			_wait = 1.0
			_st = 1
		1:
			_p.set_physics_process(false)      # (the same instant twice)
			for w in get_nodes_in_group("weapon"):
				(w as Node).set_physics_process(false)
			_p.set_process(false)
			_wait = 0.3
			_st = 2
		2:
			_p.set_meta("a", _shot("wall_%s_a" % _guns[_i]))
			var k := float(_env("FORCE", "0.2"))
			var v: Node3D = _p.get("_view")
			v.scale *= k
			_cam.near *= k
			_wait = 0.3
			_st = 3
		3:
			var a: Image = _p.get_meta("a")
			var b := _shot("wall_%s_b" % _guns[_i])
			var sum := 0.0
			var worst := 0.0
			var n := 0
			for y in range(a.get_height() / 3, a.get_height(), 2):
				for x in range(a.get_width() / 3, a.get_width(), 2):
					var e := absf(a.get_pixel(x, y).get_luminance() - b.get_pixel(x, y).get_luminance())
					sum += e
					worst = maxf(worst, e)
					n += 1
			print("WALLGUN %s drawn at %s: mean difference %.4f, worst %.3f" % [_guns[_i], _env("FORCE", "0.2"), sum / float(n), worst])
			quit()
			return true
	return false

func _sweep(n: int) -> bool:
	if _st == 0:
		_wait = 0.7                          # (the gun up)
		_st = 1
		return false
	if _st == 1:
		seed(5)
		_p.set_physics_process(false)
		var bad := 0
		var worst := 0
		var least := 1.0
		var us := 0
		for i in n:
			_place(randf_range(0.42, 2.2))
			_box.global_position.y = DECK.y + 2.0
			_post.global_position = DECK + Vector3(randf_range(-0.5, 0.6), 2.0, -randf_range(0.45, 1.6)) if i % 3 == 0 else DECK + Vector3.DOWN * 30.0
			_p.rotation.y = randf_range(-1.6, 1.6)
			_cam.rotation.x = randf_range(-1.35, 1.2)
			_p.set("_lift_k", 0.0 if i % 2 == 0 else 1.0)
			for b: Node3D in [_box, _post]:
				PhysicsServer3D.body_set_state((b as StaticBody3D).get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, b.global_transform)
				b.force_update_transform()
			var t := Time.get_ticks_usec()
			_p.call("_held_clear")
			us += Time.get_ticks_usec() - t
			(_p.get("_hand") as Node3D).force_update_transform()
			var c := _clipped()
			least = minf(least, float(_p.get("_held_k")))
			if c.x > 0:
				bad += 1
				worst = maxi(worst, c.x)
		print("WALLGUN %s: %d of %d ways with any corner behind something (at worst %d corners); drawn at %.3f at the least; %d us a frame" % [_guns[_i], bad, n, worst, least, us / n])
		_p.set_physics_process(true)
		_i += 1
		if _i >= _guns.size():
			quit()
			return true
		_p.call("_set_weapon_key", _guns[_i])
		_place(9.0)
		_wait = 1.0
	return false
