extends SceneTree
# The Bad Man's fight and after it (headless, 2026-12-16): the story's wave 5 in
# the Penthouse (LVL to move it, STORY=0 for free play: no scene). Once the
# fight is on you are stood on the most open floor near where you came in, the
# flashlight on, and the Bad Man is set down DISTS m in front of you (default
# 30,18,12,6) a STEP (2 s) each: the light's mean energy and its share of time
# out at each. At ADDS s in, MEN riflemen and runners (default 6) are set
# round you 9 to 15 m off; at KILL s he dies (his own _die). Printed: whether
# the enemy pointer showed in the fight (it must not), every round a soldier
# fires after his death (none should, past a 0.3 s grace), each man every half
# second (routed, how far, out of contact how long, his speed), each one gone
# with when and how far off, and the pointer after the scene (to the pod).
var _t0 := 0
var _m: Node
var _b: Node3D
var _p: Node3D
var _phase := 0
var _fight_t := -1.0
var _died := -1.0
var _dists: Array = [30.0, 18.0, 12.0, 6.0]
var _step := 2.0
var _bins := {}                    # dist -> [frames, sum of energy, frames out]
var _ptr_fight := 0
var _ptr_frames := 0
var _shots := {}                   # projectile ids seen
var _shots_after := 0
var _men := {}                     # id -> [node, last dist, kind]
var _print_t := 0.0
var _scene_skip := -1.0
var _after_ptr := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	var story := _env("STORY", "1") == "1"
	ms.set("_level", int(_env("LVL", "6")))
	ms.set("_story", story)
	ms.set("_stage", 4)
	ms.set("_dbg_boss", "auto" if story else "badman")
	if not story:
		ms.set("_debug_run", true)
	if OS.get_environment("DISTS") != "":
		_dists = Array(OS.get_environment("DISTS").split(",")).map(func(s: String) -> float: return float(s))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd") and not n.is_queued_for_deletion():
			return n
	return null

func _open_spot(from: Vector3) -> Vector3:
	var map: RID = (_m as Node3D).get_world_3d().navigation_map
	var space: PhysicsDirectSpaceState3D = (_m as Node3D).get_world_3d().direct_space_state
	var best := from
	var bs := -1
	for i in 16:
		for r: float in [5.0, 9.0, 13.0]:
			var p := NavigationServer3D.map_get_closest_point(map, from + Vector3(cos(i * TAU / 16.0), 0.0, sin(i * TAU / 16.0)) * r)
			if absf(p.y - from.y) > 0.8:
				continue
			var score := 0
			for j in 12:
				var d := Vector3(cos(j * TAU / 12.0), 0.0, sin(j * TAU / 12.0))
				var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, 1.2, 0) + d * 14.0, 1)
				if space.intersect_ray(q).is_empty():
					score += 1
			if score > bs:
				bs = score
				best = p
	print("ROUT stood at %s (%d of 12 ways open 14 m)" % [str(best.snapped(Vector3(0.1, 0.1, 0.1))), bs])
	return best

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	_p.set("_hp", 99999.0)
	if _b == null and _died < 0.0:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var c := _scene()
	var ptr: Node2D = _m.get("_pointer")
	# the fight: wait for the pod's hold and the intro, then begin
	if _phase == 0:
		if c != null:
			load("res://scripts/cutscene.gd").skip_all(self)
			return false
		if t < 6.0 or load("res://scripts/main.gd").enemies_held() or paused or str(_b.get("_state")) != "hiding":
			return false
		_p.global_position = _open_spot(_p.global_position)
		_p.velocity = Vector3.ZERO
		var torch: Node3D = _p.get("_torch")
		torch.visible = true
		_fight_t = t
		_phase = 1
		return false
	var ft := t - _fight_t
	if _phase == 1 or _phase == 2:
		if ptr != null and ptr.visible:
			_ptr_fight += 1
		_ptr_frames += 1
	# the light against his distance
	if _phase == 1:
		var i := int(ft / _step)
		if i >= _dists.size():
			_phase = 2
			for k: float in _dists:
				var bn: Array = _bins[k]
				print("TORCH him %4.1f m off: mean energy %.2f of %.1f, out (under 10%%) %2d%% of %d frames" % [k, bn[1] / maxf(bn[0], 1.0), 4.5, int(100.0 * bn[2] / maxf(bn[0], 1.0)), bn[0]])
			# and with no Bad Man calling, the light itself
		else:
			var dd: float = _dists[i]
			var f := -_p.global_basis.z
			f.y = 0.0
			_b.global_position = _p.global_position + f.normalized() * dd
			_b.set("_calm_t", 0.0)
			_b.set("_dark_t", 0.0)
			if ft - float(i) * _step > 0.4:        # (settled into the band)
				if not _bins.has(dd):
					_bins[dd] = [0, 0.0, 0]
				var e: float = (_p.get("_torch") as SpotLight3D).light_energy
				var bn: Array = _bins[dd]
				bn[0] += 1
				bn[1] += e
				if e < 0.45:
					bn[2] += 1
		return false
	var adds_at := float(_env("ADDS", "0.5"))
	var kill_at := float(_env("KILL", "3.0"))
	var since := ft - float(_dists.size()) * _step
	# the men, set round you
	if _phase == 2:
		if since > adds_at and _men.is_empty():
			_b.global_position = _p.global_position + Vector3(40.0, 0.0, 0.0)
			var map: RID = (_m as Node3D).get_world_3d().navigation_map
			var n := int(_env("MEN", "6"))
			var before := get_nodes_in_group("bots").size()
			for k in n:
				var a := TAU * float(k) / float(n)
				var at := NavigationServer3D.map_get_closest_point(map, _p.global_position + Vector3(cos(a), 0.0, sin(a)) * randf_range(9.0, 15.0))
				_m.call("spawn_add", at + Vector3(0, 0.3, 0), "runner" if k % 3 == 2 else "rifle")
			for b in get_nodes_in_group("bots"):
				if b != _b:
					_men[b.get_instance_id()] = [b, 0.0, "runner" if b.get("is_runner") else "rifle"]
			print("ROUT t %.1f: %d men set round you (%d bots before)" % [ft, _men.size(), before])
		if since > kill_at and _died < 0.0:
			print("ROUT t %.1f: the pointer showed in %d of %d frames of the fight" % [ft, _ptr_fight, _ptr_frames])
			_b.call("_die")
			_died = t
			_b = null
			print("ROUT t %.1f: the Bad Man is dead" % ft)
			_phase = 3
		_count_shots(false)
		return false
	# after his death
	var dt := t - _died
	_count_shots(dt > 0.3)
	if c != null and _scene_skip < 0.0:
		_scene_skip = t + 1.0
		print("ROUT +%.1f s: his scene is up (paused %s), pointer visible %s" % [dt, str(paused), str(ptr.visible if ptr != null else false)])
	if _scene_skip > 0.0 and t > _scene_skip and c != null:
		load("res://scripts/cutscene.gd").skip_all(self)
		_scene_skip = -2.0
	if paused:
		return false
	for id in _men.keys():
		var e: Array = _men[id]
		if not is_instance_valid(e[0]) or (e[0] as Node).is_queued_for_deletion():
			print("ROUT +%.1f s: a %s gone, last %.1f m from you" % [dt, e[2], e[1]])
			_men.erase(id)
			continue
		e[1] = (e[0] as Node3D).global_position.distance_to(_p.global_position)
	_print_t -= _d
	if _print_t <= 0.0:
		_print_t = 0.5
		var parts: Array = []
		for id in _men.keys():
			var b: Node3D = _men[id][0]
			var v: Vector3 = b.get("velocity")
			parts.append("%s %.0fm r%s out%.1f v%.1f" % [str(_men[id][2]).substr(0, 1), float(_men[id][1]), "Y" if b.get("routed") else "n", float(b.get("_rout_t")), Vector2(v.x, v.z).length()])
		print("ROUT +%.1f s: alive %d (main %d), pointer %s: %s" % [dt, _men.size(), int(_m.get("_bots_alive")), str(ptr.visible if ptr != null else false), ", ".join(parts)])
	if _men.is_empty() and not _after_ptr and dt > 2.0:
		_after_ptr = true
		print("ROUT +%.1f s: every man gone; rounds fired by them after his death: %d" % [dt, _shots_after])
	if (_men.is_empty() and dt > 14.0) or dt > 40.0:
		var pod: Node3D = _m.get("_pod_node")
		var open := pod != null and is_instance_valid(pod) and pod.has_method("is_open") and bool(pod.call("is_open"))
		print("ROUT +%.1f s: the end. pointer visible %s, pointer_off %s, pod open %s, rounds after his death %d, men left %d" % [dt, str(ptr.visible if ptr != null else false), str(_m.get("_pointer_off")), str(open), _shots_after, _men.size()])
		quit()
		return true
	return false

func _count_shots(after: bool) -> void:
	for n in current_scene.get_children():
		var s: Script = n.get_script()
		if s == null:
			continue
		var path := s.resource_path
		if not (path.ends_with("projectile.gd") or path.ends_with("shell.gd") or path.ends_with("handgrenade.gd")):
			continue
		var id := n.get_instance_id()
		if _shots.has(id):
			continue
		_shots[id] = true
		var sh = n.get("_shooter") if path.ends_with("projectile.gd") else null
		if after and sh != null and is_instance_valid(sh) and sh != _p:
			_shots_after += 1
			print("ROUT a round fired after his death by %s" % str(sh.name))
