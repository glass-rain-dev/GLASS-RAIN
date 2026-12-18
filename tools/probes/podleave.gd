extends SceneTree
# A pod's arrival and its leaving (env LVL, STAGE default 0): you come down in it
# at the map's POD_ARRIVE, the garrison held; once the hatch is open you are set
# OUT m (default 10) out in front of it, turned back to look at it from your eye.
# Prints whether the roof over it has a hole (roofed sites: _open_hole), the
# pieces lying round it, and its state and height every quarter second as it
# lifts out; SHOTS=s,... (windowed, --resolution 1280x720 --audio-driver Dummy)
# photographs it from where you stand s seconds after the hatch opened, to
# out/podleave_L<n>_<s>.png. UP=deg tips the eye up (default 25).
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _open := -1.0
var _out := false
var _shots: Array = []
var _last := -1.0
var _lvl := 0
var _p: Node3D = null

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	_lvl = int(_env("LVL", "6"))
	ms.set("_level", _lvl)
	ms.set("_stage", int(_env("STAGE", "0")))
	ms.set("_pod_arriving", true)
	for s in _env("SHOTS", "").split(",", false):
		_shots.append(float(s))
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _holes_over(at: Vector3) -> String:
	var out := []
	for h: Dictionary in _m.get("_holes"):
		if (h["rect"] as Rect2).has_point(Vector2(at.x, at.z)):
			out.append("%s y %.1f %s" % [str(h["rect"]), float(h["y"]), "gone" if bool(h.get("gone", false)) else ("shut" if is_instance_valid(h["node"]) else "open")])
	return ", ".join(out) if not out.is_empty() else "none"

func _process(_d: float) -> bool:
	_p = get_first_node_in_group("player") as Node3D
	var pod = _m.get("_pod_node")
	if _p == null:
		return false
	_p.set("_hp", _p.get("_hp_max"))
	_m.call("hold_enemies", 5000)
	if pod == null or not is_instance_valid(pod):
		if _open >= 0.0 and _last >= 0.0:
			print("LEAVE %6.2f  the pod is gone" % (_s() - _open))
			_last = -1.0
		if _open >= 0.0 and _s() - _open > 14.0:
			quit()
		_shoot()
		return false
	var site: Transform3D = pod.get("site")
	if _open < 0.0 and float(pod.get("_door")) > 0.95:
		_open = _s()
		print("LEAVE  L%d  site %s  roofed %s  hatch open at %.2f s" % [_lvl, str(site.origin), str(pod.get("roofed")), _open])
		print("LEAVE  holes over it: %s" % _holes_over(site.origin))
		var bits := 0
		for c in _m.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh and (c as Node3D).global_position.distance_to(site.origin) < 8.0:
				bits += 1
		print("LEAVE  pieces of roof round it: %d" % bits)
	if _open >= 0.0 and not _out:
		_out = true
		var hatch := -site.basis.z
		var pos := site.origin + hatch * float(_env("OUT", "10")) + Vector3.UP * 0.2
		_p.global_position = pos
		var cam: Camera3D = _p.get("_cam")
		var d := site.origin + Vector3.UP * 3.0 - (pos + Vector3.UP * cam.position.y)
		_p.rotation.y = atan2(-d.x, -d.z)
		cam.rotation.x = deg_to_rad(float(_env("UP", "25")))
		_p.set_process_unhandled_input(false)
	if _open >= 0.0 and _s() - _last >= 0.25:
		_last = _s()
		print("LEAVE %6.2f  state %d  %.1f m up" % [_s() - _open, int(pod.get("state")), (pod as Node3D).global_position.y - site.origin.y])
	_shoot()
	if _open >= 0.0 and _s() - _open > 14.0:
		quit()
	return false

func _shoot() -> void:
	if _open < 0.0 or _shots.is_empty():
		return
	if _s() - _open >= float(_shots[0]):
		var s: float = _shots.pop_front()
		get_root().get_texture().get_image().save_png(OUT + "podleave_L%d_%s.png" % [_lvl, str(s)])
