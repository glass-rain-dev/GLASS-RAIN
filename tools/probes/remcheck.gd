extends SceneTree
# REMEMBRANCE (scripts/remembrance.gd, ACT II), headless or windowed (SHOT=1,
# --resolution 1280x720 --audio-driver Dummy, no --fixed-fps).
# MODE=world (LVL default 8): the charge (drowned ones killed as your rounds
#   would, the sums printed), you run and fire for 2 s as it is, then C through
#   the real key and the same again in it: how far you went, the rounds fired, how
#   far a man of the garrison went, how long it lasted by the wall's clock; one
#   killed in it (a third); the game paused in the middle of it; what is put back
#   after. SHOT=1 HIM=1: pictures at 0.05, 0.4, 2.5 and 4.4 s in, and after (LOOK=1 turned onto him).
# MODE=duel (LVL default 18, BOSS_FORCE=rain, BAR 0, 1, 2, FIRST s before the first): THE RAIN fought (kept
#   from you: nothing is taken), C pressed every EVERY (9) s for SECS (45): the
#   world's pace, his, what he set off while it was stopped, what hangs, what each
#   came to after and what it cost you; WRONG if anything of his struck in it.
const OUT := "res://tools/probes/out/"
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _p: CharacterBody3D
var _rem: Node
var _st := "boot"
var _mode := "world"
var _mark := 0
var _from := Vector3.ZERO
var _man: Node3D
var _man_from := Vector3.ZERO
var _path := 0.0
var _last := Vector3.ZERO
var _shots := 0
var _mag := 0
var _shot_i := 0
var _paused := false
var _next := 0
var _boss: Node3D
var _was := ""
var _hp := 0.0
var _set_off: Array = []
var _in := false
var _uses := 0
var _hung := 0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	OS.set_environment("ACT", "2")
	_mode = _env("MODE", "world")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8" if _mode == "world" else "18")))
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none" if _mode == "world" else "rain")
	ms.set("_debug_run", true)
	change_scene_to_file("res://main.tscn")
	_t0 = Time.get_ticks_msec()

func _key(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)

func _secs() -> float:
	return (Time.get_ticks_msec() - _mark) * 0.001

func _go(s: String) -> void:
	_st = s
	_mark = Time.get_ticks_msec()

func _ammo() -> int:
	var w = (_p.get("_weapons") as Array)[_p.get("_weapon_idx")]
	return int(w.get("_mag"))

func _start_run() -> void:
	_from = _p.global_position
	_last = _from
	_path = 0.0
	_man_from = _man.global_position if is_instance_valid(_man) else Vector3.ZERO
	_mag = _ammo()
	_shots = 0
	_key("move_fwd" if _was == "run" else "move_back", true)

func _track() -> void:
	_path += Vector2(_p.global_position.x - _last.x, _p.global_position.z - _last.z).length()
	_last = _p.global_position
	var m := _ammo()
	if m < _mag:
		_shots += _mag - m
	_mag = m

func _end_run(what: String) -> void:
	_key("move_back", false)
	_key("move_fwd", false)
	var s := _secs()
	print("REM %-8s %.2f s: you went %.1f m (%.1f m/s), %d rounds (%.1f a second), the man %.1f m; the world at %.3f" % [what, s, _path, _path / s,
		_shots, _shots / s, _man_from.distance_to(_man.global_position) if is_instance_valid(_man) else -1.0, Engine.time_scale])

func _process(_d: float) -> bool:
	if _p == null or not is_instance_valid(_p):
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if _st == "boot":
		if Time.get_ticks_msec() - _t0 < (6000 if _mode == "world" else 9000):
			return false
		_rem = get_first_node_in_group("remembrance")
		print("REM act %s, node %s, charge %d" % [Main._act, _rem != null, Main._saved_rem])
		Main._godmode = _mode == "world"
		if _mode == "world":
			_p.call("_set_weapon_key", "pistol")
			_go("charge")
		else:
			_boss = get_first_node_in_group("the_rain") as Node3D
			_boss.set("_intro_done", true)
			_p.global_position = _boss.global_position + Vector3(0.0, 0.5, 12.0)
			if int(_env("BAR", "0")) > 0:
				_boss.set("_bar", int(_env("BAR", "0")) - 1)
				_boss.call("_break")
			_next = Time.get_ticks_msec() + int(float(_env("FIRST", "4")) * 1000.0)
			_go("duel")
		return false
	return _world() if _mode == "world" else _duel()

func _kill_drowned(n: int) -> void:
	for i in n:
		current_scene.call("_spawn_bot", _p.global_position + Vector3(8.0 + i, 0.3, 4.0), false, false, false, false, false, false, false, false, true)
		var b: Node3D = get_nodes_in_group("drowned").back()
		Main._src = "rifle"
		b.call("take_damage", 9999.0, b.global_position + Vector3.UP)
		Main._src = ""

func _world() -> bool:
	match _st:
		"charge":
			Main._saved_rem = 0
			var n := ceili(Main.REM_FULL / (3.0 * Main.drowned_worth()) - 0.01)
			_kill_drowned(n - 1)
			var short := Main._saved_rem
			print("REM ready after %d: %s" % [n - 1, _rem.call("ready_now")])
			_kill_drowned(1)
			print("REM %d drowned: %d, one more: %d of %d, ready %s; two more: " % [n - 1, short, Main._saved_rem, Main.REM_FULL, _rem.call("ready_now")])
			_kill_drowned(2)
			print("REM   %d" % Main._saved_rem)
			for b in get_nodes_in_group("bots"):
				if b.get("is_runner") or (b.get("_kind") == "rifle" and not b.get("is_sentry") and not b.get("_dead")):
					_man = b
			_go("before")
			_start_run()
		"before":
			_track()
			_key("fire", Engine.get_process_frames() % 4 < 2)
			if _secs() >= 1.5:
				_end_run("before")
				_go("rest")
		"rest":
			_key("fire", false)
			if _secs() > 1.2:
				_key("remember", true)
				_go("in")
		"in":
			_key("remember", false)
			if _secs() < 0.4:
				_shoot([0.05])
				return false
			if _from != Vector3.INF and _was == "":
				_was = "run"
				_start_run()
				_man_from = _man.global_position if is_instance_valid(_man) else Vector3.ZERO
				_mark = Time.get_ticks_msec()
				_st = "in2"
		"in2":
			_track()
			_key("fire", Engine.get_process_frames() % 4 < 2)
			_shoot([0.05, 0.45])
			if _secs() >= 1.5:
				_end_run("in it")
				var c := Main._saved_rem
				_kill_drowned(1)
				print("REM one killed in it: %d to %d" % [c, Main._saved_rem])
				_st = "in3"
		"in3":
			_key("fire", false)
			_shoot([0.05, 0.45, 2.2])
			if _secs() > 2.4 and not _paused:
				_paused = true
				paused = true
				_next = Time.get_ticks_msec() + 500
			if paused:
				print("REM paused: the world at %.2f, yours %.2f" % [Engine.time_scale, Main.mine]) if Time.get_ticks_msec() >= _next else null
				if Time.get_ticks_msec() >= _next:
					paused = false
					_st = "in4"
		"in4":
			if Time.get_ticks_msec() - _next < 100:
				return false
			if _was == "run":
				_was = "back"
				print("REM and on: the world at %.2f, yours %.2f" % [Engine.time_scale, Main.mine])
			_shoot([0.05, 0.45, 2.2, 3.6])
			if float(_rem.get("_t")) < 0.0 and Engine.time_scale >= 1.0:
				print("REM over: %.2f s by the wall from the press (0.5 of it paused); the world %.2f, yours %.2f, his %.2f, the bus '%s'" % [
					_secs() + 0.4, Engine.time_scale, Main.mine, Main.his, load("res://scripts/sfx.gd").world_bus])
				_go("after")
		"after":
			if _secs() > 0.6:
				if OS.get_environment("SHOT") == "1":
					_pic("after")
				quit()
				return true
	return false

func _shoot(at: Array) -> void:
	var him: Node3D = _rem.get("_him")
	if OS.get_environment("LOOK") == "1" and him != null and him.visible:
		_p.call("look_toward", him.global_position + Vector3.UP * 1.6, 12.0, 0.03)
	if OS.get_environment("SHOT") != "1" or _shot_i >= at.size() or _secs() < float(at[_shot_i]):
		return
	_pic(str(_shot_i))
	_shot_i += 1

func _pic(n: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + "rem_%s.png" % n)
	var him: Node3D = _rem.get("_him")
	if him != null and him.visible:
		var c := get_root().get_camera_3d()
		var at := c.unproject_position(him.global_position + Vector3.UP * 1.3)
		var img := get_root().get_texture().get_image().get_region(Rect2i(clampi(int(at.x) - 160, 0, 960), clampi(int(at.y) - 90, 0, 540), 320, 180))
		img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		img.save_png(OUT + "rem_him.png")
	print("REM picture %s, him %s" % [n, "%.0f m off" % him.global_position.distance_to(_p.global_position) if him != null and him.visible else "not there"])

func _duel() -> bool:
	if not is_instance_valid(_boss):
		quit()
		return true
	var lost := 150.0 - float(_p.get("_hp"))
	if lost > 0.1 and _st == "duel" and _uses > 0:
		print("REM    %.1f s: %.0f off you, the world at %.3f%s" % [_secs(), lost, Engine.time_scale, "  WRONG" if Engine.time_scale < 0.1 else ""])
	_p.set("_hp", 150.0)
	var st := str(_boss.get("_st"))
	var atk := str(_boss.get("_atk"))
	var stopped := Engine.time_scale < 0.1
	if stopped and not _in:
		_in = true
		_set_off = []
		_uses += 1
		_hp = 0.0
		print("REM -- %d: the world at %.3f, his %.0f, he is at %s %s" % [_uses, Engine.time_scale, Main.his, st, atk])
	if _in and stopped and st + atk != _was and st == "act":
		_set_off.append(atk)
	if _in and stopped:
		_hung = maxi(_hung, (_boss.get("_hung") as Array).size())
	if _in and Engine.time_scale >= 1.0:
		_in = false
		print("REM    he set off %s; hung on the floor %d" % [str(_set_off), _hung])
		_hung = 0
		if OS.get_environment("SHOT") == "1":
			_pic("duel_after")
	_was = st + atk
	var now := Time.get_ticks_msec()
	if OS.get_environment("SHOT") == "1" and _in and float(_rem.get("_t")) > 4.0 and _shot_i < _uses:
		_shot_i = _uses
		_pic("duel_%d" % _uses)
	if now > _next:
		_next = now + int(float(_env("EVERY", "9")) * 1000.0)
		_rem.call("fill")
		print("REM %.0f s: his bar %d at %.0f, ready %s" % [_secs(), _boss.get("_bar"), _boss.get("_hp"), _rem.call("ready_now")])
		_key("remember", true)
	else:
		_key("remember", false)
	# you go round him, looking at him
	_p.call("look_toward", _boss.global_position + Vector3.UP * 1.6, 8.0, 0.016)
	_key("move_left", true)
	if _secs() > float(_env("SECS", "45")):
		quit()
		return true
	return false
