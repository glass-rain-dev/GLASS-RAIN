extends SceneTree
# PANIC ROOM's charges (headless, with --fixed-fps 60; LVL default 8, the
# garrison cleared): at each tier, killing blows, each as the last shield goes
# down, till one kills (GODMODE is never on; the last is only told, not dealt):
# the health and charges after each; then the seconds each spent charge takes to
# come back; then damage under a killing blow: when the shield goes up and what
# is given back; and last a medkit's worth.
const Main = preload("res://scripts/main.gd")
var _tier := 1
var _st := 0
var _t := 0.0
var _was := 0
var _line := ""

func _init() -> void:
	var l := OS.get_environment("LVL")
	Main._level = int(l) if l != "" else 8
	Main._stage = 3
	Main._dbg_boss = "none"
	Main._debug_run = true
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m

func _physics_process(d: float) -> bool:
	var p := get_first_node_in_group("player") as CharacterBody3D
	if p == null or Engine.get_physics_frames() < 120:
		return false
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	_t += d
	match _st:
		0:
			for k in ["panicroom", "panicroom_2", "panicroom_3"].slice(0, _tier):
				Main._upgrades[k] = true
			p.set("_pr_spent", 0)
			p.set("_pr_cd", 0.0)
			_line = "TIER %d  killing blows:" % _tier
			_st = 1
			_t = 0.0
		1:
			if float(p.get("_pr_t")) <= 0.0:
				if int(p.get("_pr_spent")) >= _tier:
					print(_line + "  then nothing is left")
					_line = "        back after"
					_was = _tier
					_st = 2
				else:
					p.set("_hp", 60.0)
					p.call("take_damage", 5000.0, p.global_position)
					_line += "  %.0f HP, %d spent (shield %.1f s);" % [p.get("_hp"), p.get("_pr_spent"), p.get("_pr_t")]
		2:
			var n := int(p.get("_pr_spent"))
			if n < _was:
				_line += "  %.1f s" % _t
				_was = n
				if n == 0:
					print(_line + " (from the first blow)")
					p.set("_hp", 160.0)
					_st = 3
					_t = 0.0
		3:
			for i in 3:
				if float(p.get("_pr_t")) <= 0.0:
					p.call("take_damage", 25.0, p.global_position)
			print("        three of 25 at 160 HP: %.1f HP, shield %.1f s, %d spent" % [p.get("_hp"), p.get("_pr_t"), p.get("_pr_spent")])
			p.set("_pr_t", 0.0)
			_tier += 1
			_st = 0 if _tier <= 3 else 4
		4:
			p.set("_medkits", 2)
			p.set("_hp", 40.0)
			var e := InputEventAction.new()
			e.action = "heal"
			e.pressed = true
			Input.parse_input_event(e)
			_st = 5
			_t = 0.0
		5:
			if _t > 0.2:
				print("a medkit at 40 HP: %.0f HP of %.0f" % [p.get("_hp"), p.get("_hp_max")])
				return true
	return false
