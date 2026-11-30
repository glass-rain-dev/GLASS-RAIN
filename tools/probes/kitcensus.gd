extends SceneTree
# Medkit drops (env LVL, STAGE, ROUNDS): load the map, then kill every enemy
# it has (reserves included), ROUNDS times over (fresh bots from the map's own
# spawner each round); count the kits that come down, where they stand against
# the floor under them, and walk the player into one to see it taken.
const Healthkit = preload("res://scripts/healthkit.gd")
var _t0 := 0
var _m: Node
var _step := 0
var _mark := 0.0
var _kills := 0
var _kits := 0
var _round := 0
var _rounds := 1
var _seen := {}
var _buried := 0
var _floating := 0
var _test_kit: Node3D
var _kits_before := 0
var _dead := {}
var _entered := 0
var _left_fast := 0

func _init() -> void:
	_rounds = int(OS.get_environment("ROUNDS")) if OS.get_environment("ROUNDS") != "" else 1
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 8)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	_m.child_entered_tree.connect(func(n: Node) -> void:
		if n.get_script() == Healthkit:
			_entered += 1
			var f := Engine.get_process_frames()
			n.tree_exiting.connect(func() -> void:
				if Engine.get_process_frames() - f < 5:
					_left_fast += 1))
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _count_new_kits(p: Node3D) -> void:
	var space := p.get_world_3d().direct_space_state
	for n in _m.get_children():
		if n.get_script() == Healthkit and not _seen.has(n):
			_seen[n] = true
			_kits += 1
			var k := n as Node3D
			var born := float(Time.get_ticks_msec() - _t0) / 1000.0
			var at := k.global_position
			var q := PhysicsRayQueryParameters3D.create(k.global_position + Vector3(0.0, 0.4, 0.0), k.global_position + Vector3(0.0, -6.0, 0.0))
			q.exclude = [(p as CollisionObject3D).get_rid()]
			q.collide_with_areas = false
			var h := space.intersect_ray(q)
			var gap: float = k.global_position.y - (h.position.y if not h.is_empty() else -99.0)
			# the box shows from origin+0.27 to +0.63 (bobbing 0.12): buried if the
			# floor is above that, floating if it hangs well clear
			if gap < -0.27:
				_buried += 1
			elif gap > 1.2:
				_floating += 1
			if _test_kit == null:
				_test_kit = k

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p != null:
		p.set("_hp", 150.0)
	match _step:
		0:
			if t > 9.0:
				p.set("_medkits", 0)
				_step = 1
		1:
			# everyone standing, and the reserve called in now
			var any := false
			for b in get_nodes_in_group("bots"):
				if b.get("_dead") == false and b.has_method("take_damage") and b.get("is_boss") != true:
					b.take_damage(99999.0, (b as Node3D).global_position + Vector3(0.0, 1.0, 0.0))
					any = true
			for b in get_nodes_in_group("bots"):
				if b.get("_dead") == true and not _dead.has(b) and b.get("is_boss") != true:
					_dead[b] = true
					_kills += 1
			_count_new_kits(p)
			if not any and t - _mark > 3.0:
				_round += 1
				if _round < _rounds:
					_m.call("_spawn_bots")
					_mark = t
				else:
					_step = 2
			elif any:
				_mark = t
		2:
			_count_new_kits(p)
			if _test_kit != null and is_instance_valid(_test_kit):
				_kits_before = int(p.get("_medkits"))
				p.global_position = _test_kit.global_position + Vector3(0.0, 0.2, 0.0)
				p.set("velocity", Vector3.ZERO)
			_mark = t
			_step = 3
		3:
			if t - _mark > 1.0:
				var taken: String = "no kit to try" if _kits == 0 else ("TAKEN (pouch %d -> %d)" % [_kits_before, int(p.get("_medkits"))] if int(p.get("_medkits")) > _kits_before else "NOT TAKEN (pouch %d)" % int(p.get("_medkits")))
				print("KITS LVL %s: %d kills, %d kits (%.1f%%; 8%% expected) | buried %d, floating %d | walk-in: %s | kits that entered the scene %d, gone within 5 frames %d" % [OS.get_environment("LVL"), _kills, _kits, 100.0 * float(_kits) / maxf(1.0, float(_kills)), _buried, _floating, taken, _entered, _left_fast])
				quit()
	return false
