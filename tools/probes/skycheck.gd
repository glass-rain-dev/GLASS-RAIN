extends SceneTree
# DEATH FROM ABOVE's number (headless): boots map LVL (default 0) with the perk
# at TIER (default 1), the garrison cleared, jumps you (JUMPS times, a double
# jump each) and prints what the readout says, on the ground and in the air,
# with the damage multiplier the guns read.
var _t0 := 0
var _p: Node
var _k := 0
var _next := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	var t := int(OS.get_environment("TIER")) if OS.get_environment("TIER") != "" else 1
	var up: Dictionary = ms.get("_upgrades")
	up["skyfall"] = true
	if t >= 2:
		up["skyfall_2"] = true
	if t >= 3:
		up["skyfall_3"] = true
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var now := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player")
		if _p == null or now < 5.0:
			_p = null
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		_next = now + 0.5
		return false
	if now >= _next:
		_next = now + 0.25
		var ui: Label = _p.get("_sky_ui")
		print("SKY %5.2f s  floor %s  readout %s '%s'  damage x%.2f" % [now, str(_p.is_on_floor()), "shown" if ui.visible else "hidden", ui.text, float(_p.call("damage_mult"))])
		_k += 1
		if _k == 2 or _k == 3 or _k == 9:
			Input.action_press("jump")
		else:
			Input.action_release("jump")
	if _k > 16:
		quit()
	return false
