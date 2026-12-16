extends SceneTree
# The lock's red gleam over a soldier's eyes (windowed: --resolution 1280x720).
# Boots map LVL (default 8), clears the garrison and stands KINDS (default
# rifle,elite,brute,rifle) before you at DISTS metres (default 12,20,30,45),
# fanned across your view; you stand still and can't die. Every half second it
# prints each man's lock, whether he sees you and is on screen, and his gleam's
# strength; at SHOTS seconds (default 1,7) a picture from your eye,
# out/lockgleam_<s>.png, and a 3x crop round each man's head,
# out/lockgleam_<s>_<i>.png. STILL=0 walks you side to side (the lock builds
# slower and should stay under the gleam's threshold at a sprint). Their guns
# are held so the picture is clean; FIRE=1 lets them shoot.
var _m: Node
var _p: Node3D
var _men: Array = []
var _t0 := 0
var _start := -1.0
var _next := 0.0
var _shots: Array = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	for s in _env("SHOTS", "1,7").split(","):
		_shots.append(float(s))

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		if now < 8.0:
			return false
		_p = get_first_node_in_group("player") as Node3D
		if _p == null:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		f = f.normalized()
		var side := f.cross(Vector3.UP).normalized()
		var kinds := _env("KINDS", "rifle,elite,brute,rifle").split(",")
		var dists := _env("DISTS", "12,20,30,45").split(",")
		for i in kinds.size():
			var d := float(dists[mini(i, dists.size() - 1)])
			var ang := lerpf(-0.3, 0.3, float(i) / maxf(1.0, float(kinds.size() - 1)))
			var at := _p.global_position + (f * cos(ang) + side * sin(ang)) * d
			var k: String = kinds[i]
			_m.call("_spawn_bot", at, k == "brute", false, false, false, false, false, false, false, false, false, k == "elite")
		return false
	if _start < 0.0:
		_men.clear()
		for b in get_nodes_in_group("bots"):
			if not b.is_queued_for_deletion():
				_men.append(b)
		if _men.is_empty():
			return false
		_men.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(_p.global_position) < b.global_position.distance_to(_p.global_position))
		_start = now
		return false
	_p.set("_hp", 100000.0)
	if _env("FIRE", "0") != "1":
		for b in _men:
			if is_instance_valid(b):
				b.set("_fire_t", 5.0)   # (held: no damage vignette or shake over the picture; FIRE=1 lets them shoot)
	var t := now - _start
	if _env("STILL", "1") == "0":
		var right := int(t / 1.5) % 2 == 0
		Input.parse_input_event(_key("move_right" if right else "move_left", true))
		Input.parse_input_event(_key("sprint", true))
	if t >= _next:
		_next += 0.5
		var line := "LOCK %5.1f" % t
		for b in _men:
			if not is_instance_valid(b) or bool(b.get("_dead")):
				line += " | dead"
				continue
			line += " | %s %2.0fm lock %.2f sees %s scr %s gleam %.2f" % [("elite" if b.get("is_elite") else ("brute" if b.get("is_brute") else "rifle")),
				(b as Node3D).global_position.distance_to(_p.global_position), float(b.get("_lock")), "y" if b.get("_can_see") else "n",
				"y" if b.get("_on_screen") else "n", float(b.get("_gleam_a"))]
		print(line)
	if not _shots.is_empty() and t >= float(_shots[0]):
		var s := float(_shots.pop_front())
		var img := get_root().get_texture().get_image()
		img.save_png("res://tools/probes/out/lockgleam_%d.png" % int(s))
		var cam := get_root().get_camera_3d()
		for i in _men.size():
			if not is_instance_valid(_men[i]) or cam == null:
				continue
			var b: Node3D = _men[i]
			var hp: Vector3 = b.call("head_point")
			if cam.is_position_behind(hp):
				continue
			var sp := cam.unproject_position(hp) * Vector2(img.get_size()) / get_root().get_visible_rect().size
			var r := Rect2i(int(sp.x) - 40, int(sp.y) - 30, 80, 60).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			if r.size.x < 8 or r.size.y < 8:
				continue
			var c := img.get_region(r)
			c.resize(r.size.x * 3, r.size.y * 3, Image.INTERPOLATE_NEAREST)
			c.save_png("res://tools/probes/out/lockgleam_%d_%d.png" % [int(s), i])
		print("LOCK picture at %.1f s" % s)
	if t < float(_env("SECS", "9")):
		return false
	quit()
	return true

func _key(action: String, down: bool) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	return e
