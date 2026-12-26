extends SceneTree
# The quiet HUD (main.gd _status_tick, player.gd _update_status), windowed: the
# count, the wave and the perks up as a map begins, faded, back with the real TAB
# held along with the guns, then the garrison cleared. Prints how far up they are
# each quarter second, and pictures out/tab_<LVL>_start, _faded, _tab, _clear.png.
# HOLD=rifle the gun in your hands.
# LVL default 8 (3 the shop: nothing fades), STG, BOSS=badman (a boss's wave: no
# count, TAB or not), POD=1 come in by pod (when the count and the rest go),
# MARKS=1 (headless will do) the count itself run down from 57 a man every 0.2 s, up by one and
# down again about each ten, then up to 24 and down: every flash as it starts, and how long it was.
# LOW=1 men killed down to 6 and then the sixth: the count's one flash (a line every
# third frame, out/tab_<LVL>_low.png; use a STG with no reserve, 2), UPG=key,..., GUNS=rifle,shotgun, OUT=name for the pictures.
var _t0 := -1
var _step := 0
var _last := -1.0
var _done := 0.0
var _shots := 0
var _tag := ""
var _ms: Script
var _lit := false
var _lit_at := 0.0
var _counts: Array[int] = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	for from: int in [57, 24]:
		for n in range(from, 1, -1):
			_counts.append_array([n, n + 1, n] if from == 57 and n % 10 < 2 else [n])
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(_env("LVL", "8")))
	_ms.set("_stage", int(_env("STG", "6")))
	_ms.set("_dbg_boss", _env("BOSS", "none"))
	_ms.set("_debug_run", true)
	var own := {"pistol": true}
	for g in _env("GUNS", "rifle,shotgun").split(","):
		own[g] = true
	_ms.set("_owned", own)
	for k in _env("UPG", "strider,strider_2,firerate,firerate_2,firerate_3,medic,aegis,triplejump,berserker,wu_rifle_pierce,wu_rifle_tungsten,wu_shotgun_scatter,wu_c4_demo").split(",", false):
		(_ms.get("_upgrades") as Dictionary)[k] = true
	_ms.set("_saved_weapon", _env("HOLD", "pistol"))
	_tag = _env("OUT", "tab_%s" % _env("LVL", "8"))
	_ms.set("_pod_arriving", _env("POD", "") == "1")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m

func _key(down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_TAB
	e.pressed = down
	Input.parse_input_event(e)

# Men killed until n are left.
func _down_to(n: int) -> void:
	for b in get_nodes_in_group("bots"):
		if int(current_scene.get("_bots_alive")) <= n:
			return
		if not bool(b.get("_dead")):
			b.call("take_damage", 99999.0, (b as Node3D).global_position)

func _shot(name: String) -> void:
	get_root().get_texture().get_image().save_png("res://tools/probes/out/%s_%s.png" % [_tag, name])

func _process(_d: float) -> bool:
	var p := get_first_node_in_group("player")
	if p == null or current_scene.get("_perk_list") == null and p.get("_perk_list") == null:
		return false
	if _t0 < 0:
		_t0 = Time.get_ticks_msec()
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	p.set("_hp", 9999.0)
	if s - _last >= 0.25:
		_last = s
		var box: Control = current_scene.get("_count_box")
		print("TAB %.2f s: held %s, up %.2f, TAB's %.2f, the count %s, perks at %.2f" % [s, str(_ms.call("enemies_held")), float(_ms.get("_status_k")), float(_ms.get("_tab_k")),
			"none" if box == null else "%.2f%s '%s'" % [box.modulate.a, "" if (current_scene.get("_enemy_caption") as Control).visible else " (hidden)", (current_scene.get("_enemy_caption") as Label).text], (p.get("_perk_list") as Control).modulate.a])
	if _env("MARKS", "") == "1":
		var box: Control = current_scene.get("_count_box")
		if s < 4.2:
			return false
		var lit := box.modulate.a > 0.5
		if lit != _lit:
			_lit = lit
			print("MARK %d left: %s" % [int(current_scene.get("_bots_alive")), "lit" if lit else "out, %.2f s" % (s - _lit_at)])
			_lit_at = s
		if s - _done > 0.2:
			_done = s
			if _step >= _counts.size():
				quit(); return true
			current_scene.set("_bots_alive", _counts[_step])
			current_scene.call("_update_enemy_label")
			_step += 1
		return false
	if _env("LOW", "") == "1" and s > 4.2:
		var box: Control = current_scene.get("_count_box")
		if _step < 10:
			_down_to(6); _step = 10; _done = s
		elif _step == 10 and s > _done + 1.0:
			print("LOW %d left: the count at %.2f" % [int(current_scene.get("_bots_alive")), box.modulate.a])
			_down_to(5); _step = 11; _done = s
		elif _step == 11:
			if Engine.get_process_frames() % 3 == 0:
				print("LOW %.2f s after, %d left: the count '%s' at %.2f, %s" % [s - _done, int(current_scene.get("_bots_alive")), (current_scene.get("_enemy_label") as Label).text, box.modulate.a, box.modulate.to_html(false)])
			if _shots == 0 and s > _done + 0.1 and box.modulate.a > 0.85:
				_shot("low"); _shots = 1
			if s > _done + 3.2:
				quit(); return true
		return false
	match _step:
		0:
			if s > 1.4:
				_shot("start"); _step = 1
		1:
			if s > 4.6:
				_shot("faded"); _key(true); _step = 2
		2:
			if s > 5.2:
				_shot("tab"); _key(false); _step = 3
		3:
			if s > 6.2:
				if _env("LVL", "8") == "3" or _env("BOSS", "none") != "none":
					quit(); return true
				for b in get_nodes_in_group("bots"):       # (and whoever comes in after them)
					if not bool(b.get("_dead")):
						b.call("take_damage", 99999.0, (b as Node3D).global_position)
				if bool(current_scene.get("_pacified")):
					_done = s
					_step = 4
		4:
			if s > _done + 2.0 and _shots == 0:
				_shot("clear"); _shots = 1
			if s > _done + 7.0:
				_shot("clear2"); quit(); return true
	return false
