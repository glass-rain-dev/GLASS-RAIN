extends SceneTree
# Photos of the Mangler (run windowed: --resolution 1280x720): boots map LVL
# (default 0), clears the garrison, stands a Mangler with a rifleman beside it
# for scale, freezes both, and for each pose in POSES (stand, walk, sweep: its
# arm drawn back, slam: both arms reared) shoots VIEWS (three, front, side,
# back, face: its head close up, low), and prints how tall it stands in each
# (TOP, against its STAND_TOP). Env TAG names the set. Files:
# tools/probes/out/mangler_<tag>_<pose>_<view>.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _g: Node3D           # the Mangler
var _r: Node3D           # the rifleman
var _cam: Camera3D
var _poses: PackedStringArray
var _views: PackedStringArray
var _tag := "now"
var _stage := 0
var _i := 0
var _j := 0
var _wait := 0

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_poses = (OS.get_environment("POSES") if OS.get_environment("POSES") != "" else "stand,walk").split(",")
	_views = (OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "three,side,face").split(",")
	if OS.get_environment("TAG") != "":
		_tag = OS.get_environment("TAG")

func _floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0))
	q.collision_mask = 1
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p

func _setup() -> void:
	var player := get_first_node_in_group("player") as Node3D
	player.set("_hp", 1000000.0)
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	for n in get_root().find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var f := -player.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var at := _floor_at(player.global_position + f * 24.0)
	_g = CharacterBody3D.new()
	_g.set_script(load("res://scripts/mangler.gd"))
	_g.position = at + Vector3(0.0, 0.05, 0.0)
	_g.rotation.y = atan2(-f.x, -f.z)                 # facing back toward the player's spot
	_m.add_child(_g)
	var side := f.cross(Vector3.UP).normalized()
	_m.call("_spawn_bot", _floor_at(at + side * 5.0), false)

func _grab() -> void:
	for b in get_nodes_in_group("bots"):
		if b != _g:
			_r = b
	for b: Node3D in [_g, _r]:
		if b == null:
			continue
		b.set_physics_process(false)
		b.set_process(false)
		b.set("_player", null)
	if _r != null:
		_r.rotation.y = _g.rotation.y + PI
	_cam = Camera3D.new()
	_cam.fov = 50.0
	get_root().add_child(_cam)
	_cam.make_current()

func _pose(name: String) -> void:
	_g.set("_spd", 0.0)
	_g.set("_state", "hunt")
	_g.set("_st", 0.0)
	match name:
		"walk":
			_g.set("_spd", 4.2)
		"sweep":
			_g.set("_state", "wind_sweep")
			_g.set("_st", 0.3)
		"slam":
			_g.set("_state", "wind_slam")
			_g.set("_st", 0.55)
	for k in 150:
		_g.call("_animate", 1.0 / 60.0)
		if name == "walk" and k == 149 - 20:
			_g.set("_spd", 4.2)
	var top := -INF
	for mi: MeshInstance3D in _g.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				top = maxf(top, (mi.global_transform * v).y)
	print("TOP %s: %.2f m over its feet (STAND_TOP %.1f)" % [name, top - _g.global_position.y, float(_g.get("STAND_TOP"))])

func _view(name: String) -> void:
	var c := _g.global_position + Vector3(0, 3.2, 0)
	var f: Vector3 = _g.global_transform.basis.z
	var r: Vector3 = _g.global_transform.basis.x
	var off := f * 13.0 - r * 6.0 + Vector3(0, 0.5, 0)
	match name:
		"front": off = f * 14.0 + Vector3(0, 0.0, 0)
		"side": off = r * 14.0 + Vector3(0, 0.0, 0)
		"back": off = -f * 12.0 + r * 4.0 + Vector3(0, 1.5, 0)
		"face":
			var h: Node3D = _g.get("_head")
			c = h.global_position
			off = (f * 3.6 - r * 1.2 + Vector3(0, -0.4, 0))
		"low":
			off = f * 7.0 - r * 3.0 + Vector3(0, -2.6, 0)
	_cam.global_position = c + off
	_cam.look_at(c, Vector3.UP)

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	match _stage:
		0:
			if get_first_node_in_group("player") != null and s > 10.0:
				_setup()
				_stage = 1
				_wait = 20
		1:
			_wait -= 1
			if _wait <= 0:
				_grab()
				_stage = 2
		2:
			if _j == 0:
				_pose(_poses[_i])
			_view(_views[_j])
			_wait = 6
			_stage = 3
		3:
			_wait -= 1
			if _wait <= 0:
				var path := "%smangler_%s_%s_%s.png" % [OUT, _tag, _poses[_i], _views[_j]]
				get_root().get_texture().get_image().save_png(path)
				print("SHOT ", path)
				_j += 1
				if _j >= _views.size():
					_j = 0
					_i += 1
				if _i >= _poses.size():
					quit()
					return true
				_stage = 2
	return false
