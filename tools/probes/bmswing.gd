extends SceneTree
# The swat, many times in one boot (headless, with --fixed-fps 60, so on the
# game's own clock): N (default 24) full charges at you in the open (LVL default
# 4), MELEE pressed through the real key as he comes within DIST m (default 9)
# of you, or with DIST=0 a tenth to a third of a second after his flurry
# begins. How many stunned him.
const Main = preload("res://scripts/main.gd")
var _b: Node3D
var _n := 0
var _t := 0.0
var _wait := 0.0
var _st := 0
var _won := 0
var _reached := 0
var _dist := 9.0
var _trials := 24
var _down := false

func _init() -> void:
	var e := OS.get_environment("LVL")
	Main._level = int(e) if e != "" else 4
	Main._stage = 4
	Main._dbg_boss = "badman"
	Main._debug_run = true
	if OS.get_environment("DIST") != "":
		_dist = float(OS.get_environment("DIST"))
	if OS.get_environment("N") != "":
		_trials = int(OS.get_environment("N"))
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m

func _key(on: bool) -> void:
	var a := InputEventAction.new()
	a.action = "melee"
	a.pressed = on
	Input.parse_input_event(a)

func _physics_process(d: float) -> bool:
	_t += d
	var p := get_first_node_in_group("player") as CharacterBody3D
	if p == null or bool(current_scene.get("_nav_baking")) or NavigationServer3D.map_get_iteration_id(p.get_world_3d().navigation_map) < 1:
		_t = 0.0
		return false
	p.set("_hp", 9999.0)
	if _b == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_boss") == true:
				_b = b
		return false
	for b in get_nodes_in_group("bots"):
		if b != _b:
			b.queue_free()
	_b.set("_hp", _b.get("MAX_HP"))
	if _down:
		_key(false)
		_down = false
	var gap := Vector2(_b.global_position.x - p.global_position.x, _b.global_position.z - p.global_position.z).length()
	var st := str(_b.get("_state"))
	if _st > 0:
		p.call("force_look", _b.global_position + Vector3(0.0, 1.6, 0.0))
	if Engine.get_physics_frames() % 600 == 0:
		print("  tick %d: %s, step %d, %.1f m off" % [Engine.get_physics_frames(), st, _st, gap])
	match _st:
		0:
			if _t > 4.0 and st == "hiding":
				var to := NavigationServer3D.map_get_closest_point(p.get_world_3d().navigation_map, p.global_position + Vector3(0, 0, -24).rotated(Vector3.UP, TAU * float(_n) / float(_trials)))
				_b.global_position = to
				_b.call("_begin_charge")
				_st = 1
				_t = 0.0
				_wait = 0.1 + 0.2 * float(_n % 5) / 4.0
		1:
			var go := st == "charging" and gap < _dist
			if _dist <= 0.0 and st == "flurry":
				_wait -= d
				go = _wait <= 0.0
			if go:
				_key(true)
				_down = true
				_reached += 1
				_st = 2
				_t = 0.0
			elif _t > 5.0:
				_st = 3
		2:
			if st == "stunned":
				_won += 1
				_st = 3
			elif _t > 0.7:
				_st = 3
		3:
			if st == "stunned" or st == "hiding":
				_b.set("_stun_t", 0.0)
			if st == "hiding":
				_n += 1
				if _n % 6 == 0:
					print("  %d done, %d swung, %d stunned" % [_n, _reached, _won])
				_st = 0
				_t = 2.5
				if _n >= _trials:
					print("SWING at %s: %d swings, %d stunned him" % [str(_dist) + " m" if _dist > 0.0 else "the flurry", _reached, _won])
					return true
	return false
