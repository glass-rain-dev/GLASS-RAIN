extends SceneTree
# The debug console (headless; env LVL, default 0): ~ opens it (the game
# held), commands typed and run, ~ shuts it (the game back); then NOCLIP flown
# (JUMP held: you rise, nothing under you), and WALLHACKS: a ray from your eye
# at a soldier behind cover is stopped by the stone without, and finds him with;
# then GODMODE: a blow of 500 and a fall cost nothing (and are felt: the flash,
# ADRENALINE's stack, PANIC ROOM's shield, its once-a-map save unspent), flipped
# off a blow costs again, and with it on K twice still ends you.
# BOARD=1: BEST RUNS instead: a story run that has a switch on for a moment and
# off again is not put on the board; one that never had one is, and so is one
# that had it on and off with the game held under the console, or only in the
# shop (LVL=3); and a new run starts clean. It empties the board and puts it
# back, but point APPDATA somewhere else all the same.
# END=died (K twice) or quit: all four typed on, the run ended, and on the title
# after it the three switches are off and DEBUG MENU still there (WARM=0 is quicker).
# TITLE=1: on the title instead: ~ does nothing under the LOADING card, DEBUG MENU
# is hidden until `debug` is typed (which opens it), and `debug 0` hides it again;
# then ACT II, locked and unlocked by `act2`, for one who has finished the first act
# and one who has not: the buttons, its board, the debug menu's ACT, and its button
# clicked each way.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _step := 0
var _at := 0.0
var _y0 := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", -1 if OS.get_environment("TITLE") != "" else (int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", OS.get_environment("BOARD") == "")
	ms.set("_story", OS.get_environment("BOARD") != "")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	Build_key(e, code, down)
	Input.parse_input_event(e)
func Build_key(e: InputEventKey, code: Key, down: bool) -> void:
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
func _console() -> Node:
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("console.gd"):
			return n
	return null
func _type(c: Node, text: String) -> void:
	var le: LineEdit = c.get("_line")
	le.text = text
	le.text_submitted.emit(text)
func _title() -> bool:
	var m := current_scene
	var c := _console()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var item: Control = m.get("_dbg_item")
	var panel: Control = m.get("_dbg_panel")
	match _step:
		0:
			_t0 = Time.get_ticks_msec()
			_key(KEY_QUOTELEFT, true)
			_key(KEY_QUOTELEFT, false)
			_step = 1
		1:
			if t > 1.0 and m.get("_menu_loading") != null and _at == 0.0:
				_at = t
				print("CON under the LOADING card, ~ pressed: open %s (should be false)" % str(c.get("_open")))
			if m.get("_menu_loading") == null:
				print("CON title up: DEBUG MENU shown %s, panel %s (should be false, false)" % [str(item.is_visible_in_tree()), str(panel.visible)])
				_key(KEY_QUOTELEFT, true)
				_key(KEY_QUOTELEFT, false)
				_step = 2
				_at = t
		2:
			if t > _at + 0.3:
				print("CON ~ on the title: open %s, paused %s" % [str(c.get("_open")), str(paused)])
				_type(c, "help")
				print("CON help:\n" + (c.get("_out") as Label).text)
				_type(c, "debug")
				_step = 3
				_at = t
		3:
			if t > _at + 0.4:
				print("CON after `debug`: console open %s, paused %s, panel %s, mouse %d" % [str(c.get("_open")), str(paused), str(panel.is_visible_in_tree()), Input.mouse_mode])
				panel.visible = false
				print("CON panel closed: DEBUG MENU shown %s (should be true)" % str(item.is_visible_in_tree()))
				_type(c, "debug 0")
				print("CON after `debug 0`: DEBUG MENU shown %s, panel %s (should be false, false)" % [str(item.visible), str(panel.visible)])
				var set: Script = load("res://scripts/settings.gd")
				for done: bool in [false, true]:
					set.set("act_two", done)
					for cmd: String in ["act2 0", "act2"]:
						_type(c, cmd)
						_acts("Act I %s, `%s`" % ["finished" if done else "not finished", cmd])
				_type(c, "act2 0")
				var two: Button = (m.get("_acts_ui") as Dictionary)["two"][0]
				two.pressed.emit()
				print("CON ACT II clicked, locked: it says \"%s\", the act %d, the level %d (should be COMING SOON, 1, -1)" % [two.text, Main._act, Main._level])
				_step = 4
				_at = t
		4:
			if t > _at + 2.4:
				var two: Button = (m.get("_acts_ui") as Dictionary)["two"][0]
				print("CON   2.4 s on: \"%s\"" % two.text)
				_type(c, "act2")
				two.pressed.emit()
				print("CON ACT II clicked, unlocked: the act %d (should be 2)" % Main._act)
				quit()
				return true
	return false

# What of ACT II the title shows.
func _acts(what: String) -> void:
	var ui: Dictionary = current_scene.get("_acts_ui")
	var up := []
	for k: String in ["two", "one"]:
		for b: Button in ui[k]:
			if b.visible: up.append(b.text)
	var pick := (current_scene.get("_dbg_ui") as Dictionary)["act"] as OptionButton
	print("CON %s: %s; its board %s; the debug menu's \"%s\" can be picked %s" % [what, str(up), str((ui["board"][0] as Control).visible), pick.get_item_text(1), str(not pick.is_item_disabled(1))])

const CASES := ["", "noclip", "wallhacks", "godmode", "held"]
var _case := 0
var _kept := PackedByteArray()
var _had := false
func _board(p: Node3D, c: Node, t: float) -> bool:
	var path: String = Main.STORY_BOARD_PATH
	var k: String = CASES[_case] if _case < CASES.size() else ""
	var held := k == "held"
	p.set("_hp", 99999.0)
	match _step:
		0:
			if t > 2.0:
				_had = FileAccess.file_exists(path)
				_kept = FileAccess.get_file_as_bytes(path) if _had else PackedByteArray()
				_step = 1
		1:
			if _case >= CASES.size():
				if _had:
					FileAccess.open(path, FileAccess.WRITE).store_buffer(_kept)
				else:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
				Main._cheated = true
				current_scene.call("_begin_run")
				print("BOARD a new run: marked %s (should be false)" % str(Main._cheated))
				quit()
				return true
			Main._cheated = false
			if held:
				c.call("_show")
			if k != "":
				_type(c, ("godmode" if held else k) + " 1")
			_at = t
			_step = 2
		2:
			if t > _at + 0.3:
				if k != "":
					_type(c, ("godmode" if held else k) + " 0")
				if held:
					c.call("_close")
				_at = t
				_step = 3
		3:
			if t > _at + 0.3:
				FileAccess.open(path, FileAccess.WRITE).store_string("[]")
				current_scene.call("_record_score")
				var n: int = Main._load_leaderboard().size()
				var want := 0 if Main._level in Main.FIGHT_MAPS and k in ["noclip", "wallhacks", "godmode"] else 1
				print("BOARD level %d, %s: %d on the board (should be %d)%s" % [Main._level, k if k != "" else "none", n, want, "" if n == want else "  WRONG"])
				_case += 1
				_step = 1
	return false

func _end() -> bool:
	var m := current_scene
	var c := _console()
	if m == null or c == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _step == 0 and t > 2.0:
		for s: String in ["noclip 1", "wallhacks 1", "godmode 1", "debug 1"]:
			_type(c, s)
		_step = 1
		_at = t
	elif _step == 1 and t > _at + 0.5:
		print("END before: noclip %s, wallhacks %s, godmode %s, debug %s" % [Main._noclip, Main._wallhack, Main._godmode, Main._debug_menu])
		if OS.get_environment("END") == "quit":
			m.call("_return_to_menu")
		else:
			for i in 2:
				_key(KEY_K, true)
				_key(KEY_K, false)
		_step = 2
		_at = t
	elif _step == 2 and Main._level == -1 and m.get("_dbg_item") != null and m.get("_menu_loading") == null and t > _at + 1.0:
		print("END %s, on the title: noclip %s, wallhacks %s, godmode %s (should be false), debug %s, DEBUG MENU shown %s (should be true); the log's last: %s" % [
			OS.get_environment("END"), Main._noclip, Main._wallhack, Main._godmode, Main._debug_menu,
			(m.get("_dbg_item") as Control).is_visible_in_tree(), (c.get("_out") as Label).text.get_slice("\n", (c.get("_out") as Label).text.count("\n"))])
		quit()
		return true
	return false

func _process(_d: float) -> bool:
	if OS.get_environment("END") != "":
		return _end()
	if OS.get_environment("TITLE") != "":
		return _title() if current_scene != null and _console() != null else false
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	if _t0 == 0:
		_t0 = Time.get_ticks_msec()
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if OS.get_environment("BOARD") != "":
		return _board(p, _console(), t)
	if _step < 5:
		p.set("_hp", 99999.0)
	var c := _console()
	match _step:
		0:
			if t > 2.0:
				print("CON console present %s, paused %s" % [str(c != null), str(paused)])
				_key(KEY_QUOTELEFT, true)
				_step = 1
		1:
			_key(KEY_QUOTELEFT, false)
			print("CON after ~: open %s, paused %s, mouse %d" % [str(c.get("_open")), str(paused), Input.mouse_mode])
			_type(c, "help")
			_type(c, "noclip 1")
			_type(c, "wallhacks")
			_type(c, "jump 3")
			_type(c, "debug")
			print("CON log:\n" + str((c.get("_out") as Label).text))
			print("CON switches: noclip %s, wallhack %s" % [str(Main._noclip), str(Main._wallhack)])
			_key(KEY_QUOTELEFT, true)
			_step = 2
			_at = t
		2:
			_key(KEY_QUOTELEFT, false)
			if t > _at + 0.3:
				print("CON after ~ again: open %s, paused %s" % [str(c.get("_open")), str(paused)])
				_y0 = p.global_position.y
				Input.action_press("jump")
				Input.action_press("move_fwd")
				_at = t
				_step = 3
		3:
			if t > _at + 2.0:
				Input.action_release("jump")
				Input.action_release("move_fwd")
				print("CON noclip: rose %.1f m in 2 s with JUMP held (from y %.1f to %.1f)" % [p.global_position.y - _y0, _y0, p.global_position.y])
				_at = t
				_step = 4
		4:
			if t > _at + 1.0:
				print("CON noclip: a second after letting go, y %.1f (held, no fall)" % p.global_position.y)
				# wallhacks: a soldier the stone hides from your eye
				var eye: Vector3 = (p.get("_cam") as Node3D).global_position
				var space := (p as Node3D).get_world_3d().direct_space_state
				var tried := 0
				for b in get_nodes_in_group("bots"):
					if b.get("_dead") or b.get("is_gargoyle"):
						continue
					var at := (b as Node3D).global_position + Vector3(0.0, 1.2, 0.0)
					var q := PhysicsRayQueryParameters3D.create(eye, at)
					var ex: Array[RID] = [(p as CollisionObject3D).get_rid()]
					q.exclude = ex
					Main._wallhack = false
					var plain := space.intersect_ray(q)
					if plain.is_empty() or (plain.collider as Node).is_in_group("bots") or (plain.collider as Node).is_in_group("bot_part"):
						continue
					tried += 1
					Main._wallhack = true
					var q2 := PhysicsRayQueryParameters3D.create(eye, at)
					q2.exclude = ex
					var through := Main.shot_ray(space, q2)
					print("CON wallhack: soldier at (%.0f, %.0f, %.0f), %.0f m: without, the ray stops on %s; with, it finds %s" % [at.x, at.y, at.z, eye.distance_to(at),
						(plain.collider as Node).name, ("him" if not through.is_empty() and through.collider == b else (str(through.collider) if not through.is_empty() else "nothing"))])
					if tried >= 3:
						break
				Main._noclip = false
				Main._wallhack = false
				_at = t
				_step = 5
		5:
			var by := get_first_node_in_group("bots")
			var at := (p as Node3D).global_position + Vector3.UP
			for k: String in ["adrenaline", "panicroom", "panicroom_2"]:
				Main._upgrades[k] = true
			p.set("_hp", 100.0)
			_type(c, "godmode 1")
			p.call("take_damage", 500.0, at, by)
			print("CON godmode on, a blow of 500: health %.1f (should be 100.0), dying %s; felt: flash %s, ADRENALINE %d, PANIC ROOM's shield %s, its save spent %s (should be true, 1, true, false)" % [
				p.get("_hp"), str(p.get("_dying")), str(float(p.get("_dmg_t")) > 0.0), int(p.get("_adren_n")), str(float(p.get("_pr_t")) > 0.0), str(p.get("_pr_saved"))])
			p.set("_pr_t", 0.0)
			p.call("void_fall")
			print("CON godmode on, a fall: health %.1f (should be 100.0)" % p.get("_hp"))
			_type(c, "godmode")
			p.call("take_damage", 20.0, at, by)
			print("CON godmode flipped off (%s), a blow of 20: health %.1f (should be under 100)" % [str(Main._godmode), p.get("_hp")])
			var was: float = p.get("_hp")
			p.call("void_fall")
			print("CON godmode off, a fall: health %.1f (should be under %.1f)" % [p.get("_hp"), was])
			_type(c, "godmode 1")
			for i in 2:
				_key(KEY_K, true)
				_key(KEY_K, false)
			_at = t
			_step = 6
		6:
			if bool(p.get("_dying")) or t > _at + 1.0:
				print("CON godmode on, K twice: dying %s (should be true), and godmode now %s (should be false: the run is over)" % [str(p.get("_dying")), str(Main._godmode)])
				Main._godmode = false
				quit()
				return true
	return false
