extends SceneTree
# Low things underfoot (headless, with --fixed-fps 60): you sprint on the real
# keys over the Stronghold's blown-in gate leaves (LVL=0), from four sides, then
# over boxes of every height from 4 cm to 60 set down on the same ground. Each
# line: how far you got, your slowest tick once up to speed, how high you rose.
# STUCK is a run that lost more than half its pace. Anything under 0.55 (player.gd
# STEP_HEIGHT) must not stop you (2026-12-30: 12 to 17 cm did).
var _m: Node
var _p: CharacterBody3D
var _runs: Array = []
var _i := -1
var _t := 0
var _box: StaticBody3D
var _low := 99.0
var _top := -99.0
var _from := Vector3.ZERO
var _bad := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 0)
	ms.set("_stage", 0)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	for g: Array in [["leaf A", Vector3(-2.4, 0.0, 83.4)], ["leaf B", Vector3(4.4, 0.0, 81.4)]]:
		for a: float in ([0.0, 60.0, 130.0, 180.0, 250.0] if g[0] == "leaf A" else [60.0, 90.0, 130.0, 250.0, 270.0]):      # (sandbags stand north of B)
			_runs.append([g[0], g[1], a, 0.0])
	for h: float in [0.04, 0.08, 0.10, 0.12, 0.13, 0.14, 0.15, 0.16, 0.17, 0.18, 0.20, 0.25, 0.35, 0.5]:
		_runs.append(["box", Vector3(0.0, 0.0, 78.0), 90.0, h])
	_go()

func _key(a: String, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)

func _go() -> void:
	while _p == null:
		await physics_frame
		_p = get_first_node_in_group("player")
	for i in 90:
		await physics_frame
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	for r: Array in _runs:
		var way := Vector3(sin(deg_to_rad(r[2])), 0.0, cos(deg_to_rad(r[2])))
		if float(r[3]) > 0.0:
			_box = StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = Vector3(1.5, float(r[3]), 6.0)
			cs.shape = s
			_box.add_child(cs)
			_m.add_child(_box)
			_box.global_position = (r[1] as Vector3) + Vector3(0.0, float(r[3]) * 0.5, 0.0)
		_p.global_position = (r[1] as Vector3) - way * 5.5 + Vector3(0.0, 0.1, 0.0)
		_p.velocity = Vector3.ZERO
		_p.rotation.y = atan2(-way.x, -way.z)
		for i in 20:
			await physics_frame
		_from = _p.global_position
		_key("move_fwd", true)
		_key("sprint", true)
		var low := 99.0
		var top := -9.0
		var where := 0.0
		for i in 42:
			var was := _p.global_position
			await physics_frame
			var v := Vector2(_p.global_position.x - was.x, _p.global_position.z - was.z).length() * 60.0
			if i > 14 and v < low:
				low = v
				where = (_p.global_position - _from).dot(way)
			top = maxf(top, _p.global_position.y - _from.y)
		_key("move_fwd", false)
		_key("sprint", false)
		var stuck := low < 9.0
		_bad += int(stuck)
		print("%-7s %4d deg  h %.2f  went %.1f m  slowest %.1f m/s at %.1f m  up %.2f%s" % [r[0], int(r[2]), r[3], (_p.global_position - _from).dot(way), low, where, top, "   STUCK" if stuck else ""])
		if _box != null:
			_box.free()
			_box = null
		for i in 10:
			await physics_frame
	print("STUCK %d of %d" % [_bad, _runs.size()])
	quit()
