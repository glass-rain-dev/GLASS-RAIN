extends SceneTree
# The Host fight's INFESTED / GARRISON line (run windowed: --resolution
# 1280x720): boots THE HOST's stage on map LVL (default 0), keeps the player
# alive, kills the soldier nearest the Host every KILL seconds (default 2) so it
# has bodies to raise, and at SECS (default 40) prints the line's text and
# saves a picture of the screen: tools/probes/out/host_tally.png.
var _t0 := 0
var _kill_t := 0.0
var _host: Node3D
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 19)
	ms.set("_dbg_boss", "host")
	ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 100000.0)
	if _host == null:
		for n in get_root().find_children("*", "CharacterBody3D", true, false):
			if str(n.get_script().resource_path if n.get_script() else "").ends_with("host.gd"):
				_host = n
		return false
	if s > 14.0:
		_kill_t -= d
		if _kill_t <= 0.0:
			_kill_t = float(OS.get_environment("KILL")) if OS.get_environment("KILL") != "" else 2.0
			var best: Node3D = null
			var bd := 1e9
			for b in get_nodes_in_group("bots"):
				if b != _host and not bool(b.get("_dead")) and not b.is_in_group("infested") and b.has_method("ally_down"):
					var dd := (b as Node3D).global_position.distance_to(_host.global_position)
					if dd < bd:
						bd = dd
						best = b
			if best != null:
				for n in 30:
					if best.get("_dead"):
						break
					best.call("take_damage", 40.0, best.global_position + Vector3(0, 1.2, 0))
	var secs := float(OS.get_environment("SECS")) if OS.get_environment("SECS") != "" else 40.0
	if s > secs:
		var m := current_scene
		var a = m.get("_tally_inf")
		var b = m.get("_tally_live")
		print("TALLY ", (a as Label).text if a else "(none)", " | ", (b as Label).text if b else "(none)", " | raised ", _host.get("raised"))
		get_root().get_texture().get_image().save_png("res://tools/probes/out/host_tally.png")
		quit()
		return true
	return false
