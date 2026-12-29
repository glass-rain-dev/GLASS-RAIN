extends SceneTree
# The pause menu (env MODE=map|cut).
#  map: ESC in the fortress: menu up, game paused, music playing on; ESC
#       again: gone, game on. ESC, MAIN MENU twice: back at the title.
#  cut: the story's Bad Man intro: ESC brings the menu over it; clicks do not
#       move the scene on and its typing holds; his music plays on; ESC back to
#       the scene (still paused); F neither skips it (no key does since 2026-12-07) nor spends a medkit.
var _t0 := 0
var _m: Node
var _mode := ""
var _step := 0
var _mark := 0.0
var _cut: Node
var _a := 0.0
var _b := 0

func _init() -> void:
	_mode = OS.get_environment("MODE")
	var ms: Script = load("res://scripts/main.gd")
	if _mode == "map":
		ms.set("_level", 0)
		ms.set("_stage", 0)
		ms.set("_dbg_boss", "none")
	else:
		ms.set("_level", 6)
		ms.set("_stage", 4)
		ms.set("_story", true)
		ms.set("_dbg_boss", "badman")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _key(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)

func _click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = Vector2(640, 300)
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	Input.parse_input_event(up)

func _menu() -> Node:
	return get_first_node_in_group("pause_menu")

func _pos() -> float:
	var mu = _m.get("_music") if is_instance_valid(_m) else null
	if not is_instance_valid(mu):
		return -1.0
	var pl = mu.get("_player")
	return (pl as AudioStreamPlayer).get_playback_position() if pl is AudioStreamPlayer and (pl as AudioStreamPlayer).playing else -1.0

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if t - _mark < 1.0 and _step > 0:
		return false
	if _mode == "map":
		match _step:
			0:
				if t > 10.0:
					_key(KEY_ESCAPE); _step = 1; _mark = t
			1:
				_a = _pos()
				print("PAUSE map: after ESC: menu %s, paused %s, mouse %d" % [str(_menu() != null), str(paused), load("res://scripts/main.gd").get("_mouse")])
				_step = 2; _mark = t
			2:
				print("PAUSE map: a second on, the music moved %.2f s (it plays on under the menu)" % (_pos() - _a))
				_key(KEY_ESCAPE); _step = 3; _mark = t
			3:
				print("PAUSE map: ESC again: menu %s, paused %s" % [str(_menu() != null), str(paused)])
				_key(KEY_ESCAPE); _step = 4; _mark = t
			4:
				var q: Button = _menu().get("_quit")
				q.pressed.emit()
				print("PAUSE map: MAIN MENU once: still here %s, it says %s" % [str(_menu() != null), q.text])
				q.pressed.emit()
				_step = 5; _mark = t
			5:
				if t - _mark > 4.0:
					var ms: Script = load("res://scripts/main.gd")
					print("PAUSE map: MAIN MENU twice: level now %d (the title is -1), paused %s" % [int(ms.get("_level")), str(paused)])
					quit()
		return false
	# cut
	var p := get_first_node_in_group("player")
	match _step:
		0:
			for n in _m.get_children():
				if n.get_script() == load("res://scripts/cutscene.gd"):
					_cut = n
			if _cut != null:
				_key(KEY_ESCAPE); _step = 1; _mark = t
			elif t > 40.0:
				print("PAUSE cut: NO CUTSCENE"); quit()
		1:
			_b = int(_cut.get("_i"))
			_a = float((_cut.get("_text") as Label).visible_characters)
			print("PAUSE cut: ESC in the scene: menu %s, scene still up %s, line %d" % [str(_menu() != null), str(is_instance_valid(_cut)), _b])
			_click(); _key(KEY_SPACE)
			_step = 2; _mark = t
		2:
			var mu = _m.get("_music")
			print("PAUSE cut: a click and SPACE under the menu: line %d (was %d), typed %d (was %d); his music %s" % [int(_cut.get("_i")), _b, (_cut.get("_text") as Label).visible_characters, int(_a), "track %d, mode %d, at %.2f" % [int(mu.get("track")), mu.process_mode, _pos()] if is_instance_valid(mu) else "none"])
			_key(KEY_ESCAPE); _step = 3; _mark = t
		3:
			print("PAUSE cut: ESC again: menu %s, scene up %s, paused %s" % [str(_menu() != null), str(is_instance_valid(_cut)), str(paused)])
			p.set("_medkits", 2)
			p.set("_hp", 50.0)
			_key(KEY_F); _step = 4; _mark = t
		4:
			var mu2 = _m.get("_music")
			print("PAUSE cut: F: scene still up %s, paused %s, medkits %d (were 2), hp %.0f (was 50); his music mode %d, at %.2f" % [str(is_instance_valid(_cut) and not _cut.is_queued_for_deletion()), str(paused), int(p.get("_medkits")), float(p.get("_hp")), mu2.process_mode if is_instance_valid(mu2) else -1, _pos()])
			load("res://scripts/cutscene.gd").skip_all(self)
			_step = 5; _mark = t
		5:
			print("PAUSE cut: skipped by the probe: scene gone %s, paused %s, medkits %d, hp %.0f" % [str(not is_instance_valid(_cut)), str(paused), int(p.get("_medkits")), float(p.get("_hp"))])
			quit()
	return false
