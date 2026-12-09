extends SceneTree
# C4, checked (headless; LVL default 4, the Homestead). Clears the garrison and,
# step by step, through the real G key (pressed and held as a player would):
#  1. three taps throw three charges at a knot of soldiers stood 9 m ahead
#     (where each came down, standing, how many you have left); a fourth tap
#     throws nothing;
#  2. G held fires them all: what it did to the soldiers;
#  3. two more charges set down a few metres apart and one shot (a rifle round's
#     take_damage on its body): both should go;
#  4. a charge with a shell landing beside it (artillery_impact): it should go;
#  5. ammo cans at your feet: a charge for every C4.PER_AMMO (6), and with all
#     three carried the count waits full and pays on the next throw.
# SHOT=1 (windowed): a picture of the three down, and the HUD, out/c4_down.png;
# FILL=n starts the run with n ammo cans counted toward the next charge (to see
# the HUD's strip lit).
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _step := 0
var _f := 0
var _men: Array = []
var _hp0 := {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "4")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_saved_c4", 3)
	ms.set("_saved_c4_fill", int(OS.get_environment("FILL")) if OS.get_environment("FILL") != "" else 0)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _act(name: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = on
	Input.parse_input_event(e)

func _charges() -> Array:
	return get_nodes_in_group("c4").filter(func(c): return is_instance_valid(c) and not bool(c.get("_done")))

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _floor(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p + Vector3(0, -10, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -99.0

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 7.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	_f += 1
	_p.set("_hp", 9999.0)
	match _step:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			var at := _p.global_position + _fwd() * 9.0
			for i in 4:
				_m.call("_spawn_bot", at + _fwd().cross(Vector3.UP) * (float(i) - 1.5) * 1.6, i == 3)
			_step = 1
			_f = 0
		1:
			if _f == 30:
				for b in get_nodes_in_group("bots"):
					if not b.is_queued_for_deletion():
						_men.append(b)
						b.set_physics_process(false)          # (stood still: a target)
						_hp0[b] = float(b.get("_hp"))
				var cam: Camera3D = _p.get("_cam")
				cam.rotation.x = -0.12                        # (looking a little down the field)
				print("C4 carried at the start: %d" % int(_p.get("_c4")))
				_step = 2
				_f = 0
		2, 3, 4, 5:
			# a tap: G down four frames, then up; then let it land
			if _f == 1:
				_act("c4", true)
			elif _f == 5:
				_act("c4", false)
			elif _f == 90:
				var cs := _charges()
				print("C4 tap %d: %d down, %d carried" % [_step - 1, cs.size(), int(_p.get("_c4"))])
				_step += 1
				_f = 0
		6:
			if _env("SHOT", "") != "" and _f < 30:
				if _f == 1:
					var cam: Camera3D = _p.get("_cam")
					cam.rotation.x = -0.5
				if _f == 25:
					get_root().get_texture().get_image().save_png("res://tools/probes/out/c4_down.png")
				return false
			for c in _charges():
				var cn := c as Node3D
				print("C4   one at %s, %.0f m out, %.2f m over the ground, standing %s, planted %s" % [str(cn.global_position.snapped(Vector3.ONE * 0.1)),
					cn.global_position.distance_to(_p.global_position), cn.global_position.y - _floor(cn.global_position),
					str(cn.global_basis.y.y > 0.8), str(c.call("is_planted"))])
			# held: G down past C4_HOLD
			_act("c4", true)
			_step = 7
			_f = 0
		7:
			if _f == 40:
				_act("c4", false)
			if _f == 120:
				var dead := 0
				var line := ""
				for b in _men:
					var gone := not is_instance_valid(b) or bool(b.get("_dead"))
					if gone:
						dead += 1
					else:
						line += " %.0f->%.0f" % [_hp0[b], float(b.get("_hp"))]
				print("C4 held G: %d left down, %d of %d soldiers dead%s" % [_charges().size(), dead, _men.size(), (", the rest:" + line) if line != "" else ""])
				var C4: GDScript = load("res://scripts/c4.gd")
				for k in 2:
					var c: Node3D = C4.new()
					current_scene.add_child(c)
					c.call("throw", _p.global_position + _fwd() * (6.0 + 3.0 * float(k)) + Vector3(0, 1.0, 0), Vector3(0, -2.0, 0), _p)
				_step = 8
				_f = 0
		8:
			if _f == 60:
				var cs := _charges()
				print("C4 two set down %.1f m apart: %d planted" % [(cs[0] as Node3D).global_position.distance_to((cs[1] as Node3D).global_position) if cs.size() == 2 else -1.0,
					cs.filter(func(c): return c.call("is_planted")).size()])
				for ch in (cs[0] as Node).get_children():
					if ch.has_method("take_damage"):
						ch.call("take_damage", 40.0, (cs[0] as Node3D).global_position)   # a round into it
				_step = 9
				_f = 0
		9:
			if _f == 60:
				print("C4 one shot: %d left (both should be gone)" % _charges().size())
				var C4: GDScript = load("res://scripts/c4.gd")
				var c: Node3D = C4.new()
				current_scene.add_child(c)
				c.call("throw", _p.global_position + _fwd() * 7.0 + Vector3(0, 1.0, 0), Vector3(0, -2.0, 0), _p)
				_step = 10
				_f = 0
		10:
			if _f == 50:
				var c := _charges()
				_m.call("artillery_impact", (c[0] as Node3D).global_position + _fwd() * 2.5 if not c.is_empty() else _p.global_position + _fwd() * 9.5)
				_step = 11
				_f = 0
		11:
			if _f == 40:
				print("C4 a shell 2.5 m off: %d left (it should be gone)" % _charges().size())
				_p.set("_c4", 1)
				_p.set("_c4_fill", 4)
				_cans(2)
				_step = 12
				_f = 0
		12:
			if _f == 40:
				print("C4 two ammo cans on a count of 4: carried %d (should be 2), count %d (should be 0)" % [int(_p.get("_c4")), int(_p.get("_c4_fill"))])
				_p.set("_c4", 3)
				_p.set("_c4_fill", 0)
				_cans(2)
				_step = 13
				_f = 0
		13:
			if _f == 40:
				print("C4 two cans carrying 3 (the cap): carried %d (3), count %d (0: nothing counted at the cap)" % [int(_p.get("_c4")), int(_p.get("_c4_fill"))])
				_act("c4", true)
				_step = 14
				_f = 0
		14:
			if _f == 2:
				_act("c4", false)
			if _f == 40:
				print("C4 thrown from the cap: carried %d (2), count %d (0), down %d" % [int(_p.get("_c4")), int(_p.get("_c4_fill")), _charges().size()])
				quit()
				return true
	return false

# n ammo cans set down at your feet
func _cans(n: int) -> void:
	var P: GDScript = load("res://scripts/pickup.gd")
	for i in n:
		var k: Node3D = P.new()
		current_scene.add_child(k)
		k.global_position = _p.global_position + Vector3(0.3 * float(i), 0.0, 0.0)
