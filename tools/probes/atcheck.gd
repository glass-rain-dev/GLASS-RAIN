extends SceneTree
# The anti-tank rifle, checked (headless; LVL default 8, open sand). The garrison
# cleared, then, each by a real round out of the gun (its _fire, aimed by turning
# the camera on the target):
#  1. four riflemen stood in a line down the barrel: how many one round kills;
#  2. a brute: one round;
#  3. riflemen behind cover set down for it: a 0.3 m wall, a 6 m block, three
#     1 m walls in a row, a pillar, a crag's hull: every one should die (it goes
#     through any cover);
#  4. the cycle: from the shot until it can fire again (the bolt, the reload);
#  5. ammo: what ten packs walked over give it, and that it stops at its cap;
#  6. damage, on a rifleman given 100000 HP: what a round takes off (800, 1080
#     with HEAVY CORE), and with SUNDER what 100 from anything else takes off
#     after it (125), after a second round (still 125: no stacking, the time
#     started over, and the round's own damage not raised), while the game is
#     paused (the time stands still) and once the mark has run out (100).
# UPG=wu_at_heavy,wu_at_sunder: its mods held.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _g: Node
var _step := 0
var _f := 0
var _men: Array = []
var _t_shot := 0.0
var _v := 0.0
var _sub := 0
var _crag: StaticBody3D

func _on(k: String) -> bool:
	return bool((load("res://scripts/main.gd") as GDScript).get("_upgrades").get(k, false))

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false, "atrifle": true})
	ms.set("_saved_weapon", "atrifle")
	var up: Dictionary = ms.get("_upgrades")
	for k in _env("UPG", "").split(",", false):
		up[k] = true
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _ground(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _spawn(at: Vector3, brute := false) -> Node3D:
	var before := get_nodes_in_group("bots").size()
	_m.call("_spawn_bot", _ground(at) + Vector3(0, 0.2, 0), brute)
	var all := get_nodes_in_group("bots")
	return all[all.size() - 1] if all.size() > before else null

func _body(at: Vector3, shape: Shape3D, up := 0.0, dir := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	sb.add_child(cs)
	current_scene.add_child(sb)
	sb.global_transform = Transform3D(Basis.looking_at(_fwd() if dir == Vector3.ZERO else dir, Vector3.UP), _ground(at) + Vector3(0, up, 0))
	return sb

func _box(at: Vector3, thick: float, dir := Vector3.ZERO) -> void:
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 4.0, thick)
	_body(at, bs, 2.0, dir)

func _chest(b: Node3D) -> Vector3:
	return b.global_position + Vector3(0, 1.0, 0)

func _hp(b: Node) -> float:
	return float(b.get("_hp")) if is_instance_valid(b) else 0.0

func _ready_gun() -> void:
	_g.set("_mag", 1)
	_g.set("_reserve", 9)
	_g.set("_reloading", false)
	_g.set("_kick_open", false)
	_g.set("_cooldown", 0.0)

func _aim_at(p: Vector3) -> void:
	var cam: Camera3D = _p.get("_cam")
	var to := p - cam.global_position
	_p.rotation.y = atan2(-to.x, -to.z)
	cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

func _shoot() -> void:
	_g.set("_aim", 1.0)              # (aimed: dead on)
	_g.call("_fire")
	_t_shot = float(Time.get_ticks_msec()) / 1000.0

func _alive(b: Node) -> bool:
	return is_instance_valid(b) and not bool(b.get("_dead"))

func _hold() -> void:
	for b in _men:
		if is_instance_valid(b):
			b.set_physics_process(false)

func _physics_process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 7.0 or NavigationServer3D.map_get_iteration_id(_p.get_world_3d().navigation_map) == 0:
		return false
	if _g == null:
		for w in get_nodes_in_group("weapon"):
			if w.get("active"):
				_g = w
		print("AT in hand: %s, %d / %d" % [str(_g.get_script().resource_path), int(_g.get("_mag")), int(_g.get("_reserve"))])
	_f += 1
	_p.set("_hp", 9999.0)
	_p.velocity = Vector3.ZERO
	match _step:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_step = 1
			_f = 0
		1:
			if _f == 5:
				for i in 4:
					_men.append(_spawn(_p.global_position + _fwd() * (10.0 + 1.6 * float(i))))
			if _f == 40:
				_hold()
				var first: Node3D = _men[0]
				_aim_at(first.global_position + Vector3(0, 1.3, 0))
				var eye: Vector3 = (_p.get("_cam") as Camera3D).global_position
				var dir := (first.global_position + Vector3(0, 1.3, 0) - eye).normalized()
				for i in range(1, 4):
					var m: Node3D = _men[i]
					m.global_position = eye + dir * eye.distance_to(m.global_position + Vector3(0, 1.3, 0)) - Vector3(0, 1.3, 0)   # (on the line of fire)
			if _f == 42:
				_shoot()
			if _f == 70:
				var dead := _men.filter(func(b): return not _alive(b)).size()
				print("AT 1. four in a line, one round: %d of 4 dead" % dead)
				_g.set("_reserve", 9)
				_g.set("_mag", 1)
				_g.set("_reloading", false)
				_g.set("_kick_open", false)
				for b in _men:
					if is_instance_valid(b):
						b.queue_free()
				_men = [_spawn(_p.global_position + _fwd() * 14.0, true)]
				_step = 2
				_f = 0
		2:
			if _f == 40:
				_hold()
				_aim_at((_men[0] as Node3D).global_position + Vector3(0, 1.4, 0))
			if _f == 42:
				_shoot()
			if _f == 70:
				print("AT 2. a brute, one round: %s (hp %.0f)" % ["dead" if not _alive(_men[0]) else "ALIVE", float(_men[0].get("_hp")) if is_instance_valid(_men[0]) else 0.0])
				if is_instance_valid(_men[0]):
					_men[0].queue_free()
				var side := _fwd().cross(Vector3.UP)
				var me := _p.global_position
				var f := _fwd()
				# each man 14 m off, his cover on the line to him (each set along it)
				var lat := [-12.0, -6.0, 0.0, 6.0, 12.0, -18.0]
				var dirs: Array = []
				for k in lat:
					dirs.append((f * 14.0 + side * float(k)).normalized())
				_box(me + dirs[0] * 8.0, 0.3, dirs[0])
				_box(me + dirs[1] * 8.0, 6.0, dirs[1])
				for k in 3:
					_box(me + dirs[2] * (6.0 + 2.0 * float(k)), 1.0, dirs[2])
				var cy := CylinderShape3D.new()
				cy.radius = 0.8
				cy.height = 4.0
				_body(me + dirs[3] * 8.0, cy, 2.0, dirs[3])
				_crag = _body(me + dirs[4] * 8.0, (load("res://scripts/shorekit.gd") as GDScript).call("crag_hull", 7, Vector3(2.0, 4.0, 2.4)), 1.2, dirs[4])
				_box(me + dirs[5] * 13.85, 1.0, dirs[5])      # (its far face 14.35 m off: into his capsule)
				_men = []
				for i in 6:
					_men.append(_spawn(me + dirs[i] * 14.6))
					(_men[i] as Node3D).global_position = _ground(me + dirs[i] * 14.6) + Vector3(0, 0.2, 0)   # (the spawn nudges a man off a crowded spot)
				_hold()                      # (held where they are set: a rifleman goes to cover)
				_step = 3
				_f = 0
		3:
			if _f == 40:
				_hold()
				var ey: Vector3 = (_p.get("_cam") as Camera3D).global_position
				_crag.global_position = ey + (_chest(_men[4]) - ey).normalized() * 8.0   # (on the line, whatever the ground does)
			if _f >= 42 and _f <= 42 + 8 * 5 and (_f - 42) % 8 == 0:
				var i := (_f - 42) / 8
				_ready_gun()
				_aim_at(_chest(_men[i]))
				var eye: Vector3 = (_p.get("_cam") as Camera3D).global_position
				var fh := get_root().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, _chest(_men[i]), 0xFFFFFFFF ^ (1 << 14), [_p.get_rid()]))
				print("AT 3. shot %d (man %s from you) meets first, %.1f m off: %s" % [i, str((_men[i] as Node3D).global_position - _p.global_position), eye.distance_to(fh["position"]) if not fh.is_empty() else -1.0, (str(fh["collider"]) + " " + str(PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(fh["rid"], int(fh["shape"]))))) if not fh.is_empty() else "nothing"])
				_shoot()
			if _f == 100:
				var gq := PhysicsRayQueryParameters3D.create(_p.global_position + Vector3(0, 1.5, 0) + _fwd() * 2.0, _p.global_position + _fwd() * 6.0 + Vector3(0, -3.0, 0), 0xFFFFFFFF ^ (1 << 14), [_p.get_rid()])
				var gh := get_root().get_world_3d().direct_space_state.intersect_ray(gq)
				if not gh.is_empty():
					print("AT 3. into the ground (shape %d): through it %.2f m (-1: stopped)" % [PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(gh["rid"], int(gh["shape"]))), float(_g.call("_through", get_root().get_world_3d().direct_space_state, gh, (gq.to - gq.from).normalized()))])
				var names := ["0.3 m wall", "6 m block", "three 1 m walls", "a pillar", "a crag's hull", "a 1 m wall, pressed to its far face"]
				for i in 6:
					print("AT 3. behind %s: %s" % [names[i], "dead" if not _alive(_men[i]) else "ALIVE (hp %.0f)" % _hp(_men[i])])
				_g.set("_mag", 1)
				_g.set("_reserve", 3)
				_g.set("_reloading", false)
				_g.set("_kick_open", false)
				_step = 4
				_f = 0
		4:
			if _f == 2:
				_aim_at(_p.global_position + _fwd() * 30.0 + Vector3(0, 1.0, 0))
				_shoot()
			if _f > 4 and int(_g.get("_mag")) >= 1 and not bool(_g.get("_reloading")) and not bool(_g.get("_open")) and float(_g.get("_rack_t")) < 0.0:
				print("AT 4. the cycle: fired, loaded again after %.2f s (reserve %d)" % [float(Time.get_ticks_msec()) / 1000.0 - _t_shot, int(_g.get("_reserve"))])
				_g.set("_reserve", 0)
				_step = 5
				_f = 0
			if _f > 600:
				print("AT 4. the cycle: NEVER loaded again (reloading %s, mag %d)" % [str(_g.get("_reloading")), int(_g.get("_mag"))])
				_step = 5
				_f = 0
		5:
			if _f % 10 == 1 and _f < 100:
				var P: GDScript = load("res://scripts/pickup.gd")
				var k: Node3D = P.new()
				current_scene.add_child(k)
				k.global_position = _p.global_position
			if _f == 30:
				print("AT 5. after three packs, in hand: reserve %d" % int(_g.get("_reserve")))
			if _f == 130:
				print("AT 5. after ten packs, in hand: reserve %d" % int(_g.get("_reserve")))
				_g.set("_reserve", 8)
				_g.call("add_reserve", 5)
				print("AT 5. 8 + 5 added: reserve %d (the cap is 9)" % int(_g.get("_reserve")))
				for b in _men:
					if is_instance_valid(b):
						b.queue_free()
				_men = [_spawn(_p.global_position + _fwd() * 12.0)]
				_step = 6
				_f = 0
		6:
			var b: Node3D = _men[0]
			var now := float(Time.get_ticks_msec()) / 1000.0
			var mk: Dictionary = (load("res://scripts/main.gd") as GDScript).get("_marks")
			var m: Variant = mk.get(b, null) if b.has_meta("at_mark") else null   # (the seconds left on his mark)
			match _sub:
				0:
					if _f < 40:
						return false
					_hold()
					b.set("_hp", 100000.0)
					b.set("_hp_max", 100000.0)
					_ready_gun()
					_aim_at(_chest(b))
					_v = _hp(b)
					_shoot()
					_sub = 1
				1:
					if now - _t_shot < 0.1:
						return false
					print("AT 6. a round takes off %.0f (HEAVY CORE %s); marked: %s" % [_v - _hp(b), str(_on("wu_at_heavy")), str(m != null)])
					_v = _hp(b)
					b.take_damage(100.0, _chest(b))
					print("AT 6. then 100 from anything else takes off %.1f" % (_v - _hp(b)))
					_sub = 2
				2:
					if now - _t_shot < 1.5:
						return false
					print("AT 6. 1.5 s after the round, the mark's time: %s" % ("%.2f s" % float(m) if m != null else "-"))
					_ready_gun()
					_v = _hp(b)
					_shoot()
					_sub = 3
				3:
					if now - _t_shot < 0.1:
						return false
					print("AT 6. a second round takes off %.0f; the mark's time %s" % [_v - _hp(b), "%.2f s" % float(m) if m != null else "-"])
					_v = _hp(b)
					b.take_damage(100.0, _chest(b))
					print("AT 6. ...and 100 now takes off %.1f (no stacking)" % (_v - _hp(b)))
					_v = float(m) if m != null else 0.0
					paused = true
					_t_shot = now
					_sub = 4
				4:
					if now - _t_shot < 1.0:
						return false
					paused = false
					print("AT 6. a second paused: the mark's time went from %.2f to %s" % [_v, "%.2f" % float(m) if m != null else "-"])
					if m != null:
						mk[b] = 0.05
					var ms: GDScript = load("res://scripts/main.gd")
					ms.set("_at_round", _p)
					print("AT 6. while a round strikes someone else, he takes x%.2f" % float(ms.call("mark_mult", b)))
					ms.set("_at_round", b)
					print("AT 6. ...while it strikes him: x%.2f" % float(ms.call("mark_mult", b)))
					ms.set("_at_round", null)
					_t_shot = now
					_sub = 5
				5:
					if now - _t_shot < 0.5:
						return false
					_v = _hp(b)
					b.take_damage(100.0, _chest(b))
					print("AT 6. the mark run out (marked: %s): 100 takes off %.1f" % [str(m != null), _v - _hp(b)])
					quit()
					return true
	return false
