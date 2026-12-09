extends SceneTree
# A man pulverized by the anti-tank rifle (windowed, --resolution 1280x720;
# LVL default 8, the Shoreline). Clears the garrison, stands a KIND (default
# rifle) AWAY (default 7) m in front of you, then fires the real rifle at his
# chest through the fire key and photographs from your eye at SHOTS (seconds
# after the shot, default 0.08,0.3,0.8,2.5) to out/pulp_<s>.png. Prints whether
# he was hidden (nothing of him to fall) or left a ragdoll.
const Fx = preload("res://scripts/fx.gd")
var _t0 := 0
var _step := 0
var _mark := 0.0
var _man: Node3D = null
var _shots: Array = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	for s in _env("SHOTS", "0.08,0.3,0.8,2.5").split(",", false):
		_shots.append(float(s))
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
	if p == null:
		return false
	p.set("_hp", 99999.0)
	match _step:
		0:
			if s > 9.0:
				for b in get_nodes_in_group("bots"):
					if b.get("is_boss") != true:
						(b as Node).queue_free()
				_step = 1
				_mark = s
		1:
			if s - _mark > 1.0:
				var f := -p.global_basis.z
				f.y = 0.0
				var at := p.global_position + f.normalized() * float(_env("AWAY", "7"))
				current_scene.call("spawn_add", at, _env("KIND", "rifle"))
				_step = 2
				_mark = s
		2:
			for b in get_nodes_in_group("bots"):
				if b.get("_dead") != true:
					_man = b
			if _man != null and s - _mark > 1.5:
				_man.set("_fire_t", 99.0)
				var cam := p.get_viewport().get_camera_3d()
				var chest := _man.global_position + Vector3(0.0, 1.5 * float(_man.get("_scale")), 0.0)
				cam.look_at(chest)
				_step = 3
				_mark = s
		3:
			var cam := p.get_viewport().get_camera_3d()
			cam.look_at(_man.global_position + Vector3(0.0, 1.5 * float(_man.get("_scale")), 0.0))
			if s - _mark > 1.5:
				_act("fire", true)
				_step = 4
				_mark = s
		4:
			if s - _mark > 0.05:
				_act("fire", false)
			if bool(_man.get("_dead")) and _step == 4:
				print("PULP dead: visible %s, ragdoll %s, physics %s" % [str(_man.visible), str(_man.get("_ragdoll") != null), str(_man.is_physics_processing())])
				_step = 5
				_mark = s
			elif s - _mark > 3.0:
				print("PULP he did not die (hp %s)" % str(_man.get("_hp")))
				return true
		5:
			if not _shots.is_empty() and s - _mark >= float(_shots[0]):
				var img := get_root().get_texture().get_image()
				img.save_png("res://tools/probes/out/pulp_%s.png" % str(_shots[0]))
				_shots.pop_front()
			if _shots.is_empty():
				return true
	return false
