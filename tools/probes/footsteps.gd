extends SceneTree
# Your footsteps, heard (headless): boots the Stronghold, then walks you for
# 3 s, sprints you for 3 s, crouch-walks you for 3 s (each from where you
# spawned, so no wall stops you) and jumps you once, counting the footfalls
# and landings played in each, the takes used, and how fast you went.
var _t0 := 0
var _p: CharacterBody3D
var _home := Transform3D.IDENTITY
var _seen := {}
var _ph := ""
var _count := {}
var _takes := {}
var _speed := {}
var _names := {}
const PHASES := [["walk", 8.0], ["sprint", 11.0], ["crouch", 14.0], ["jump", 17.0], ["end", 18.5]]
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 0); ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
	var Sfx: Script = load("res://scripts/sfx.gd")
	for n in ["pc_step0", "pc_step1", "pc_step2", "pc_step3", "pc_land", "pc_wet"]:
		_names[Sfx._stream(n)] = n
func _act(a: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = down
	Input.parse_input_event(e)
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as CharacterBody3D
		return false
	if t < 8.0:
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		_home = _p.global_transform
		return false
	var ph := ""
	for q: Array in PHASES:
		if t >= float(q[1]):
			ph = q[0]
	if ph != _ph:
		_ph = ph
		if ph == "end":
			for k in ["walk", "sprint", "crouch", "jump"]:
				print("FOOTSTEPS %-7s %s  takes %s  top speed %.1f" % [k, str(_count.get(k, {})), str(_takes.get(k, [])), float(_speed.get(k, 0.0))])
			quit()
			return true
		if ph != "jump":
			_p.global_transform = _home
			_p.velocity = Vector3.ZERO
		_act("move_fwd", ph != "jump")
		_act("sprint", ph == "sprint")
		_act("crouch", ph == "crouch")
		_act("jump", ph == "jump")
	elif ph == "jump":
		_act("jump", false)
	_speed[ph] = maxf(float(_speed.get(ph, 0.0)), Vector2(_p.velocity.x, _p.velocity.z).length())
	for c in current_scene.get_children():
		if c is AudioStreamPlayer and not _seen.has(c.get_instance_id()):
			_seen[c.get_instance_id()] = true
			var n: String = _names.get((c as AudioStreamPlayer).stream, "")
			if n != "":
				if not _count.has(ph):
					_count[ph] = {}
					_takes[ph] = []
				var kind := "land" if n == "pc_land" else ("wet" if n == "pc_wet" else "step")
				_count[ph][kind] = int(_count[ph].get(kind, 0)) + 1
				if kind == "step":
					_takes[ph].append(int(n.substr(7)))
	return false
