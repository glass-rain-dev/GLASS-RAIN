extends SceneTree
# The Bad Man's second phase (headless; MODE melee or take): he is brought to
# just over half his health while he waits, then a round takes him past it.
# Every change of his state is logged with the time, the rushes left
# (_gauntlet), whether his grin is turned over (_frown), and the toll's time
# (_calm_limit). MODE melee swings at each rush as it arrives (a blow on one
# should send him off to come again, never stun him); MODE take lets each rush
# land and strike. Ends when he is back in the dark after the third. It
# counts his taunts (tagyou.gd): none, in either mode (2026-12-08).
# SHOT=1 (windowed): a picture of his face as it turns over, out/bm_frown.png.
# MASKSHOT=1 (windowed): a soldier wearing his face, frozen, once the grin has
# turned: out/bm_mask.png.
var _t0 := 0
var _m: Node
var _b: Node3D
var _p: Node3D
var _step := 0
var _mark := 0.0
var _last := ""
var _swung_at := -1.0
var _rushes := 0
var _shot_f := 0
var _tags := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	node_added.connect(func(n: Node) -> void:
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("tagyou.gd"):
			_tags += 1)

func _act(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	_p.set("_hp", 9999.0)
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var st := str(_b.get("_state"))
	var line := "%s g%d frown %s" % [st, int(_b.get("_gauntlet")), str(_b.get("_frown"))]
	if line != _last and _step >= 1:
		_last = line
		print("BMP2 %5.2f s  %-9s rushes left %d, frown %s, %.0f m off" % [t - _mark, st, int(_b.get("_gauntlet")), str(_b.get("_frown")), _b.global_position.distance_to(_p.global_position)])
	match _step:
		0:
			if t > 9.0 and st == "hiding":
				if OS.get_environment("MASKSHOT") == "":
					for n in get_nodes_in_group("bots"):
						if n != _b:
							(n as Node).queue_free()
				_p.set_process_input(false)
				_b.set("_hp", float(_b.get("MAX_HP")) * 0.5 + 10.0)
				_b.call("take_damage", 40.0, Vector3.ZERO)
				_mark = t
				_step = 1
		1:
			if OS.get_environment("MASKSHOT") != "":
				if bool(_b.get("_frown")):
					for bone in _b.get("_masks"):
						if is_instance_valid(bone) and (bone as Node).get_child_count() > 0:
							var man := (bone as Node).get_parent().get_parent()
							while man != null and not man.is_in_group("bots"):
								man = man.get_parent()
							if man != null:
								man.set_physics_process(false)
							var mk := (bone as Node).get_child(0) as Node3D
							var face := mk.global_transform * Vector3(0.0, 0.075, -0.125)
							var fwd := mk.global_basis * Vector3(0.0, 0.0, -1.0)
							_p.set_physics_process(false)
							var cam: Camera3D = _p.get("_cam")
							cam.global_position = face + fwd.normalized() * 0.9
							cam.look_at(face)
							_shot_f += 1
							if _shot_f == 5:
								get_root().get_texture().get_image().save_png("res://tools/probes/out/bm_mask.png")
								print("BMP2 shot out/bm_mask.png")
								quit()
							return true if _shot_f >= 5 else false
				return false
			for n in get_nodes_in_group("bots"):
				if n != _b:
					(n as Node).queue_free()
			if OS.get_environment("SHOT") != "" and st == "turning" and bool(_b.get("_frown")):
				var to := (_p.global_position - _b.global_position)
				to.y = 0.0
				_p.global_position = _b.global_position + to.normalized() * 2.6
				_p.call("force_look", _b.global_position + Vector3(0.0, 2.9, 0.0))
				_shot_f += 1
				if _shot_f == 4:
					get_root().get_texture().get_image().save_png("res://tools/probes/out/bm_frown.png")
					print("BMP2 shot out/bm_frown.png")
					quit()
					return true
				return false
			_p.call("force_look", _b.global_position + Vector3(0.0, 1.8, 0.0))
			var dist := _b.global_position.distance_to(_p.global_position)
			if OS.get_environment("MODE") == "melee" and st == "charging" and dist < 6.0 and t - _swung_at > 0.5:
				_swung_at = t
				_act("melee", true)
				_act("melee", false)
			if st == "hiding" and int(_b.get("_gauntlet")) == 0 and bool(_b.get("_frown")):
				print("BMP2 done at %.2f s: back in the dark; the toll's time now %.1f s (was %.1f); stunned ever: %s; taunts %d (should be 0)" % [t - _mark, float(_b.call("_calm_limit")), float(_b.get("CALM_LIMIT")), "see log", _tags])
				quit()
				return true
			if t - _mark > 40.0:
				print("BMP2 timed out in %s" % st)
				quit()
				return true
	return false
