extends SceneTree
# A brute shelling you (env LVL, default 4; AWAY metres off, default 24; SECS):
# clears the garrison, stands one brute out in front of the player, who cannot
# die and never moves, and tallies every hit the player takes from him while
# he runs his own AI. Checks the shells still leave the Maul's muzzle and land.
# ELITE=1: the elite brute (bot.gd EBRUTE_*), his volleys.
var _t0 := 0
var _m: Node
var _p: Node3D
var _b: Node3D
var _hits := 0
var _dmg := 0.0
var _set := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 4)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player") as Node3D
	if _p == null or s < 12.0:
		return false
	if not _set:
		_set = true
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		var away := float(OS.get_environment("AWAY")) if OS.get_environment("AWAY") != "" else 24.0
		_m.call("_spawn_bot", _p.global_position + f.normalized() * away, true, false, false, false, false, false, false, false, false, false,
			OS.get_environment("ELITE") == "1")
		_p.set("_hp", 100000.0)
		return false
	var hp := float(_p.get("_hp"))
	if hp < 100000.0:
		_hits += 1
		_dmg += 100000.0 - hp
		_p.set("_hp", 100000.0)
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 30.0
	if s > 12.0 + secs:
		for b in get_nodes_in_group("bots"):
			_b = b
		print("BRUTEFIRE %.0f s: %d hits, %.0f damage (brute at %.1f m, ready %.2f)" % [secs, _hits, _dmg,
			_b.global_position.distance_to(_p.global_position) if _b else -1.0, float(_b.get("_ready_amt")) if _b else -1.0])
		quit()
		return true
	return false
