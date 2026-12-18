extends SceneTree
# A boss's defeat scene in the story (headless; env BOSS badman, wynard or
# mission, default badman). Boots his story wave on his own map (the Penthouse,
# the Auditorium, the Plant), wakes him, skips his intro, then KILLAT (default 3) s after it
# kills him through his own _die; reports how long after his death the defeat
# scene comes up (its lines, first and last, the game held), skips it with F
# and reports the game going on (the cleared card and your pod after it).
# SHOT=1 (windowed) photographs the scene's LINE (default 0), typed, to
# out/defeat_<boss>.png. It prints the music playing (every music.gd node, its
# track and loudness) as he dies, as the scene comes up, and after it: his own
# track should play on into the scene and fade after it (2026-12-08).
# BOSS=mission (2026-12-17): THE HOST's intro skipped, its first form brought to
# nothing (host.gd _begin_devour), the merge scene (Cutscene.host_devour)
# printed line by line and skipped, then MISSION, the second form, killed 6 s
# after she is up, and her defeat scene (Cutscene.host_defeat) as above.
var _boss := "badman"
var _t0 := 0
var _intro_skipped := -1.0
var _died := -1.0
var _seen := false
var _skip := -1.0
var _line_at := -1.0
var _file := ""            # the script of the one killed (mission: hostqueen.gd)
var _host_phase := 0       # mission: 0 its first form up, 1 devoured, 2 the queen to kill
var _queen_at := -1.0

func _init() -> void:
	if OS.get_environment("BOSS") != "":
		_boss = OS.get_environment("BOSS")
	var ms: Script = load("res://scripts/main.gd")
	_file = "hostqueen.gd" if _boss == "mission" else _boss + ".gd"
	ms.set("_level", {"badman": 6, "wynard": 5, "mission": 15}.get(_boss, 6))
	ms.set("_story", true)
	ms.set("_stage", {"badman": 4, "wynard": 9, "mission": 19}.get(_boss, 4))
	ms.set("_dbg_boss", "auto")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd") and not n.is_queued_for_deletion():
			return n
	return null

func _press_f() -> void:
	load("res://scripts/cutscene.gd").skip_all(self)     # (no key skips a scene now)

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player")
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	p.set("_hp", 99999.0)
	if _boss == "mission" and _host_phase < 2:
		return _host_first(t)
	var b: Node = _find(_file)
	var c := _scene()
	if _died < 0.0:
		if b == null:
			if t > 15.0:
				print("DEFEAT no %s after 15 s" % _boss)
				quit()
			return false
		if _boss == "wynard" and not bool(b.get("_woken")):
			b.set("_woken", true)
		if c != null and _intro_skipped < 0.0:
			var ls: Array = c.get("lines")
			print("DEFEAT t %.1f: his intro is up (%d lines): skipped" % [t, ls.size()])
			_press_f()
			_intro_skipped = t
			return false
		var kill_at := float(OS.get_environment("KILLAT")) if OS.get_environment("KILLAT") != "" else 3.0
		var since := t - maxf(_intro_skipped, 0.0)
		if c == null and since > kill_at and t > 4.0:
			b.call("_die")
			_died = t
			print("DEFEAT t %.1f: %s killed (_die); music %s" % [t, _boss, _music()])
		return false
	if c != null and not _seen:
		_seen = true
		var ls: Array = c.get("lines")
		print("DEFEAT t %.1f: the defeat scene is up %.1f s after his death: %d lines, paused %s" % [t, t - _died, ls.size(), str(paused)])
		print("DEFEAT   music under the scene: %s" % _music())
		print("DEFEAT   first, %s: \"%s\"" % [str(ls[0]["who"]), str(ls[0]["text"]).substr(0, 60)])
		print("DEFEAT   last, %s: \"%s\"" % [str(ls[ls.size() - 1]["who"]), str(ls[ls.size() - 1]["text"]).substr(0, 60)])
		if OS.get_environment("SHOT") == "1":
			var want := int(OS.get_environment("LINE")) if OS.get_environment("LINE") != "" else 0
			for k in want:
				c.call("_next")
			_line_at = t
			_skip = t + 3.0
		else:
			_skip = t + 0.5
	if _line_at > 0.0 and t > _line_at + 2.6 and not has_meta("shot"):
		set_meta("shot", true)
		get_root().get_texture().get_image().save_png("res://tools/probes/out/defeat_%s.png" % _boss)
	if _skip > 0.0 and t > _skip and c != null:
		_press_f()
		_skip = -2.0
		return false
	if _skip == -2.0 and c == null:
		_skip = t + 0.4
		return false
	if _seen and _skip > 0.0 and c == null and t > _skip + 2.5:
		var pod := false
		for n in get_root().find_children("*", "", true, false):
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with("droppod.gd") and n.get("enemy") != true:
				pod = true
		print("DEFEAT   music 2.5 s after the skip: %s" % _music())
		print("DEFEAT 2.5 s after the skip: paused %s, the stage cleared %s, the card waiting %s, your pod called %s" % [str(paused), str(get_first_node_in_group("game").get("_cleared")), str(get_first_node_in_group("game").get("_defeat_pending")), str(pod)])
		quit()
		return true
	if _died > 0.0 and t > _died + 12.0 and not _seen:
		print("DEFEAT no defeat scene 12 s after his death")
		quit()
		return true
	return false

# Every music.gd node in the tree: its track and its player's loudness.
func _music() -> String:
	var out: Array = []
	var todo: Array[Node] = [get_root()]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("music.gd") and not n.is_queued_for_deletion():
			var pl = n.get("_player")
			out.append("track %s at %.0f dB" % [str(n.get("track")), (pl as AudioStreamPlayer).volume_db if pl is AudioStreamPlayer else -99.0])
	return "none" if out.is_empty() else ", ".join(out)

func _find(file: String) -> Node:
	for n in get_root().find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("/" + file) and not n.is_queued_for_deletion():
			return n
	return null

# BOSS=mission: THE HOST's first form, its intro skipped and brought to
# nothing; the merge scene printed and skipped; the queen up, then handed on.
func _host_first(t: float) -> bool:
	var c := _scene()
	if _host_phase == 0:
		var h := _find("host.gd")
		if h == null:
			if t > 15.0:
				print("DEFEAT no host after 15 s")
				quit()
			return false
		if c != null and _intro_skipped < 0.0:
			print("DEFEAT t %.1f: its intro is up (%d lines): skipped" % [t, (c.get("lines") as Array).size()])
			_press_f()
			_intro_skipped = t
			return false
		if c == null and t > 4.0 and t - maxf(_intro_skipped, 0.0) > 2.0:
			h.call("_begin_devour")
			_host_phase = 1
			print("DEFEAT t %.1f: THE HOST's first form brought down (_begin_devour); music %s" % [t, _music()])
		return false
	if c != null and not has_meta("devour_seen"):
		set_meta("devour_seen", true)
		var ls: Array = c.get("lines")
		print("DEFEAT t %.1f: the merge scene is up: %d lines, paused %s" % [t, ls.size(), str(paused)])
		for l: Dictionary in ls:
			print("DEFEAT   %s: \"%s\"" % [str(l["who"]), str(l["text"]).substr(0, 70)])
		_press_f()
		return false
	var q := _find("hostqueen.gd")
	if q != null:
		if _queen_at < 0.0:
			_queen_at = t
			print("DEFEAT t %.1f: MISSION is up" % t)
		if t > _queen_at + 6.0:
			_host_phase = 2
	elif t > 60.0:
		print("DEFEAT no queen by 60 s")
		quit()
	return false
