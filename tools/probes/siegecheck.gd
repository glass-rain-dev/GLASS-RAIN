extends SceneTree
# THE EMPLACEMENT's gun, put through it. Boots level 16 (STG default 8, its
# garrison kept; TYPHOON=1), holds you at each of AT=x,y,z;... in turn (default
# in the open beside it, in a trench, at the fence) and sets its horn off: each
# tenth of a second round the shot its state, whether you are told to take
# cover, and after it what you took, how fast it threw you, and how many men
# were caught, killed. Then DRILL=1 (default) watches the loading to its end.
# SHOTS=s,... (windowed, --resolution 1280x720 --audio-driver Dummy) photographs
# it s seconds after the horn from CAM=x,y,z:tx,ty,tz (default your eye at the
# last AT, on the gun) to out/siege_<s>.png; BARE=1 without the garrison.
const OUT := "res://tools/probes/out/"
var _m: Node
var _g: Node
var _pl: Node3D
var _t := 0.0
var _at: Array = []
var _i := -1
var _c := 0.0                  # since the horn
var _hp := 0.0
var _told := 0.0
var _men := {}
var _shot := false
var _shots: Array = []
var _cam: Camera3D
var _v := Vector3.ZERO
func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _v3(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 16)
	ms.set("_stage", int(_env("STG", "8")))
	for s in _env("AT", "12,1,20;-25,-1.8,-6;0,1,37").split(";"):
		_at.append(_v3(s))
	if _env("SHOTS", "") != "":
		for s in _env("SHOTS", "").split(","):
			_shots.append(float(s))
	_m = load("res://main.tscn").instantiate()
	root.add_child(_m)
	current_scene = _m
func _next() -> void:
	_i += 1
	_c = 0.0
	_shot = false
	_told = 0.0
	_pl.global_position = _at[_i]
	_pl.set("velocity", Vector3.ZERO)
	_pl.set("_hp", 9000.0)
	_men.clear()
	for b in get_nodes_in_group("bots"):
		if b.get("_hp") != null and not bool(b.get("_dead")):
			_men[b] = float(b.get("_hp"))
	_g.set("_load_t", -1.0)
	_g.set("_back", 0.0)
	_g.call("warn", 5.0)
	print("SIEGE you at %s, %d men: the horn" % [str(_at[_i]), _men.size()])
func _physics_process(d: float) -> bool:
	_t += d
	if _t < 4.0:
		return false
	if _g == null:
		_g = _m.get("_em_gun")
		_pl = get_first_node_in_group("player")
		if _env("BARE", "") != "":
			for b in get_nodes_in_group("bots"):
				b.free()
		if _env("CAM", "") != "":
			var c := _env("CAM", "").split(":")
			_cam = Camera3D.new()
			_m.add_child(_cam)
			_cam.look_at_from_position(_v3(c[0]), _v3(c[1]))
			_cam.fov = 64.0
			_cam.current = true
		_next()
		return false
	_c += d
	if float(_pl.get("_cover_hold")) > 0.0:
		_told += d
	if not _shot and float(_g.get("_back")) > 0.0:
		_shot = true
		_v = _pl.get("velocity")
		var hurt := 0
		var killed := 0
		for b in _men:
			if not is_instance_valid(b) or bool(b.get("_dead")):
				killed += 1
			elif float(b.get("_hp")) < float(_men[b]) - 1.0:
				hurt += 1
		print("SIEGE fired %.2f s after the horn; told to take cover %.1f s of it; it took %.0f off you, thrown at %.1f m/s; men hurt %d, killed %d" % [_c, _told, 9000.0 - float(_pl.get("_hp")), _v.length(), hurt, killed])
	if not _shot:
		_pl.set("_hp", 9000.0)
		if _cam == null:
			_pl.global_position = Vector3(_at[_i].x, _pl.global_position.y, _at[_i].z)
	if _i == _at.size() - 1 and not _shots.is_empty() and _c >= float(_shots[0]):
		var s: float = _shots.pop_front()
		root.get_texture().get_image().save_png(OUT + "siege_%s.png" % str(s))
		print("SIEGE shot %s" % str(s))
	if _c > 7.0 and _i < _at.size() - 1:
		_next()
	elif _i == _at.size() - 1 and _c > 7.0 and _shots.is_empty() and (_env("DRILL", "1") == "0" or float(_g.get("_load_t")) < 0.0):
		print("SIEGE loaded again %.1f s after the horn; next round in %.0f s" % [_c, float(_g.get("_t"))])
		quit()
	return false
