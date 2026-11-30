extends SceneTree
# STORY MODE, checked (env TEST):
#   trade    the shop in the story with SMG + rifle carried, their mods, and six
#            perks: what's on the racks, the slot line, a third gun offered while
#            the pistol is out (refused) and then with the SMG out (traded)
#   victory  wave 25 of the story on the Crucible: its boss comes on AUTO, it
#            falls, the story ends, and the menu comes back
#   menu     the menu (windowed: a picture)
#   board    the board order on made-up entries
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _ms: Script
var _p: Node3D
var _test := "trade"
var _phase := 0
var _mark := 0.0
var _fake := {}

func _init() -> void:
	_test = OS.get_environment("TEST") if OS.get_environment("TEST") != "" else "trade"
	_ms = load("res://scripts/main.gd")
	match _test:
		"trade":
			_ms.set("_level", 3)
			_ms.set("_stage", 3)
			_ms.set("_story", true)
			_ms.set("_intro_shop", false)
			_ms.set("_debug_run", true)
			_ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": false, "lmg": false, "launcher": false})
			_ms.set("_upgrades", {"wu_smg_momentum": true, "wu_smg_dual": true, "wu_rifle_pierce": true, "wu_pistol_bore": true,
				"firerate": true, "reload": true, "triplejump": true, "strider": true, "fuse": true, "aegis": true})
			_ms.set("_saved_weapon", "pistol")
		"victory":
			_ms.set("_level", 5)
			_ms.set("_stage", 24)
			_ms.set("_story", true)
			_ms.set("_dbg_boss", "auto")
			_ms.set("_debug_run", true)
			_ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": false, "lmg": false, "launcher": false})
			_ms.set("_upgrades", {})
			_ms.set("_saved_weapon", "rifle")
		"menu":
			_ms.set("_level", -1)
		"board":
			var e := [{"stage": 12, "won": false, "time": 900}, {"stage": 25, "won": true, "time": 2400},
				{"stage": 25, "won": true, "time": 1800}, {"stage": 19, "won": false, "time": 1500}]
			e.sort_custom(func(a, b): return _ms.call("_board_before", a, b))
			print("STORY board order: ", e)
			var n := [{"stage": 4}, {"stage": 31}, {"stage": 9}]
			n.sort_custom(func(a, b): return _ms.call("_board_before", a, b))
			print("ENDLESS board order: ", n)
			print("clock: %s / %s" % [_ms.call("clock_text", 1834.6), _ms.call("clock_text", 3725.0)])
			quit()
			return
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _shoot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		get_root().get_texture().get_image().save_png(OUT + "story_%s.png" % name)

func _state() -> String:
	var ups: Array = (_ms.get("_upgrades") as Dictionary).keys()
	var owned := []
	for k in _ms.get("_owned"):
		if _ms.get("_owned")[k]:
			owned.append(k)
	return "owned %s · mods/perks %s · in hand %s · rack %s" % [owned, ups, _m.call("_held_gun"), _p.get("_weapon_keys")]

func _process(_d: float) -> bool:
	if _test == "menu":
		if _s() > 6.0:
			_shoot("menu")
			quit()
			return true
		return false
	if _p == null or not is_instance_valid(_p):
		_p = get_first_node_in_group("player") as Node3D
		if _test != "victory" or _phase < 2:
			return false
	match _test:
		"trade":
			match _phase:
				0:
					if _s() > 4.0:
						var kinds := []
						for ped in _m.get("_pedestals"):
							kinds.append("%s:%s" % [ped["kind"], ped["key"]])
						print("STORY shop racks with 6 perks held: ", kinds)
						print("STORY shop line: '%s'" % (_m.get("_shop_notes") as Label).text)
						_fake = {"pos": _p.global_position, "kind": "weapon", "key": "lmg", "name": "LMG", "tag": Label3D.new()}
						(_m.get("_pedestals") as Array).append(_fake)
						_mark = _s()
						_phase = 1
				1:
					if _s() - _mark > 0.3:
						print("STORY prompt, pistol out: '%s'" % _m.get("_shop_prompt").text)
						_shoot("prompt_pistol")
						_m.call("_try_buy", _fake)
						print("STORY took it with the pistol out: flashed '%s', picked %s; %s" % [_m.get("_prompt_flash_msg"), _ms.get("_shop_picked"), _state()])
						_p.call("_set_weapon_key", "smg")
						_mark = _s()
						_phase = 2
				2:
					if _s() - _mark > 1.5:
						print("STORY prompt, SMG out: '%s'" % _m.get("_shop_prompt").text)
						_shoot("prompt_smg")
						_m.call("_try_buy", _fake)
						print("STORY took it with the SMG out: picked %s; %s" % [_ms.get("_shop_picked"), _state()])
						print("STORY shop line after: '%s'" % (_m.get("_shop_notes") as Label).text)
						_mark = _s()
						_phase = 3
				3:
					if _s() - _mark > 1.0:
						print("STORY a second later: %s" % _state())
						_shoot("traded")
						quit()
						return true
		"victory":
			match _phase:
				0:
					if _s() > 6.0:
						var boss: Node = null
						for c in _m.get_children():
							if c is CharacterBody3D and c.get_script() != null and str(c.get_script().resource_path).get_file() in ["behemoth.gd", "badman.gd", "wynard.gd"]:
								boss = c
						print("STORY wave 25: boss stage %s, boss %s, HUD wave '%s'" % [_m.call("_is_boss_stage"), boss.get_script().resource_path.get_file() if boss != null else "NONE", (_m.get("_score_label") as Label).text])
						_m.call("on_boss_killed")
						_mark = _s()
						_phase = 1
				1:
					if _s() - _mark > 4.5:
						_shoot("complete")
						print("STORY after the kill: ending %s, enemies held %s, run time %.1f s" % [_m.get("_ending"), _ms.call("enemies_held"), _ms.get("_run_time")])
						_phase = 2
				2:
					if int(_ms.get("_level")) == -1:
						print("STORY back to the menu %.1f s after the kill" % (_s() - _mark))
						quit()
						return true
					if _s() - _mark > 20.0:
						print("STORY still not at the menu after 20 s (level %d)" % int(_ms.get("_level")))
						quit()
						return true
	return false
