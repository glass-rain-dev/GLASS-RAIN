extends SceneTree
# A reserve's drop shell photographed coming in and opening (windowed:
# --resolution 1280x720, --audio-driver Dummy). Boots LVL (default 8, the
# Shoreline's open ground), clears the garrison, asks main for a site as a
# reserve would (_open_pod_sites), fires one shell of six riflemen at it, and
# photographs it from CAMR=distance,height,turn off its gap (the side the men
# come out; default 16,4,0.6 radians round) or CAM=x,y,z off where it went in, at each of SHOTS (name@seconds after it is fired; default fly, down,
# vent, swing, open, out, empty) to out/shell_<name>.png. STORM=n the storm.
const DropShell = preload("res://scripts/dropshell.gd")
var _m: Node
var _t0 := 0
var _fired := -1.0
var _shell: Node3D
var _cam: Camera3D
var _shots: Array = []
var _pending := ""
var _wait := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	if OS.get_environment("STORM") != "":
		ms.set("_storm", int(OS.get_environment("STORM")))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	var spec := OS.get_environment("SHOTS") if OS.get_environment("SHOTS") != "" else "fly@2.7,down@3.6,vent@4.6,swing@5.62,open@6.2,out@7.4,empty@11.0"
	for s in spec.split(","):
		var kv := s.split("@")
		_shots.append([kv[0], float(kv[1])])

func _process(_d: float) -> bool:
	var now := float(Time.get_ticks_msec() - _t0) / 1000.0
	var pl := get_first_node_in_group("player") as Node3D
	if _fired < 0.0:
		if now < 6.0 or pl == null or NavigationServer3D.map_get_iteration_id(get_root().get_world_3d().navigation_map) == 0:
			return false
		pl.set("_hp", 99999.0)
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		for c in get_root().find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		var pools: Dictionary = _m.get("_pools")
		var ground := []
		for k: String in _m.get("MUSTER_GROUND"):
			ground.append_array(pools.get(k, []))
		ground.append_array(pools.get("field", []))
		var sites: Array = _m.call("_open_pod_sites", pl, ground, 1)
		if sites.is_empty():
			print("SHELLSHOT no site")
			quit()
			return true
		var at: Vector3 = sites[0][0]
		var axis: Vector3 = sites[0][1]
		_shell = DropShell.new()
		_shell.set("main", _m)
		_shell.set("cargo", ["rifle", "rifle", "rifle", "rifle", "rifle", "rifle"])
		_m.add_child(_shell)
		_m.set("_bots_alive", 6)
		_shell.call("drop", at, pl.global_position - at, axis)
		_cam = Camera3D.new()
		_m.add_child(_cam)
		var gap := -_shell.global_basis.z
		var cr := (OS.get_environment("CAMR") if OS.get_environment("CAMR") != "" else "16,4,0.6").split(",")
		var off := gap.rotated(Vector3.UP, float(cr[2])) * float(cr[0]) + Vector3(0.0, float(cr[1]), 0.0)
		if OS.get_environment("CAM") != "":
			var c := OS.get_environment("CAM").split(",")
			off = Vector3(float(c[0]), float(c[1]), float(c[2]))
		_cam.global_position = at + off
		_cam.look_at(at + Vector3(0.0, 2.6, 0.0))
		_cam.fov = 70.0
		_cam.make_current()
		_fired = now
		print("SHELLSHOT fired at (%.1f, %.1f, %.1f), line in %s" % [at.x, at.y, at.z, str(axis.snapped(Vector3.ONE * 0.01))])
		return false
	var t := now - _fired
	if _pending != "":
		_wait -= 1
		if _wait <= 0:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/shell_%s.png" % _pending)
			print("SHELLSHOT %s at %.2f s: state %d, aboard %d" % [_pending, t, int(_shell.get("state")), (_shell.get("cargo") as Array).size()])
			_pending = ""
			if _shots.is_empty():
				quit()
		return false
	if not _shots.is_empty() and t >= float(_shots[0][1]):
		_pending = _shots[0][0]
		_shots.pop_front()
		if _pending == "fly":
			_cam.look_at((_shell.get("_body") as Node3D).global_position)
		else:
			_cam.look_at(_shell.global_position + Vector3(0.0, 2.6, 0.0))
		_wait = 2
	return false
