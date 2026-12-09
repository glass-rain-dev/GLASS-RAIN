extends SceneTree
# Wynard's scene in the story (headless; env LVL, default 0): boots his story
# wave, wakes him, and reports the scene coming up as he stands (its lines, the
# game held), then skips it and reports him getting on with the fight. SHOT=1
# (windowed) saves the scene's first line, typed, to out/wynbrief.png.
var _t0 := 0
var _woke := -1.0
var _seen := false
var _skip := -1.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_story", true)
	ms.set("_stage", 9)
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
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	p.set("_hp", 99999.0)
	var w: Node = null
	for b in get_nodes_in_group("bots"):
		var sc: Script = b.get_script()
		if sc != null and sc.resource_path.ends_with("wynard.gd"):
			w = b
	if w == null:
		if t > 10.0:
			print("WYNB no Wynard after 10 s")
			quit()
			return true
		return false
	if _woke < 0.0 and t > 1.0:
		w.set("_woken", true)
		_woke = t
		print("WYNB t %.1f: woke him (state %s, held %s)" % [t, str(w.get("_state")), str(get_first_node_in_group("game").call("enemies_held"))])
	var c := _scene()
	if c != null and not _seen:
		_seen = true
		var ls: Array = c.get("lines")
		print("WYNB t %.1f: scene up, %d lines, first by %s: \"%s...\", paused %s, his state %s" % [t, ls.size(), str(ls[0]["who"]), str(ls[0]["text"]).substr(0, 40), str(paused), str(w.get("_state"))])
		_skip = t + (3.0 if OS.get_environment("SHOT") == "1" else 0.5)
	if OS.get_environment("SHOT") == "1" and _seen and _skip > 0.0 and t > _skip - 0.2 and c != null and not has_meta("shot"):
		set_meta("shot", true)
		get_root().get_texture().get_image().save_png("res://tools/probes/out/wynbrief.png")
	if _skip > 0.0 and t > _skip and c != null:
		load("res://scripts/cutscene.gd").skip_all(self)
		_skip = -2.0
	if _skip == -2.0 and c == null:
		_skip = t + 0.3                 # (the game comes back a few frames after the scene goes)
		return false
	if _skip > 0.0 and c == null and t > _skip and _seen:
		var bar: Variant = current_scene.get("_boss_bar_layer")
		print("WYNB after skip: paused %s, his state %s, intro done %s, his bar shown %s" % [str(paused), str(w.get("_state")), str(w.get("_intro_done")), str(bar != null and (bar as CanvasLayer).visible)])
		quit()
		return true
	if t > 30.0:
		print("WYNB timed out: scene seen %s, state %s, held %s" % [str(_seen), str(w.get("_state")), str(get_first_node_in_group("game").call("enemies_held"))])
		quit()
		return true
	return false
