extends SceneTree
# RUN HISTORY (runstats.gd) end to end (LVL default 8, STAGE default 3): a story
# run begun and its map loaded, the garrison held, then by hand: rounds of yours
# into a man (rifle) and a brute (shotgun, then a burn), the man killed, blows on
# you from a rifleman, a blast (main artillery_impact), a mine, a fall into the
# void, a medkit picked up and used through the real key, the wave cleared and
# the run ended (END=died, quit or won; default died). Prints the record as the
# history file keeps it. Written to user://runs_probe.json, never the player's
# (each run of the probe adds one, so run it twice to see a list). PANEL=1,
# windowed (--resolution 1280x720 --audio-driver Dummy), photographs the title's
# RUN HISTORY panel over that file, out/runstats_panel.png.
const OUT := "res://tools/probes/out/"
var _ms: Script
var _rs: Script
var _m: Node
var _t0 := -1
var _step := 0
var _man: Node3D = null
var _brute: Node3D = null
var _pl: Node3D = null
var _shot_at := -1.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_rs = load("res://scripts/runstats.gd")
	_rs.set("path", "user://runs_probe.json")
	_ms.set("_level", int(_env("LVL", "8")))
	_ms.set("_stage", int(_env("STAGE", "3")))
	_ms.set("_story", true)
	_rs.call("begin", false)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _hit(who: Node3D, src: String, amount: float) -> void:
	_ms.set("_src", src)
	who.call("take_damage", amount, who.global_position + Vector3(0.0, 1.0, 0.0))
	_ms.set("_src", "")

func _key(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	Input.parse_input_event(e)

func _process(_d: float) -> bool:
	_pl = get_first_node_in_group("player") as Node3D
	if _pl == null:
		return false
	_m.call("hold_enemies", 5000)
	if _t0 < 0:
		for b in get_nodes_in_group("bots"):
			if not b.has_method("stat_name") or b.get("_dead") == true or b.get("is_gargoyle") == true:
				continue
			if _man == null and str(b.call("stat_name")) == "RIFLEMAN":
				_man = b
			elif _brute == null and b.get("is_brute") == true:
				_brute = b
		if _man == null:
			return false
		_t0 = Time.get_ticks_msec()
		print("RUN live %s, wave %d on %s; a %s and a %s" % [str(_rs.call("live")), int(_rs.get("run")["wave"]), str(_rs.get("run")["map"]),
			_man.call("stat_name"), _brute.call("stat_name") if _brute != null else "(no brute)"])
	var t := _s()
	if _step == 0 and t > 0.5:
		_hit(_man, "rifle", 40.0)
		if _brute != null:
			_hit(_brute, "shotgun", 120.0)
			_brute.set("_burn_t", 2.0)          # (DRAGON'S BREATH's burn: four ticks)
		_step = 1
	elif _step == 1 and t > 1.0:
		_hit(_man, "rifle", 10000.0)            # (the kill)
		_pl.call("take_damage", 20.0, _pl.global_position, _brute if _brute != null else null)
		_step = 2
	elif _step == 2 and t > 1.5:
		_m.call("artillery_impact", _pl.global_position + Vector3(1.5, 0.0, 0.0), 1.0, 5.2)
		_ms.set("_hurt_by", "MINE")
		_pl.call("take_damage", 25.0, _pl.global_position)
		_ms.set("_hurt_by", "")
		_pl.call("void_fall")
		_pl.call("add_medkit")
		_step = 3
	elif _step == 3 and t > 2.0:
		_key("heal", true)
		_step = 4
	elif _step == 4:
		_key("heal", false)
		_step = 5
	elif _step == 5 and t > 3.0:
		_m.call("_level_complete")
		_step = 6
	elif _step == 6 and t > 3.5:
		_m.call("_stat_end", _env("END", "died"))
		var all: Array = _rs.call("load_all")
		print(JSON.stringify(all[0], "  "))
		print("RUNS in the probe's file: %d" % all.size())
		if _env("PANEL", "") == "":
			quit()
			return true
		var layer := CanvasLayer.new()
		layer.layer = 120
		var dim := ColorRect.new()
		Build_bg(dim)
		layer.add_child(dim)
		var p: Control = _rs.call("panel")
		p.visible = true
		layer.add_child(p)
		_m.add_child(layer)
		_shot_at = t + 1.0
		_step = 7
	elif _step == 7 and t > _shot_at:
		var img := get_root().get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(OUT + "runstats_panel.png"))
		print("SHOT out/runstats_panel.png")
		quit()
	return false

func Build_bg(r: ColorRect) -> void:
	r.color = Color(0.05, 0.06, 0.08, 1.0)
	r.anchor_right = 1.0
	r.anchor_bottom = 1.0
