extends SceneTree
# Arrive in a map by pod (env LVL, STAGE) and stay put on the deck: log when the
# hatch opens, when the garrison starts moving, and when the first hit lands.
# CROSS=1 moves the player through the sill as the ramp comes down.
var _t0 := 0
var _m: Node
var _open_ms := -1
var _crossed := false
var _released := false
var _start := {}
var _first_move := -1000.0
var _first_hit := -1000.0
var _last_log := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STAGE")) if OS.get_environment("STAGE") != "" else 8)
	ms.set("_pod_arriving", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0
func _process(_d: float) -> bool:
	if _t0 == 0: # Exclude the first frame's map build and shader warm-up.
		_t0 = Time.get_ticks_msec()
	var p := get_first_node_in_group("player") as Node3D
	var pod = _m.get("_pod_node")
	if p == null or pod == null or not is_instance_valid(pod):
		return false
	if _open_ms < 0 and float(pod.get("_door_to")) > 0.5:
		_open_ms = Time.get_ticks_msec()
		print("HOLD %6.2f  hatch opens (held: %s)" % [_s(), str(_m.call("soldiers_held"))])
	var since := float(Time.get_ticks_msec() - _open_ms) / 1000.0 if _open_ms >= 0 else -99.0
	if not _crossed and OS.get_environment("CROSS") == "1" and pod._door > 0.8:
		p.global_position = pod.to_global(Vector3(0.0, pod.DECK + 0.05, -pod.A - 0.05))
		_crossed = true
		print("HOLD %6.2f  crossed sill %.3f s after opening" % [_s(), since])
	if _open_ms >= 0 and not _released and not _m.call("soldiers_held"):
		_released = true
		print("HOLD %6.2f  soldiers active %.3f s after opening, boss held %s" % [_s(), since, str(_m.call("enemies_held"))])
	var moved := 0
	var n := 0
	for b in get_nodes_in_group("bots"):
		if not (b is Node3D) or not is_instance_valid(b):
			continue
		n += 1
		var id: int = b.get_instance_id()
		if not _start.has(id):
			_start[id] = (b as Node3D).global_position
		elif Vector2((b as Node3D).global_position.x - _start[id].x, (b as Node3D).global_position.z - _start[id].z).length() > 4.0:
			if _first_move < -500.0: print("  mover gargoyle %s from %s to %s" % [str(b.get("is_gargoyle")), str(_start[id]), str((b as Node3D).global_position)])
			moved += 1
	if moved > 0 and _first_move < -500.0:
		_first_move = since
		print("HOLD %6.2f  first bot 4 m off its post, %.2f s after the hatch opened" % [_s(), since])
	var hp := float(p.get("_hp"))
	if hp < float(p.get("_hp_max")) - 0.01:
		if _first_hit < -500.0:
			_first_hit = since
			print("HOLD %6.2f  first hit on the player, %.2f s after the hatch opened" % [_s(), since])
		p.set("_hp", p.get("_hp_max"))
	if _s() - _last_log > 1.0:
		_last_log = _s()
		print("HOLD %6.2f  pod state %d, %d enemies, %d off their posts, held %s" % [_s(), int(pod.get("state")), n, moved, str(_m.call("soldiers_held"))])
	if _s() > 16.0:
		quit()
		return true
	return false
