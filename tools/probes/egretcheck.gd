extends SceneTree
# Egret's defeat scene (egretend.gd), headless or windowed: the story's
# Behemoth wave (15) on LVL (default 2, the Rooftops); its own intro skipped,
# then its last life knocked to nothing, and the scene run through. Every line
# of the talk is clicked on (SPACE every TAP s, 0.12 by default; SKIP=1 skips
# each half with F). It prints each state of the scene as it starts (with the
# hull's state, the head, the icicles in it, THE RAIN, the storm, you), each
# line as it comes up, and at the end whether you were given back (puppet,
# armed, the HUD) and the wave ended (cleared, the card, the storm's count).
# SHOTS=state@s,... (windowed, --audio-driver Dummy) photographs the scene s
# into that state, to out/egret_<state>_<s>.png. On the Rooftops it waits
# for the block's tearing (roof_storm.gd) to finish and prints it.
var _t0 := 0
var _hit := false
var _d: Node = null
var _st := ""
var _line := -1
var _c: Node = null
var _tap := 0.0
var _tap_every := 0.12
var _shots := {}
var _done_t := -1.0
var _skipped_intro := false
var _found := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 2)
	ms.set("_story", true)
	ms.set("_stage", 14)
	ms.set("_storm", 2)
	ms.set("_dbg_boss", "auto")
	if OS.get_environment("TAP") != "":
		_tap_every = float(OS.get_environment("TAP"))
	for s in OS.get_environment("SHOTS").split(",", false):
		var kv := s.split("@")
		if kv.size() == 2:
			_shots[s] = [kv[0], float(kv[1])]
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _scene() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd") and not n.is_queued_for_deletion():
			return n
	return null
func _key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	root.push_input(ev)
func _storm() -> String:
	var out := []
	for w in get_nodes_in_group("storm"):
		out.append(str(w.get("state")))
	return ",".join(out)
func _process(_dt: float) -> bool:
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var b: Node3D = null
	for n in get_nodes_in_group("bots"):
		var sc: Script = n.get_script()
		if sc != null and sc.resource_path.ends_with("behemoth.gd"):
			b = n
	var c := _scene()
	if not _hit:
		p.set("_hp", 99999.0)
		if c != null:
			load("res://scripts/cutscene.gd").skip_all(self)                # (its own intro: not this probe's)
			_skipped_intro = true
			return false
		if b == null or paused or t < 6.0 or str(b.get("_state")) != "fight" or not _skipped_intro:
			if t > 40.0:
				print("EGRET no fight to end after 40 s (Behemoth %s)" % str(b != null))
				quit()
				return true
			return false
		_hit = true
		b.set("_stage", 2)
		b.set("_hp", 1.0)
		b.call("take_damage", 500.0, Vector3.ZERO)
		print("EGRET t %.1f: last life ended, state %s, story %s" % [t, str(b.get("_state")), str(load("res://scripts/main.gd").get("_story"))])
		return false
	if not _found:
		for n in current_scene.get_children():
			var s: Script = n.get_script()
			if s != null and s.resource_path.ends_with("egretend.gd"):
				_d = n
				_found = true
		if not _found:
			if _done_t < 0.0:
				print("EGRET t %.1f: no scene came up (hull %s)" % [t, str(b.get("_state")) if b != null else "gone"])
				_done_t = t
			if t > _done_t + 6.0:
				quit()
				return true
			return false
	if is_instance_valid(_d):
		var st := str(_d.get("_st"))
		if st != _st:
			_st = st
			var head: Node3D = b.call("head_node") if b != null else null
			var stuck := 0
			if head != null and is_instance_valid(head):
				for k in head.get_children():
					if k is Node3D and k.get_child_count() == 1 and k.get_child(0) is MeshInstance3D and (k.get_child(0) as MeshInstance3D).mesh is CylinderMesh:
						stuck += 1
			var rn: Node3D = _d.get("_rain")
			if st == "talk_a":
				print("EGRET   framed: blink %s, held off you along %s at %s m, %s up, settled %s, you at %s" % [str(_d.get("_blink")), str((b.get("_hang_dir") as Vector3).snapped(Vector3(0.01, 0.01, 0.01))), str(b.get("_hang_off")), str(snappedf(float(b.get("_hang_y")) - p.global_position.y, 0.1)), str(b.call("settled")), str(p.global_position.snapped(Vector3(0.1, 0.1, 0.1)))])
			print("EGRET t %.1f: %s | hull %s at %s, headless %s, head down %s, icicles in it %d | rain %s | storm %s | puppet %s, unarmed %s, paused %s, held %s" % [t, st,
				str(b.get("_state")) if b != null else "gone", str(b.global_position.snapped(Vector3.ONE)) if b != null else "-",
				str(b.get("_headless")) if b != null else "-", str(b.get("_head_down")) if b != null else "-", stuck,
				str(rn.global_position.snapped(Vector3(0.1, 0.1, 0.1))) + " " + str(rn.get("_pose")) if is_instance_valid(rn) else "-",
				_storm(), str(p.get("puppet")), str(p.get("unarmed")), str(paused), str(load("res://scripts/main.gd").call("enemies_held"))])
		var dt := float(_d.get("_t"))
		for key in _shots.keys():
			var sh: Array = _shots[key]
			if sh[0] == st and dt >= float(sh[1]):
				_shots.erase(key)
				var path := "res://tools/probes/out/egret_%s_%s.png" % [st, str(sh[1])]
				get_root().get_texture().get_image().save_png(path)
				print("EGRET shot %s" % path)
	if c != null:
		var i := int(c.get("_i"))
		if i != _line or c != _c:
			_c = c
			_line = i
			var ls: Array = c.get("lines")
			if i >= 0 and i < ls.size():
				print("EGRET   line %d/%d %s: %s" % [i + 1, ls.size(), str(ls[i]["who"]), str(ls[i]["text"]).substr(0, 60)])
		if OS.get_environment("SKIP") == "1":
			load("res://scripts/cutscene.gd").skip_all(self)
		elif t > _tap:
			_tap = t + _tap_every
			_key(KEY_SPACE)
	if not is_instance_valid(_d):
		if _done_t < 0.0:
			_done_t = t
			var ms: Script = load("res://scripts/main.gd")
			var hud: Node = p.get("_player_hud")
			print("EGRET t %.1f: handed back | puppet %s, unarmed %s, hud %s, held %s | cleared %s, defeat pending %s, storm count %d, storm %s, boss alive %s" % [t,
				str(p.get("puppet")), str(p.get("unarmed")), str(hud.visible) if hud != null else "-", str(ms.call("enemies_held")),
				str(current_scene.get("_cleared")), str(current_scene.get("_defeat_pending")), int(ms.get("_storm")), _storm(), str(current_scene.get("_boss_alive"))])
		var storm: Node = current_scene.get("_roof_storm")          # (roof_storm.gd, the Rooftops' only)
		var torn: bool = storm != null and storm.get("on") == true
		if torn and storm.get("over") != true and t < _done_t + 40.0:
			return false
		if t > _done_t + 3.0:
			if torn:
				var fr: Array = load("res://scripts/main.gd").get("_flood_rects")
				print("EGRET t %.1f: the Rooftops torn in %.1f s | bits left %d, flooded roofs %d, signs %d, bridges %d" % [t, float(storm.get("t")),
					(storm.get("bits") as Array).size(), fr.size(), (storm.get("art").get("boards").get("signs") as Array).size(), (storm.get("art").get("bridges") as Array).size()])
			var lbl := ""
			for n in current_scene.find_children("*", "Label", true, false):
				if (n as Label).is_visible_in_tree() and (n as Label).text.contains("PACIFIED"):
					lbl = (n as Label).text
			print("EGRET t %.1f: card \"%s\", pod %s" % [t, lbl, str(current_scene.find_children("*", "", true, false).any(func(x: Node) -> bool: return x.get_script() != null and (x.get_script() as Script).resource_path.ends_with("droppod.gd")))])
			quit()
			return true
	if t > 150.0:
		print("EGRET timed out in %s" % _st)
		quit()
		return true
	return false
