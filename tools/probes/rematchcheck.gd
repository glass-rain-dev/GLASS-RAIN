extends SceneTree
# THE REMATCH (main.gd), end to end (headless; run it with APPDATA pointed at an
# empty folder: it plays a story run, and writes to BEST RUNS as one does).
# BOSS badman (default), wynard, behemoth, host or rain: his story wave on his
# own ground, come to with a loadout that is easy to tell (HP health, 1 unless
# set, which the rematch must make 150; over 150 comes with MEDICAL EXPERT II and
# must be kept; 2 medkits,
# 1 C4, ADRENALINE at 3 stacks, an SMG and a shotgun part empty). It is spent,
# you die, and the death screen's offer is taken as the mouse would (its button
# clicked). DO=won (default): the rematch won, the boss shot down through his own
# take_damage. DO=lost: died in, which must offer nothing more. DO=leave: MAIN
# MENU pressed at the offer. DO=dead: the boss killed in the run and then you,
# which must offer nothing. It says WRONG for anything not as it was, any scene
# in the rematch, and anything the rematch added to BEST RUNS, RUN HISTORY or
# ACT II. SHOT=1 (windowed) photographs the offer and the last card, to
# out/rematch_offer.png and out/rematch_<won or lost>.png.
const WAVE := {"badman": 4, "wynard": 9, "behemoth": 14, "host": 19, "rain": 24}
const GROUND := {"badman": 6, "wynard": 5, "behemoth": 2, "host": 15, "rain": 18}
var _ms: Script
var _st: Script
var _do := "won"
var _boss := "badman"
var _step := "run"
var _t := 0.0
var _all := 0.0
var _last := 0
var _was := {}
var _kept := []
var _scenes := 0
var _wrongs := 0
var _shot := false

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_boss = _env("BOSS", _boss)
	_do = _env("DO", _do)
	_ms = load("res://scripts/main.gd")
	_st = load("res://scripts/runstats.gd")
	load("res://scripts/settings.gd").set("act_two", false)
	var hp := float(_env("HP", "1"))
	var ups := {"adrenaline": true}
	if hp > 150.0:
		ups["medic"] = true
		ups["medic_2"] = true
	for kv: Array in [["_level", GROUND[_boss]], ["_story", true], ["_stage", WAVE[_boss]], ["_dbg_boss", "auto"], ["_debug_run", false],
			["_storm", mini(4, int(WAVE[_boss] / 5))], ["_saved_hp", hp], ["_saved_kits", 2], ["_saved_c4", 1], ["_saved_adren", Vector2(3.0, 20.0)],
			["_saved_weapon", "smg"], ["_saved_ammo", {"smg": {"mag": 11, "reserve": 222}, "shotgun": {"mag": 1, "reserve": 33}}],
			["_owned", {"pistol": true, "smg": true, "shotgun": true}], ["_upgrades", ups], ["_boss_log", ["wynard"]],
			["_pod_arriving", (_ms.get("POD_ARRIVE") as Dictionary).has(GROUND[_boss])]]:
		_ms.set(kv[0], kv[1])
	_st.call("begin", false)
	change_scene_to_file("res://main.tscn")     # (as the game loads a map)

# A click where it is, as the mouse makes one.
func _click(b: Button) -> void:
	var at := b.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = at
	mv.global_position = at
	get_root().push_input(mv, true)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_root().push_input(e, true)

func _say(s: String) -> void:
	print("REMATCH %5.1f %s: %s" % [_all, _step, s])

func _wrong(s: String) -> void:
	_wrongs += 1
	print("REMATCH %5.1f %s: WRONG %s" % [_all, _step, s])

func _go(s: String) -> void:
	_step = s
	_t = 0.0

func _end() -> bool:
	print("REMATCH done, %s %s: %s" % [_boss, _do, "all as it should be" if _wrongs == 0 else "%d WRONG" % _wrongs])
	quit()
	return true

func _snap(name: String) -> void:
	if _env("SHOT", "") == "1":
		get_root().get_texture().get_image().save_png("res://tools/probes/out/rematch_%s.png" % name)
		_say("photographed")

# What is written down of you: BEST RUNS, RUN HISTORY, ACT II.
func _books() -> Array:
	return [JSON.stringify(_ms.call("_load_leaderboard")), JSON.stringify(_st.call("load_all")), load("res://scripts/settings.gd").get("act_two")]

# What you have on you, as the player and main have it.
func _on_you(p: Node) -> Dictionary:
	var d := {"hp": snappedf(float(p.get("_hp")), 0.1), "kits": p.get("_medkits"), "c4": p.get("_c4"), "adren": (_ms.get("_saved_adren") as Vector2).x, "perks": str(_ms.get("_upgrades"))}
	var ws: Array = p.get("_weapons")
	var ks: Array = p.get("_weapon_keys")
	d["out"] = ks[int(p.get("_weapon_idx"))]
	for i in ws.size():
		if ks[i] != "pistol":
			d[ks[i]] = [ws[i].get("_mag"), ws[i].get("_reserve")]
	return d

func _scene_up() -> bool:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("cutscene.gd") and not n.is_queued_for_deletion():
			return true
	return false

func _shoot(m: Node) -> void:
	_ms.set("_src", "rifle")
	for n in m.get_children():
		if n is CharacterBody3D and n.get("is_boss") == true and n.has_method("take_damage") and not n.is_queued_for_deletion():
			n.call("take_damage", 900.0, (n as Node3D).global_position + Vector3.UP)
	_ms.set("_src", "")

func _cards(m: Node) -> String:
	var out := []
	for l in m.find_children("*", "Label", true, false):
		var s := str((l as Label).text)
		if s.contains("REMATCH") or s.contains("UNSALV") or s.contains("FELL") or s.contains("COMPLETE"):
			out.append(s)
	return " / ".join(out)

func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	var d := minf(float(now - _last) / 1000.0, 0.25) if _last > 0 else 0.0
	_last = now
	_t += d
	_all += d
	if _all > 170.0:
		_wrong("still going after 170 s")
		return _end()
	var m := current_scene
	if m == null or not is_instance_valid(m) or not m.is_inside_tree():
		return false
	var p := get_first_node_in_group("player")
	if _step != "title" and _scene_up():
		if _step == "rematch" or _step == "win":
			_scenes += 1
			if _scenes == 1:
				_wrong("a scene came up in the rematch")
		load("res://scripts/cutscene.gd").skip_all(self)
	match _step:
		"run":
			if p == null:
				return false
			if _was.is_empty():
				_was = _on_you(p)
				_say("came with %s" % str(_was))
				_was["hp"] = maxf(float(_was["hp"]), 150.0)     # (what the rematch must give you)
			p.set("_hp", 999.0)
			if _t < 7.0:
				return false
			if _do == "dead" and not m.get("_cleared"):
				_shoot(m)
				return false
			if _do == "dead" and _t < 9.0:
				return false
			# (all of it spent, and then you)
			for kv: Array in [["_medkits", 0], ["_c4", 0]]:
				p.set(kv[0], kv[1])
			_ms.set("_saved_adren", Vector2.ZERO)
			for w in p.get("_weapons"):
				w.set("_reserve", 5)
			p.call("save_run_state")
			p.call("_die")
			_kept = _books()
			var r: Dictionary = _st.get("run")
			_say("you died: history says %s on wave %d, the board has %d" % [r["outcome"], r["wave"], (JSON.parse_string(_kept[0]) as Array).size()])
			if r["outcome"] != "died" or (JSON.parse_string(_kept[0]) as Array).is_empty():
				_wrong("the run was not written down as lost")
			_go("offer")
		"offer":
			var of: Array = m.get("_offer") if m.get("_offer") != null else []
			if _do == "dead":
				if m.get("_level") == -1:
					_say("the title, nothing offered")
					return _end()
				if not of.is_empty():
					_wrong("a rematch offered with the boss dead")
					return _end()
				return false
			if of.is_empty():
				if _t > 8.0:
					_wrong("no offer after 8 s")
					return _end()
				return false
			if _t < 5.0:
				return false
			_say("offered: %s | %s; paused %s, cards %s" % [of[0].text, of[1].text, str(paused), _cards(m)])
			if not paused:
				_wrong("the boss goes on behind the card")
			_snap("offer")
			var b: Button = of[1 if _do == "leave" else 0]
			_click(b)
			if not b.disabled:
				_wrong("the click did not take")
				return _end()
			_go("title" if _do == "leave" else "rematch")
		"rematch":
			if p == null or bool(p.get("_dying")):
				return false
			if not has_meta("in"):
				set_meta("in", true)
				var have := _on_you(p)
				_say("in with %s, on map %d%s, paused %s" % [str(have), int(_ms.get("_level")), " by pod" if m.get("_pod_node") != null else "", str(paused)])
				if str(have) != str(_was):
					_wrong("not what you came with: %s" % str(_was))
				if not bool(_ms.get("_rematch")) or int(_ms.get("_level")) != int(GROUND[_boss]) or paused:
					_wrong("not a rematch on his ground")
				_t = 0.0
			p.set("_hp", 999.0)
			if _t < 9.0:
				return false
			var b: Node = m.get("_boss_node")
			_say("the boss: %s (his bar says %s), log %s" % [(b.get_script() as Script).resource_path.get_file() if is_instance_valid(b) else "none", (current_scene.get("_boss_name_lbl") as Label).text, str(_ms.get("_boss_log"))])
			if not is_instance_valid(b) or not (b.get_script() as Script).resource_path.ends_with(_boss + ".gd"):
				_wrong("not him")
			if _do == "lost":
				p.call("_die")
				_go("last")
			else:
				_go("win")
		"win":
			if p != null:
				p.set("_hp", 999.0)
			if m.get("_ending"):
				_say("he is down")
				_go("last")
			else:
				_shoot(m)
		"last":
			if int(_ms.get("_level")) == -1:
				_go("title")
				return false
			if not (m.get("_offer") as Array).is_empty():
				_wrong("a second rematch offered")
				return _end()
			if _t > (2.6 if _do == "lost" else 3.6) and not _shot:
				_shot = true
				_say("cards: %s" % _cards(m))
				_snap(_do)
			if _t > 16.0:
				_wrong("no title 16 s after it")
				return _end()
		"title":
			if int(_ms.get("_level")) != -1 or m.get("_level") != -1:
				if _t > 30.0:
					_wrong("no title")
					return _end()
				return false
			if _books() != _kept:
				_wrong("something was written down: %s" % str(_books()))
			if bool(_ms.get("_rematch")) or not (_ms.get("_walked_in") as Dictionary).is_empty() or paused:
				_wrong("left over at the title: rematch %s, paused %s" % [str(_ms.get("_rematch")), str(paused)])
			_say("the title; the board, the history and ACT II as they were: %s" % str(_books() == _kept))
			return _end()
	return false
