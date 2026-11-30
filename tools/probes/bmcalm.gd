extends SceneTree
# The Bad Man left alone (headless, the Homestead): once he first hides, stands
# you NEAR m from him (default 3) and keeps you there without a shot fired.
# Prints his state after 5 s beside him (he should still be hiding: walking up
# does nothing) and how long he waited before the toll sent him (CALM_LIMIT).
var _t0 := 0
var _b: Node3D
var _hide_at := -1.0
var _noted := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 9999.0)
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var st := str(_b.get("_state"))
	if _hide_at < 0.0:
		if st == "hiding":
			_hide_at = t
		return false
	if st == "hiding":
		var near := float(OS.get_environment("NEAR")) if OS.get_environment("NEAR") != "" else 3.0
		var away := Vector3(p.global_position.x - _b.global_position.x, 0.0, p.global_position.z - _b.global_position.z)
		if away.length() < 0.1:
			away = Vector3(1.0, 0.0, 0.0)
		p.global_position = _b.global_position + away.normalized() * near + Vector3(0.0, 0.3, 0.0)
		if not _noted and t - _hide_at > 5.0:
			_noted = true
			print("CALM: 5 s at %.1f m from him: %s" % [near, st])
	else:
		print("CALM: he moved after %.1f s (%s, enraged %s)" % [t - _hide_at, st, str(_b.get("_enraged"))])
		quit()
	if t - _hide_at > 40.0:
		print("CALM: still hiding after 40 s"); quit()
	return false
