extends SceneTree
# A type's kits side by side (windowed): KIND rifle, runner or brute (default
# rifle) stood three abreast on LVL (default 8), kit 0, 1 and 2 left to right
# as you face them (bot.gd force_kit), posed patrolling and photographed from
# VIEWS (default front,back,far): out/kit_<KIND>_<view>.png. "far" is from 25 m
# at the game's own field of view.
var _t0 := 0
var _m: Node
var _men: Array = []
var _cam: Camera3D
var _fwd := Vector3.FORWARD
var _base := Vector3.ZERO
var _views: PackedStringArray
var _vi := -1
var _wait := 0
var _kind := "rifle"

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_kind = _env("KIND", "rifle")
	_views = _env("VIEWS", "front,back,far").split(",")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _floor_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p + Vector3(0, -30, 0))
	q.collision_mask = 1
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if not hit.is_empty() else p

func _process(_d: float) -> bool:
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	if s < 7.0:
		return false
	var bs: Script = load("res://scripts/bot.gd")
	if _men.is_empty() and _base == Vector3.ZERO:
		var player := get_first_node_in_group("player") as Node3D
		player.set("_hp", 1000000.0)
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		for n in get_root().find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
		var pf := -player.global_transform.basis.z
		pf.y = 0.0
		_fwd = pf.normalized()
		_base = _floor_at(player.global_position + _fwd * 20.0)
		var side := _fwd.cross(Vector3.UP).normalized()
		for k in 3:
			bs.set("force_kit", k)
			var at := _floor_at(_base + side * (float(k) - 1.0) * (2.6 if _kind == "brute" else 1.9))
			_m.call("_spawn_bot", at, _kind == "brute", false, _kind == "runner")
		bs.set("force_kit", -1)
		_wait = 30
		return false
	if _men.is_empty():
		_wait -= 1
		if _wait > 0:
			return false
		var side := _fwd.cross(Vector3.UP).normalized()
		for b in get_nodes_in_group("bots"):
			if not b.is_queued_for_deletion():
				_men.append(b)
		_men.sort_custom(func(a, b): return (a as Node3D).global_position.dot(side) < (b as Node3D).global_position.dot(side))
		for i in _men.size():
			var b: Node3D = _men[i]
			b.global_position = _floor_at(_base + side * (float(i) - 1.0) * (2.2 if _kind == "brute" else 1.5))
			b.set_physics_process(false)
			b.set_process(false)
			b.set("_player", null)
			b.rotation.y = atan2(_fwd.x, _fwd.z)
			b.set("_can_see", false)
			b.velocity = Vector3.ZERO
			for _k in 120:
				b.call("_animate", 1.0 / 60.0)
		_cam = Camera3D.new()
		get_root().add_child(_cam)
		_cam.make_current()
		_vi = 0
		_wait = 20
		_place(_views[0])
		return false
	_wait -= 1
	if _wait > 0:
		return false
	var img := get_root().get_texture().get_image()
	var out := "res://tools/probes/out/kit_%s_%s.png" % [_kind, _views[_vi]]
	img.save_png(out)
	print("KITSHOT ", out)
	_vi += 1
	if _vi >= _views.size():
		quit()
		return false
	_place(_views[_vi])
	_wait = 20
	return false

func _place(view: String) -> void:
	var mid := (_men[1] as Node3D).global_position
	var f := -(_men[1] as Node3D).global_transform.basis.z
	var r := (_men[1] as Node3D).global_transform.basis.x
	_cam.fov = 50.0
	var c := mid + Vector3(0, 1.3, 0)
	var off := f * 5.2 + r * 1.2 + Vector3(0, 0.3, 0)
	match view:
		"back": off = -f * 5.0 + r * 1.5 + Vector3(0, 0.6, 0)
		"side": off = r * 8.0 + Vector3(0, 0.4, 0)
		"heads":
			c = mid + Vector3(0, 2.0 * float((_men[1] as Node3D).get("_scale")), 0)
			off = f * 2.4 + r * 0.5 + Vector3(0, 0.1, 0)
		"bheads":
			c = mid + Vector3(0, 2.0 * float((_men[1] as Node3D).get("_scale")), 0)
			off = -f * 2.4 + r * 0.6 + Vector3(0, 0.3, 0)
		"far":
			_cam.fov = preload("res://scripts/player.gd").FOV
			off = f * 25.0 + Vector3(0, 0.4, 0)
	_cam.global_position = c + off
	_cam.look_at(c, Vector3.UP)
