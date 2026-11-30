extends SceneTree
# A wave that holds men back (env LVL, default the Stronghold; reloads until a
# roll holds some): kill the garrison that met you down past RESERVE_AT, then
# watch them come. How many, how fast, how far off and whether you could see
# their spots; the HUD count before and after; then kill everyone and check
# the wave clears.
var _ms: Script
var _m: Node
var _t0 := 0
var _step := 0
var _mark := 0.0
var _tries := 0
var _before: Array = []
var _lvl := 0

func _init() -> void:
	_lvl = int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0
	_ms = load("res://scripts/main.gd")
	_ms.set("_story", true)
	_ms.set("_dbg_boss", "none")
	_ms.set("_stage", 7)
	_load()

func _load() -> void:
	if _m != null:
		_m.queue_free()
	_ms.set("_level", _lvl)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()
	_tries += 1

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _label() -> String:
	var l = _m.get("_enemy_label")
	return (l as Label).text if l != null else "?"

func _process(_d: float) -> bool:
	if _m == null:
		return false
	var t := _s()
	var p := get_first_node_in_group("player") as Node3D
	if p != null:
		p.set("_hp", 150.0)
	match _step:
		0:
			if t < 5.0:
				return false
			var res: Array = _m.get("_reserve")
			if res.is_empty():
				if _tries > 12:
					print("RES no roll held men back in 12 tries")
					quit()
					return true
				_load()
				return false
			print("RES try %d: plan %s" % [_tries, str(_m.get("_muster_plan"))])
			print("RES on map %d, alive %d, label '%s', first_n %d, comes in %.0f s at the latest" % [get_nodes_in_group("bots").size(), int(_m.get("_bots_alive")), _label(), int(_m.get("_first_n")), float(_m.get("_reserve_t"))])
			for b in get_nodes_in_group("bots"):
				_before.append(b)
			# kill the garrison down to just past the threshold
			var keep := int(ceil(float(int(_m.get("_first_n"))) * 0.4)) - 1
			var bots := get_nodes_in_group("bots")
			for i in maxi(0, bots.size() - keep):
				bots[i].call("take_damage", 99999.0, (bots[i] as Node3D).global_position)
			_mark = t
			_step = 1
		1:
			if t - _mark > 1.5:
				var fresh := []
				for b in get_nodes_in_group("bots"):
					if not (b in _before):
						fresh.append(b)
				var space := (p as Node3D).get_world_3d().direct_space_state
				var eye := p.global_position + Vector3(0, 1.6, 0)
				var seen := 0
				var dists := []
				for b in fresh:
					var q := PhysicsRayQueryParameters3D.create(eye, (b as Node3D).global_position + Vector3(0, 1.2, 0))
					q.exclude = [(p as CollisionObject3D).get_rid()]
					var hit := space.intersect_ray(q)
					if hit.is_empty() or hit.collider == b:
						seen += 1
					dists.append(roundi((b as Node3D).global_position.distance_to(p.global_position)))
				dists.sort()
				print("RES 1.5 s after: %d came (reserve left %d), %d in plain sight of you, distances %s; alive %d, label '%s'" % [fresh.size(), (_m.get("_reserve") as Array).size(), seen, str(dists), int(_m.get("_bots_alive")), _label()])
				for b in get_nodes_in_group("bots"):
					b.call("take_damage", 99999.0, (b as Node3D).global_position)
				_mark = t
				_step = 2
		2:
			if t - _mark > 1.5:
				var left := get_nodes_in_group("bots").size()
				print("RES all killed: alive %d, %d bodies still standing, wave cleared: %s" % [int(_m.get("_bots_alive")), left, str(_m.get("_cleared"))])
				quit()
				return true
	return false
