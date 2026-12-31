extends SceneTree
# PANIC ROOM's charge (headless, with --fixed-fps 60; LVL default 8, the
# garrison cleared): at each tier, a killing blow, what it leaves, how long the
# shield stands and whether the charge is still out as it goes down (the next
# killing blow would kill: it is told, not dealt); the seconds till it is back;
# then damage under a killing blow: when the shield goes up and what is given
# back; and last a medkit's worth.
const Main = preload("res://scripts/main.gd")
var _tier := 1
var _st := 0
var _t := 0.0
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
			p.set("_pr_cd", 0.0)
			p.set("_hp", 60.0)
			p.call("take_damage", 5000.0, p.global_position)
			_line = "TIER %d  a killing blow: %.0f HP left" % [_tier, p.get("_hp")]
			_st = 1
			_t = 0.0
		1:
			if float(p.get("_pr_t")) <= 0.0:
				_line += ", the shield %.2f s, then %s" % [_t, "nothing till it is back" if float(p.get("_pr_cd")) > 0.0 else "WRONG: charged again"]
				_st = 2
		2:
			if float(p.get("_pr_cd")) <= 0.0:
				print(_line + ", back %.1f s after the blow" % _t)
				p.set("_hp", 160.0)
				_st = 3
				_t = 0.0
		3:
			for i in 3:
				if float(p.get("_pr_t")) <= 0.0:
					p.call("take_damage", 25.0, p.global_position)
			print("        three of 25 at 160 HP: %.1f HP, shield %.2f s" % [p.get("_hp"), p.get("_pr_t")])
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
			if _t > 0.6:                      # (the injection: the health comes 0.2 s in)
				print("a medkit at 40 HP: %.0f HP of %.0f" % [p.get("_hp"), p.get("_hp_max")])
				return true
	return false
