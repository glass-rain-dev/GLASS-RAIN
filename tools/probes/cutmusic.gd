extends SceneTree
# Cutscene music (env MODE=shop|badman|wynard): which music plays under a
# cutscene, and whether it is actually moving while the game is paused.
#  shop: a story run's opening shop: the briefing comes up on its own, over its
#        own theme (18), the shop's music held; ESC skips it, the shop's resumes.
#  badman: the story's Bad Man: his intro scene over HUSH, kept playing.
#  wynard: a debug filler scene as his fight opens, over his theme.
var _t0 := 0
var _m: Node
var _mode := ""
var _step := 0
var _mark := 0.0
var _cut: Node
var _pos := {}

func _init() -> void:
	_mode = OS.get_environment("MODE")
	var ms: Script = load("res://scripts/main.gd")
	match _mode:
		"shop":
			ms.set("_level", 3)
			ms.set("_story", true)
			ms.set("_intro_shop", true)
			ms.set("_briefed", false)
			ms.set("_owned", {"pistol": true, "smg": false, "rifle": false, "shotgun": false, "lmg": false, "launcher": false})
		"badman":
			ms.set("_level", 6)
			ms.set("_stage", 4)
			ms.set("_story", true)
			ms.set("_dbg_boss", "badman")
		"wynard":
			ms.set("_level", 0)
			ms.set("_stage", 4)
			ms.set("_story", false)
			ms.set("_dbg_boss", "wynard")
			ms.set("_debug_run", true)
			ms.set("_dbg_cutscenes", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _desc(n) -> String:
	if not is_instance_valid(n):
		return "none"
	var pl = n.get("_player")
	var mode: String = ["inherit", "pausable", "when_paused", "always", "disabled"][(n as Node).process_mode]
	var playing: bool = pl is AudioStreamPlayer and (pl as AudioStreamPlayer).playing
	var at: float = (pl as AudioStreamPlayer).get_playback_position() if playing else -1.0
	return "track %d (%s, %s, at %.2f s)" % [int(n.get("track")), mode, "playing" if playing else "not playing", at]

func _process(_d: float) -> bool:
	var t := _s()
	var p := get_first_node_in_group("player") as Node3D
	if p != null:
		p.set("_hp", 150.0)
	if _step == 0 and _cut == null:
		for n in _m.get_children():
			if n.get_script() == load("res://scripts/cutscene.gd"):
				_cut = n
				_mark = t
				print("CUT %s: a cutscene came up at %.1f s (paused %s); its own: %s | the game's: %s | kept under it: %s" % [_mode, t, str(paused), _desc(n.get("_music")), _desc(_m.get("_music")), str(n.get("_under") != null)])
		if t > 40.0:
			print("CUT %s: NO CUTSCENE in 40 s" % _mode)
			quit()
		return false
	match _step:
		0:
			if int(t * 2.0) != int((t - _d) * 2.0):
				print("CUT %s  t %.1f: the game's %s" % [_mode, t, _desc(_m.get("_music"))])
			# a few seconds in: is the music it should have moving?
			if t - _mark > float(OS.get_environment("WAIT") if OS.get_environment("WAIT") != "" else "4"):
				print("CUT %s: 4 s in (paused %s): its own %s | the game's %s" % [_mode, str(paused), _desc(_cut.get("_music")) if is_instance_valid(_cut) else "-", _desc(_m.get("_music"))])
				var lines: Array = _cut.get("lines")
				print("CUT %s: %d lines, the first by %s" % [_mode, lines.size(), str(lines[0].get("who"))])
				var ev := InputEventKey.new()
				ev.keycode = KEY_ESCAPE
				ev.pressed = true
				Input.parse_input_event(ev)
				_mark = t
				_step = 1
		1:
			if t - _mark > 6.0:
				print("CUT %s: 6 s after ESC: the scene %s, paused %s; the game's music %s" % [_mode, "gone" if not is_instance_valid(_cut) else "STILL UP", str(paused), _desc(_m.get("_music"))])
				var left := 0
				for n in _m.get_children():
					if n.get_script() == load("res://scripts/music.gd"):
						left += 1
				print("CUT %s: music nodes under the level now: %d" % [_mode, left])
				quit()
	return false
