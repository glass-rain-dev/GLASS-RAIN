extends SceneTree
# C4's mods (2026-12-08), checked (headless; LVL default 8, open ground).
# DEMOLITIONIST: C4.cap() and what the player carries and shows. SHELLSHOCK: a
# charge set off SPOT m in front of you among a garrison set round it at rings
# inside its reach, out to twice it and past that; then, by man: dead or alive,
# shocked or not and for how long, the static laid over him, the most his lock
# on you reached while shocked, his slide against what he meant to move (a
# runner set back by the charge as it goes), where his rounds go (`_shot_dir`
# sampled, degrees off you) beside an unshocked man's, the damage you took a
# second before it and while they were shocked, and after SHOCK_TIME all of it
# worn off.
# UPG=wu_c4_demo,wu_c4_shock (the default): the mods held.
# SHOT=1 (windowed, --resolution 1280x720): you are set before a shocked man and
# an unshocked one and they are photographed, out/shock_static.png and
# out/shock_calm.png (what you took and how they moved are then off).
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _step := 0
var _ts := 0.0
var _men: Array = []           # [{b, name, r}]
var _b := Vector3.ZERO         # where the charge goes off
var _dmg := 0.0
var _dmg_pre := 0.0
var _dmg_post := 0.0
var _pre_t := 0.0
var _post_t := 0.0
var _last := {}                # man -> last position
var _moved := {}               # man -> [actual, meant] (pre), [actual, meant] (post)
var _lockmax := {}
var _slams := {}
var _C4: GDScript

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 12)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var up: Dictionary = ms.get("_upgrades")
	for k in _env("UPG", "wu_c4_demo,wu_c4_shock").split(",", false):
		up[k] = true
	ms.set("_saved_c4", 5)
	_C4 = load("res://scripts/c4.gd")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _overlays(b: Node) -> int:
	var rig: Node = _g(b, "_rig", null)
	if rig == null:
		rig = _g(b, "_root", null)
	var n := 0
	var todo: Array[Node] = []
	if rig != null:
		todo.append(rig)
	while not todo.is_empty():
		var x: Node = todo.pop_back()
		todo.append_array(x.get_children())
		if x is MeshInstance3D and (x as MeshInstance3D).material_overlay != null:
			n += 1
	return n

func _alive(b) -> bool:
	return is_instance_valid(b) and not bool(b.get("_dead"))

# Degrees off you, on average, of n rounds `b` would fire now.
func _wide(b: Node) -> float:
	var from: Vector3 = (b.get("_muzzle") as Node3D).global_position
	var to := (_p.global_position + Vector3(0, 1.2, 0) - from).normalized()
	var sum := 0.0
	for i in 400:
		var d: Vector3 = b.call("_shot_dir", from, 189.0, 0.025, 0.05)
		sum += rad_to_deg(to.angle_to(d))
	return sum / 400.0

func _physics_process(delta: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 7.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	# what you take, a frame at a time, then made whole again
	var hp := float(_p.get("_hp"))
	if _step > 0 and hp < 9999.0:
		_dmg += 9999.0 - hp
	_p.set("_hp", 9999.0)
	# each man's slide against what he meant
	for e in _men:
		var b = e["b"]
		if not _alive(b):
			continue
		var pos := (b as Node3D).global_position
		if _last.has(b):
			var v: Vector3 = b.get("velocity")
			var got := Vector2(pos.x - _last[b].x, pos.z - _last[b].z).length()
			var meant := Vector2(v.x, v.z).length() * delta
			var k := 0 if _step < 3 else 1
			if got < 3.0:                 # (not a teleport)
				_moved[b][k * 2] += got
				_moved[b][k * 2 + 1] += meant
		_last[b] = pos
		if e["name"] == "mangler" and str(b.get("_state")) == "wind_slam" and not _slams.has(b.get("_slam_at")):
			_slams[b.get("_slam_at")] = true
			print("SHOCK  mangler marks a slam %.1f m from you (%s)" % [(b.get("_slam_at") as Vector3).distance_to(_p.global_position), "shocked" if float(b.get("_shock_t")) > 0.0 else "not shocked"])
		if float(b.get("_shock_t")) > 0.0:
			_lockmax[b] = maxf(float(_lockmax.get(b, 0.0)), float(_g(b, "_lock", 0.0)))
	match _step:
		0:
			print("SHOCK  C4.cap() %d, carried %d, the HUD's bricks %d" % [_C4.cap(), int(_p.get("_c4")), int((_p.get("_c4_ui") as Object).get("most"))])
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_b = _p.global_position + _fwd() * 20.0
			var side := _fwd().cross(Vector3.UP)
			# name, r, angle (deg, 0 = straight on past it), kind
			var plan := [["brute", 4.0, 60.0], ["subop", 5.0, -60.0], ["rifle", 11.0, 0.0], ["elite", 12.0, 40.0],
				["runner", 10.0, -40.0], ["sniper", 13.0, 80.0], ["drone", 11.0, -80.0],
				["rifle_far", 19.0, 20.0], ["elite_far", 20.0, -20.0], ["calm", 33.0, 180.0]]
			for pl in plan:
				var a := deg_to_rad(float(pl[2]))
				var at := _b + (_fwd() * cos(a) + side * sin(a)) * float(pl[1])
				var before := get_nodes_in_group("bots").size()
				var k: String = pl[0]
				_m.call("_spawn_bot", at, k == "brute", false, k == "runner", k == "drone", false, k == "sniper", false, false, false, false,
					k.begins_with("elite"), k == "subop")
				var all := get_nodes_in_group("bots")
				if all.size() > before:
					var b = all[all.size() - 1]
					_men.append({"b": b, "name": k, "r": float(pl[1]), "spot": at})
					_moved[b] = [0.0, 0.0, 0.0, 0.0]
			# a Mangler, between it and you
			var mg := CharacterBody3D.new()
			mg.set_script(load("res://scripts/mangler.gd"))
			var ma := deg_to_rad(150.0)
			mg.position = _b + (_fwd() * cos(ma) + side * sin(ma)) * 9.0
			current_scene.add_child(mg)
			_men.append({"b": mg, "name": "mangler", "r": 9.0, "spot": mg.position})
			_moved[mg] = [0.0, 0.0, 0.0, 0.0]
			_step = 1
			_ts = t
		1:
			if t - _ts > 1.0:
				_dmg = 0.0
				_step = 2
				_ts = t
		2:
			if t - _ts > 5.0:
				_dmg_pre = _dmg
				_pre_t = t - _ts
				# the runner back where he was set down, to be caught in it
				for e in _men:
					if e["name"] in ["runner", "mangler"] and _alive(e["b"]):
						(e["b"] as Node3D).global_position = e["spot"]
						_last.erase(e["b"])
				var c: Node3D = _C4.new()
				current_scene.add_child(c)
				c.call("throw", _b + Vector3(0, 1.0, 0), Vector3(0, -2.0, 0), _p)
				_step = 3
				_ts = t
		3:
			if t - _ts > 0.8:
				for e in _men:
					if _alive(e["b"]):
						e["at"] = (e["b"] as Node3D).global_position.distance_to(_b)
				for c in get_nodes_in_group("c4"):
					if is_instance_valid(c):
						c.call("detonate")
				_dmg = 0.0
				_step = 4
				_ts = t
		4:
			if t - _ts > 0.3 and t - _ts < 0.4:
				for e in _men:
					var b = e["b"]
					if not _alive(b):
						print("SHOCK  %-9s %4.1f m from it as it went: dead" % [e["name"], float(e.get("at", -1.0))])
						continue
					print("SHOCK  %-9s %4.1f m from it as it went: alive, shock %.1f s, static on %d meshes, hp %.0f" % [e["name"], float(e.get("at", -1.0)),
						float(b.get("_shock_t")), _overlays(b), float(b.get("_hp"))])
				_step = 5
		5:
			if t - _ts > 3.0:
				var calm = null
				for e in _men:
					if _alive(e["b"]) and float(e["b"].get("_shock_t")) <= 0.0 and e["b"].get("_muzzle") != null and not bool(_g(e["b"], "is_gargoyle", false)):
						calm = e["b"]
				for e in _men:
					var b = e["b"]
					if _alive(b) and float(b.get("_shock_t")) > 0.0 and b.get("_muzzle") != null:
						print("SHOCK  %-9s rounds %.1f deg off you on average (an unshocked man: %.1f)" % [e["name"], _wide(b), _wide(calm) if calm != null else -1.0])
				_step = 6
		6:
			if _env("SHOT", "") != "":
				_pics(t - _ts)
			if t - _ts > 6.0:
				_dmg_post = _dmg
				_post_t = t - _ts
				print("SHOCK  you took %.1f a second before it, %.1f a second while they were shocked" % [_dmg_pre / _pre_t, _dmg_post / _post_t])
				for e in _men:
					var b = e["b"]
					if not _alive(b):
						continue
					var mv: Array = _moved[b]
					print("SHOCK  %-9s moved %.0f%% of what he meant before, %.0f%% after (%.1f / %.1f m); lock at most %.2f while shocked" % [e["name"],
						100.0 * mv[0] / maxf(mv[1], 0.001), 100.0 * mv[2] / maxf(mv[3], 0.001), mv[2], mv[3], float(_lockmax.get(b, 0.0))])
				_step = 7
		7:
			if t - _ts > 10.8:
				for e in _men:
					var b = e["b"]
					if _alive(b):
						print("SHOCK  %-9s after: shock %.1f s, static on %d meshes, lock %.2f" % [e["name"], float(b.get("_shock_t")), _overlays(b), float(_g(b, "_lock", 0.0))])
				print("SHOCK  done")
				quit()
	return false

var _pic := 0
var _pic_t := -1.0

func _face(b: Node3D) -> void:
	b.set_physics_process(false)
	var d := b.global_position - _b
	d.y = 0.0
	d = d.normalized() if d.length() > 0.1 else _fwd()
	_p.global_position = b.global_position + d * 4.5 + Vector3(0, 0.3, 0)
	_p.look_at(Vector3(b.global_position.x, _p.global_position.y, b.global_position.z), Vector3.UP)
	(_p.get("_cam") as Camera3D).rotation.x = -0.08

func _pick(shocked: bool) -> Node3D:
	for e in _men:
		var b = e["b"]
		if _alive(b) and not bool(_g(b, "is_gargoyle", false)) and (float(b.get("_shock_t")) > 0.0) == shocked:
			return b
	return null

func _pics(s: float) -> void:
	if _pic_t < 0.0:
		_pic_t = s
	s -= _pic_t
	if _pic == 0 and s > 0.2:
		var b := _pick(true)
		if b != null:
			_face(b)
		_pic = 1
	elif _pic == 1 and s > 0.9:
		get_root().get_texture().get_image().save_png("res://tools/probes/out/shock_static.png")
		var b := _pick(false)
		if b != null:
			_face(b)
		_pic = 2
	elif _pic == 2 and s > 1.6:
		get_root().get_texture().get_image().save_png("res://tools/probes/out/shock_calm.png")
		_pic = 3

func _g(b: Object, k: String, d: Variant) -> Variant:
	var v: Variant = b.get(k)
	return d if v == null else v
