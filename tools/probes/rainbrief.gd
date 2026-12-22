extends SceneTree
# THE RAIN's scene in the story (headless; env LVL, default 18, the Hospital,
# where the story meets him): boots his story wave (25) and reports the scene
# coming up as he first moves (its lines, the game held, how far off he
# was), then skips it and reports the fight going on. SHOT=1 (windowed) saves
# the scene's first line, typed, to out/rainbrief.png.
var _t0 := 0
var _seen := false
var _near := false
var _skip := -1.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 18)
	ms.set("_story", true)
	ms.set("_stage", 24)
	ms.set("_dbg_boss", "auto")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd"):
			return n
	return null
func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t > 6.0 and not _near and not _seen:
		_near = true                  # (at the Hospital he stands at the statue until you come up to him)
		for b in get_nodes_in_group("the_rain"):
			p.global_position = (b as Node3D).global_position + Vector3(0.0, 0.2, 10.0)
			print("RAINB you walk up to him")
	p.set("_hp", 99999.0)
	var b: Node3D = null
	for n in get_nodes_in_group("bots"):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("rain.gd"):
			b = n
	if b == null:
		if t > 10.0:
			print("RAINB no RAIN after 10 s")
			quit()
			return true
		return false
	var flat := Vector2(b.global_position.x - p.global_position.x, b.global_position.z - p.global_position.z).length()
	var c := _scene()
	if c != null and not _seen:
		_seen = true
		var ls: Array = c.get("lines")
		print("RAINB t %.1f: scene up, %d lines, first by %s: \"%s...\", last: \"...%s\", paused %s, it is %.0f m off (flat), state %s" % [t, ls.size(),
			str(ls[0]["who"]), str(ls[0]["text"]).substr(0, 40), str(ls[ls.size() - 1]["text"]).right(24), str(paused), flat, str(b.get("_st"))])
		_skip = t + (3.0 if OS.get_environment("SHOT") == "1" else 0.5)
	if OS.get_environment("SHOT") == "1" and _seen and _skip > 0.0 and t > _skip - 0.2 and c != null and not has_meta("shot"):
		set_meta("shot", true)
		get_root().get_texture().get_image().save_png("res://tools/probes/out/rainbrief.png")
	if _skip > 0.0 and t > _skip and c != null:
		load("res://scripts/cutscene.gd").skip_all(self)
		_skip = -2.0
	if _skip == -2.0 and c == null:
		_skip = t + 0.3                 # (the game comes back a few frames after the scene goes)
		return false
	if _skip > 0.0 and c == null and t > _skip and _seen:
		print("RAINB after skip: paused %s, its state %s, intro done %s, %.0f m off" % [str(paused), str(b.get("_st")), str(b.get("_intro_done")), flat])
		quit()
		return true
	if t > 40.0:
		print("RAINB timed out: scene seen %s, state %s, %.0f m off" % [str(_seen), str(b.get("_st")), flat])
		quit()
		return true
	return false
