extends SceneTree
# What an anti-tank round leaves hanging in the air (windowed, --resolution
# 1280x720): LVL (default 14, Fallback), AT=x,y,z where you stand (default the
# cave's mouth), YAWS=deg,... (0 looks up the canyon) and PITCH, a real shot
# down each through the fire key, the garrison cleared. SWAP=s puts the pistol
# in your hands s seconds after each shot. For each shot: every impact it made
# with whether anything drawn is there, then AFTER (default 1.2) s on, every
# tracer still up; a picture then, out/atfrozen_<yaw>.png.
var _t0 := 0
var _step := 0
var _mark := 0.0
var _yaws: Array = []
var _y := 0.0
var _swapped := false
var _had := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "14")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	for s in _env("YAWS", "0,20,-20,45").split(",", false):
		_yaws.append(float(s))
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _act(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null or s < 9.0:
		return false
	for b in get_nodes_in_group("bots"):
		(b as Node).queue_free()
	var cam := get_root().get_camera_3d()
	var at := _env("AT", "0,0.1,6").split_floats(",")
	match _step:
		0:
			_act("weapon_atrifle", false)
			if _yaws.is_empty():
				return true
			_y = _yaws[0]
			p.global_position = Vector3(at[0], at[1], at[2])
			p.rotation.y = deg_to_rad(_y)
			p.set("_pitch", deg_to_rad(float(_env("PITCH", "2"))))
			if s - _mark > 3.0:
				_yaws.pop_front()
				_had.clear()
				for c in current_scene.get_children():
					_had[c.get_instance_id()] = true
				_act("fire", true)
				_swapped = false
				_step = 1
				_mark = s
		1:
			if s - _mark > 0.05:
				_act("fire", false)
			if _env("SWAP", "") != "" and not _swapped and s - _mark > float(_env("SWAP", "0")):
				_swapped = true
				_act("weapon_pistol", true)
			for c in current_scene.get_children():
				if not _had.has(c.get_instance_id()):
					_had[c.get_instance_id()] = true
					if c is Node3D:
						print("  %.2f %s %s at %s, %.0f m off" % [s - _mark, c.get_class(), (c as Node3D).name, str((c as Node3D).global_position.snappedf(0.1)), cam.global_position.distance_to((c as Node3D).global_position)])
			if s - _mark > float(_env("AFTER", "1.2")):
				for g in get_nodes_in_group("weapon"):
					for i in (g.get("_tracers") as Array).size():
						var tr: MeshInstance3D = g.get("_tracers")[i]
						if tr.visible:
							print("ATFROZEN yaw %.0f: a tracer still up, life %.3f, %s to %.0f m long" % [_y, g.get("_tracer_life")[i], str(tr.global_position), tr.scale.z])
				print("ATFROZEN yaw %.0f passes %s" % [_y, str(get_nodes_in_group("weapon").map(func(g: Node) -> Variant: return g.get("last_passes")))])
				get_root().get_texture().get_image().save_png("res://tools/probes/out/atfrozen_%d.png" % int(_y))
				_act("weapon_pistol", false)
				if _swapped:
					_act("weapon_atrifle", true)
				_step = 0
				_mark = s
	return false
