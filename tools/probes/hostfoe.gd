# THE HOST and one of the garrison turned on it (headless): the Plant (LVL 15)
# on THE HOST's wave, you put far off so it stays asleep in its nest, and a man
# of KIND (rifle, brute, runner; default rifle) set down AWAY m (default 9) off
# it at bearing DEG (default 90: east of it). Every half second: whom he has
# (_foe), his rounds, reload and fire clocks; every round of his that leaves,
# where it ends and what it struck (the collider, its groups) and how near THE
# HOST's aim point it went; and what the garrison's rounds have taken off it
# (garrison_taken), over SECS (default 20).
extends SceneTree
var _m: Node
var _w: Node3D
var _man: Node3D
var _t0 := 0
var _secs := 20.0
var _log_t := 0.0
var _rounds := {}          # projectile -> [last position, its targets]
var _fired := 0
var _landed := {}

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 15)
	ms.set("_stage", 19)
	ms.set("_dbg_boss", "host")
	ms.set("_debug_run", true)
	if OS.get_environment("SECS") != "":
		_secs = float(OS.get_environment("SECS"))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _w == null:
		for b in get_nodes_in_group("bots"):
			if b.get_script() != null and str(b.get_script().resource_path).ends_with("host.gd"):
				_w = b
		if _w == null:
			if _s() > 15.0:
				print("HFOE no host"); quit()
			return false
	p.set("_hp", p.get("_hp_max"))
	if _man == null:
		var map := _w.get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(map) == 0 or _s() < 4.0:
			return false
		p.global_position = _w.global_position + Vector3(40.0, 0.5, 30.0)   # far off and out of its sight: it sleeps
		var deg := float(OS.get_environment("DEG")) if OS.get_environment("DEG") != "" else 90.0
		var away := float(OS.get_environment("AWAY")) if OS.get_environment("AWAY") != "" else 9.0
		var at := _w.global_position + Vector3(cos(deg_to_rad(deg)), 0.0, -sin(deg_to_rad(deg))) * away
		at = NavigationServer3D.map_get_closest_point(map, at)
		var kind := OS.get_environment("KIND") if OS.get_environment("KIND") != "" else "rifle"
		var before := get_nodes_in_group("bots").size()
		_m.call("spawn_add", at + Vector3(0.0, 0.3, 0.0), kind)
		var list := get_nodes_in_group("bots")
		_man = list[list.size() - 1] as Node3D
		print("HFOE %5.1f  the host at %s (%s), a %s set down at %s (%d bots before)" % [_s(), _w.global_position, _w.get("_state"), kind, at, before])
		return false
	# every round in flight: the man's, followed to where it ends
	for n in _m.get_children():
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("projectile.gd") and not _rounds.has(n) and not _landed.has(n):
			if n.get("_shooter") == _man:
				_rounds[n] = [n.global_position, n.get("_targets")]
				_fired += 1
	for n in _rounds.keys():
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			_rounds[n][0] = (n as Node3D).global_position
			continue
		var end: Vector3 = _rounds[n][0]
		var aim: Vector3 = _w.call("aim_point")
		var line := ""
		if is_instance_valid(_man):
			# the line a round of his takes, cast as projectile.gd casts it: what it meets first
			var from: Vector3 = (_man.get("_muzzle") as Node3D).global_position if _man.get("_muzzle") != null else _man.global_position + Vector3(0.0, 2.0, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from, from + (aim - from).normalized() * 30.0)
			q.collide_with_areas = false
			q.exclude = [(_man as CollisionObject3D).get_rid()]
			q.collision_mask = 0xFFFFFFFF & ~(1 << 10)   # (projectile.gd: past the shields, Shield.LAYER)
			var h := _man.get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				var c: Object = h["collider"]
				line = " | the line meets %s (%s, script %s, groups %s, layer %d) at %.2f m from the aim" % [(c as Node).name, c.get_class(), c.get_script().resource_path.get_file() if c.get_script() != null else "-", str((c as Node).get_groups()), (c as CollisionObject3D).collision_layer if c is CollisionObject3D else -1, (h["position"] as Vector3).distance_to(aim)]
		print("HFOE %5.1f  round %d ended at %s, %.2f m from its aim point (targets %s)%s" % [_s(), _fired, end, end.distance_to(aim), str(_rounds[n][1]), line])
		_rounds.erase(n)
		_landed[n] = true
	_log_t -= d
	if _log_t <= 0.0:
		_log_t = 0.5
		var f = _man.get("_foe") if is_instance_valid(_man) else null
		var fs := "none"
		if f != null and is_instance_valid(f):
			fs = str((f as Node).name) + (" (THE HOST)" if f == _w else "")
		print("HFOE %5.1f  host %s hp %.0f garrison_taken %.1f | man: foe %s, rounds %s, reload %.2f, fire %.2f, dist %.1f, dead %s" % [
			_s(), _w.get("_state"), float(_w.get("_hp")), float(_w.get("garrison_taken")), fs,
			str(_man.get("_rounds")) if is_instance_valid(_man) else "-", float(_man.get("_reload_t")) if is_instance_valid(_man) else 0.0,
			float(_man.get("_fire_t")) if is_instance_valid(_man) else 0.0,
			_man.global_position.distance_to(_w.global_position) if is_instance_valid(_man) else -1.0, str(_man.get("_dead")) if is_instance_valid(_man) else "freed"])
	if _s() > _secs + 5.0:
		print("HFOE end: %d rounds fired, garrison_taken %.1f" % [_fired, float(_w.get("garrison_taken"))])
		quit()
	return false
