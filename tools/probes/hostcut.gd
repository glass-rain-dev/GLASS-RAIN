extends SceneTree
# THE HOST's story scene: boots story wave 20 on LVL, reports whether a cutscene
# is up (and the tree paused) once it has risen, and its first lines.
var _t0 := 0
var _done := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 19)
	ms.set("_story", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if s > 4.0 and not _done:
		for n in get_root().find_children("*", "CanvasLayer", true, false):
			if n.get_script() != null and str(n.get_script().resource_path).ends_with("cutscene.gd"):
				var ls: Array = n.get("lines")
				print("HOSTCUT %.1f s: scene up, paused %s, %d lines, first: %s / last: %s" % [s, str(paused), ls.size(), ls[0]["who"], ls[ls.size() - 1]["who"]])
				_done = true
	if s > 20.0:
		if not _done:
			print("HOSTCUT no scene by 20 s")
		quit()
		return true
	return false
