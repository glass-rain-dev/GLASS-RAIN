extends SceneTree
# The Bad Man's close-range charge (headless; env DIST): set him down waiting
# DIST m in front of you (Homestead, wave 5) and see whether he comes for you
# within 1.5 s (badman.gd TRIGGER_RANGE, 5 m). WALL=1 stands a wall between you
# first (since 2026-11-29 he charges only with nothing but men between); MEN=1
# stands two soldiers between you instead (they must not stop him).
var _t0 := 0
var _m: Node
var _b: Node3D
var _step := 0
var _mark := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 9999.0)
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	var st := str(_b.get("_state"))
	match _step:
		0:
			if t > 9.0 and st == "hiding":
				for n in get_nodes_in_group("bots"):
					if n != _b:
						(n as Node).queue_free()
				p.set_process_input(false)
				var f := -p.global_basis.z
				f.y = 0.0
				_b.global_position = p.global_position + f.normalized() * float(OS.get_environment("DIST"))
				var mid := p.global_position + f.normalized() * float(OS.get_environment("DIST")) * 0.5
				if OS.get_environment("WALL") == "1":
					var wall := StaticBody3D.new()
					var cs := CollisionShape3D.new()
					var bs := BoxShape3D.new()
					bs.size = Vector3(6.0, 4.0, 0.4)
					cs.shape = bs
					wall.add_child(cs)
					_m.add_child(wall)
					wall.global_transform = Transform3D(Basis.looking_at(f.normalized()), mid + Vector3(0.0, 2.0, 0.0))
				if OS.get_environment("MEN") == "1":
					for s in [-0.4, 0.4]:
						_m.call("_spawn_bot", mid + f.normalized().cross(Vector3.UP) * s + Vector3(0.0, 0.2, 0.0), false)
				_mark = t
				_step = 1
		1:
			if st != "hiding" or t - _mark > 1.5:
				print("BMNEAR set down %s m off: after %.2f s he is %s" % [OS.get_environment("DIST"), t - _mark, st])
				quit()
	return false
