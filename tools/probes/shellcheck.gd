extends SceneTree
# Egret's shelling (barrage.gd), headless: LVL (default 0) at STG (default 12)
# with SHELLING forced on, you made unkillable and stood at PX,PZ (default the
# spawn) for SECS (default 90); SHELL_LOG prints every shell (how far off it was
# aimed, where it came down from you, how high over your feet) and every burst
# (what it did to you and to the men in it). Ends with the count, the gaps
# between shells early and late, and the damage you took. For the roof:
# LVL=4 PX=-56 PZ=-8 stands you inside the estate's west end.
var _t0 := 0
var _hp0 := -1.0
var _placed := false
func _init() -> void:
	OS.set_environment("SHELLING", "1")
	OS.set_environment("SHELL_LOG", "1")
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 12)
	ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	if not _placed and OS.get_environment("PX") != "":
		_placed = true
		p.global_position = Vector3(float(OS.get_environment("PX")), p.global_position.y + 0.5, float(OS.get_environment("PZ")))
	p.set("_hp", 100000.0) if _hp0 < 0.0 else null
	if _hp0 < 0.0:
		_hp0 = 100000.0
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > float(OS.get_environment("SECS") if OS.get_environment("SECS") != "" else "90"):
		print("SHELLCHECK you took %.0f in %.0f s" % [_hp0 - float(p.get("_hp")), t])
		quit()
		return true
	return false
