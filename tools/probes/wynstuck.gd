extends SceneTree
# What gets in Wynard's way (headless, with --fixed-fps 60): the Auditorium, him
# up and fighting, you carried about it on a set line, and every place he is
# trying to get at you and gets nowhere. YOU: ring (round the fallen chandelier),
# stage (along the front of the stage, up on it), under (along its foot), updown
# (4 s on the stage, 4 s off it), hall (from place to place over the whole house,
# stage and all; SEED), behind (you keep the chandelier between you), lip (you keep
# to the other side of the stage's edge from him), top (stood on the chandelier),
# seats (stood between two rows by the wall), slab (stood by the stage's west ramp), kite (off to the far end of the
# house whenever he is within 9 m). HOT=1 stimmed throughout; SECS (90); PACE (9.98, your
# walk; 18 a sprint); LVL (5). LOG=1 every change of state.
# Prints: seconds jammed (walking or charging, under half a metre gained in half
# a second, you out of his reach), by where and against what; his lunges, how
# many ended in a cut, ran past you, staggered him or were stopped at once, with
# what he ran into; and the blows that landed on you, a minute.
const REACH := 4.03
var _m: Node
var _w: CharacterBody3D
var _p: CharacterBody3D
var _t := 0.0
var _secs := 90.0
var _pace := 9.98
var _you := "hall"
var _hot := false
var _a := 0.0
var _way := PackedVector3Array()
var _i := 0
var _rng := RandomNumberGenerator.new()
var _last := ""
var _from := Vector3.ZERO
var _win := 0.0
var _jam := {}
var _jam_s := 0.0
var _into := {}
var _n := {"lunges": 0, "cut": 0, "past": 0, "stagger": 0, "stopped": 0, "hops": 0}
var _by := {}
var _hits := 0
var _dmg := 0.0
var _far := 0.0
var _in_rush := 0.0
var _hopping := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "5")))
	ms.set("_stage", 9)
	ms.set("_dbg_boss", "wynard")
	ms.set("_debug_run", true)
	_you = _env("YOU", "hall")
	_secs = float(_env("SECS", "90"))
	_pace = float(_env("PACE", "9.98"))
	_hot = _env("HOT", "0") == "1"
	_rng.seed = int(_env("SEED", "7"))
	seed(int(_env("SEED", "7")))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m

func _floor(x: float, z: float, from: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from, z), Vector3(x, from - 6.0, z))
	q.exclude = [_p.get_rid(), _w.get_rid(), (_w.get("_hitbox") as CollisionObject3D).get_rid()]
	var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return h["position"] if not h.is_empty() else Vector3(x, 0.0, z)

# Where you are to be, this tick.
func _place(d: float) -> Vector3:
	match _you:
		"ring":
			_a += _pace * d / 5.0
			return _floor(-3.5 + cos(_a) * 5.0, -4.5 + sin(_a) * 5.0, 1.3)
		"stage", "under":
			_a += _pace * d / 8.0
			return _floor(8.0 * sin(_a), -14.6 if _you == "stage" else -11.0, 3.0)
		"top":
			return _floor(-3.5, -4.5, 2.5)
		"seats":
			return _floor(15.5, 0.0, 1.3)
		"slab":
			return _floor(-6.9, -10.4, 1.3)
		"updown":
			_a += _pace * d / 8.0
			return _floor(8.0 * sin(_a), -15.0 if fmod(_t, 8.0) < 4.0 else -7.6, 3.0)
	var map := _p.get_world_3d().navigation_map
	var at := _p.global_position
	var him := _w.global_position
	if _you == "behind" or _you == "lip":
		var c := Vector3(-3.5, 0.0, -4.5)
		var to := Vector3(_rng.randf_range(-0.5, 0.5) + him.x, 0.0, -11.6 if him.y > 0.9 else -14.4)
		if _you == "behind":
			var a := atan2(at.z - c.z, at.x - c.x)
			var b := atan2(c.z - him.z, c.x - him.x)
			a += clampf(wrapf(b - a, -PI, PI), -_pace * d / 3.6, _pace * d / 3.6)
			return _floor(c.x + cos(a) * 3.6, c.z + sin(a) * 3.6, 1.3)
		to.x = clampf(to.x, -7.5, 7.5)
		var n := at.move_toward(Vector3(to.x, at.y, to.z), _pace * d)
		return _floor(n.x, n.z, 3.0)
	if _you == "kite" and Vector2(at.x - him.x, at.z - him.z).length() > 9.0:
		_i = _way.size()                   # (far enough: you stand and shoot)
		return at
	var left := _pace * d
	while left > 0.001:
		if _i >= _way.size():
			var to := Vector3(_rng.randf_range(-15.0, 15.0), 0.0, _rng.randf_range(-7.0, 11.0))
			if _you == "kite":
				for q in 6:
					var o := Vector3(_rng.randf_range(-15.0, 15.0), 0.0, _rng.randf_range(-7.0, 11.0))
					if o.distance_to(him) > to.distance_to(him):
						to = o
			if _rng.randf() < (0.4 if _you == "hall" else 0.2):
				to = Vector3(_rng.randf_range(-10.0, 10.0), 1.4, _rng.randf_range(-22.0, -14.0))
			_way = NavigationServer3D.map_get_path(map, at, NavigationServer3D.map_get_closest_point(map, to), true)
			_i = 1
			if _way.size() < 2:
				return at
		var go := _way[_i] - at
		var l := go.length()
		if l <= left:
			at = _way[_i]
			_i += 1
			left -= maxf(l, 0.01)
		else:
			at += go / l * left
			left = 0.0
	return at

func _physics_process(d: float) -> bool:
	_p = get_first_node_in_group("player") as CharacterBody3D
	if _p == null or Engine.get_physics_frames() < 150:
		return false
	if _w == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_boss"):
				_w = b as CharacterBody3D
		if _w == null:
			return false
		_p.set_physics_process(false)
		_p.global_position = _floor(3.0, 2.0, 1.3)
		_w.call("_set_state", "stalk")
		if _hot:
			_w.set("_hot", true)
			_w.set("_rallied", true)
			_w.set("_hp", 5000.0)
	_t += d
	_p.global_position = _place(d) + Vector3(0.0, 0.02, 0.0)
	var hp := float(_p.get("_hp"))
	var most := float(_p.get("_hp_max"))
	if hp < most - 0.01:
		_hits += 1
		_dmg += most - hp
		_p.set("_hp", most)
	var st := str(_w.get("_state"))
	var off := _p.global_position - _w.global_position
	var dist := Vector2(off.x, off.z).length()
	if dist > 6.0:
		_far += d
	_by[st] = float(_by.get(st, 0.0)) + d
	if st == "rush":
		_in_rush += d
		_note_hit()
	if bool(_w.get("_hop")) and not _hopping:
		_n["hops"] += 1
	_hopping = bool(_w.get("_hop"))
	if st != _last:
		if _env("LOG", "0") == "1":
			print("WYNS %6.2f %s -> %s  he %.1v you %.1v" % [_t, _last, st, _w.global_position, _p.global_position])
		if st == "rush":
			_n["lunges"] += 1
			_in_rush = 0.0
			_what = "nothing"
		elif _last == "rush":
			_note_hit()
			_n[{"swing": "cut", "stagger": "stagger", "stalk": "stopped"}.get(st, "past")] += 1
			if st in ["stagger", "stalk"]:
				var k := "%s: %s" % [st, _what]
				_into[k] = int(_into.get(k, 0)) + 1
		_last = st
		_from = _w.global_position
		_win = 0.0
	# getting nowhere
	_win += d
	if _win >= 0.5:
		if st in ["stalk", "guard", "rush"] and dist > REACH + 1.0 and _w.global_position.distance_to(_from) < 0.5:
			_jam_s += _win
			_note_hit()
			var g := "(%.0f, %.1f, %.0f) %s, you %s" % [_w.global_position.x, _w.global_position.y, _w.global_position.z, _what, "up" if off.y > 0.9 else ("down" if off.y < -0.9 else "level")]
			_jam[g] = float(_jam.get(g, 0.0)) + _win
		_from = _w.global_position
		_win = 0.0
	if _t >= _secs:
		var tag := "WYNSTUCK %s%s%s: " % [_you, " HOT" if _hot else "", " sprint" if _pace > 12.0 else ""]
		print(tag + "jammed %.1f s of %.0f (%.0f%%); over 6 m from you %.0f%% of it; %d blows on you, %.0f HP a minute" % [_jam_s, _secs, _jam_s / _secs * 100.0, _far / _secs * 100.0, _hits, _dmg * 60.0 / _secs])
		print("    lunges %s  into %s" % [str(_n), str(_into)])
		var ks := _jam.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return _jam[a] > _jam[b])
		for k: String in ks.slice(0, 5):
			print("    jam %.1f s at %s" % [_jam[k], k])
		var by := []
		for k: String in _by:
			by.append("%s %.0f%%" % [k, float(_by[k]) / _secs * 100.0])
		print("    his time: " + ", ".join(by))
		return true
	return false

# What he last ran into, by where it is.
var _what := "nothing"
func _note_hit() -> void:
	for i in _w.get_slide_collision_count():
		var c := _w.get_slide_collision(i)
		if c.get_collider() == _p or absf(c.get_normal().y) > 0.6:
			continue
		var at := c.get_position()
		if at.distance_to(Vector3(-3.5, 0.3, -4.5)) < 3.2:
			_what = "the chandelier"
		elif at.z < -12.7 and at.z > -13.4 and at.y < 1.6:
			_what = "the stage's lip"
		elif absf(at.x) > 7.8 and absf(at.x) < 12.4 and at.z > -13.3 and at.z < -8.2:
			_what = "a ramp's side"
		elif at.y < 1.3:
			_what = "something low at (%.0f, %.0f)" % [at.x, at.z]
		else:
			_what = "a wall"
