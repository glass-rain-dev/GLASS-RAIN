extends SceneTree
# THE MINELAYER photographed (windowed: --resolution 1280x720). On LVL (default
# 8) the garrison cleared, a hunter drone and a minelayer hung side by side
# DIST (4) m before the camera, held still, out/mine_drones.png; then three
# mines on the ground before you, one with its light on, out/mine_ground.png,
# and the same from your eye at standing height 6 m off, out/mine_far.png.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _p: Node3D
var _cam: Camera3D
var _step := 0
var _f := 0
var _drones: Array = []
var _mines: Array = []
var _at := Vector3.ZERO
var _fw := Vector3.FORWARD

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 8)
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p + Vector3(0, -10, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _shot(name: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + name)
	print("MINESHOT ", name)

func _process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	if Time.get_ticks_msec() - _t0 < 9000:
		return false
	_f += 1
	var side := _fw.cross(Vector3.UP)
	var dist := float(OS.get_environment("DIST")) if OS.get_environment("DIST") != "" else 4.0
	match _step:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_fw = -_p.global_transform.basis.z
			_fw.y = 0.0
			_fw = _fw.normalized()
			_at = _floor(_p.global_position)
			_p.process_mode = Node.PROCESS_MODE_DISABLED
			_cam = Camera3D.new()
			_cam.fov = 60.0
			_m.add_child(_cam)
			_m.call("spawn_add", _at + _fw * dist + side * -1.1 + Vector3.UP * 1.0, "gargoyle")
			_m.call("spawn_add", _at + _fw * dist + side * 1.1 + Vector3.UP * 1.0, "minelayer")
			_step = 1
			_f = 0
		1:
			if _f == 40:
				for b in get_nodes_in_group("bots"):
					_drones.append(b)
					b.process_mode = Node.PROCESS_MODE_DISABLED
				for i in _drones.size():
					var b: Node3D = _drones[i]
					b.global_position = _at + _fw * dist + side * (-1.1 if b.get("is_minelayer") != true else 1.1) + Vector3.UP * 0.4
					b.rotation.y = atan2(_fw.x, _fw.z) + 0.5      # (turned three-quarters to you)
			if _f > 40:
				_cam.global_position = _at + Vector3.UP * 1.9
				_cam.look_at(_at + _fw * dist + Vector3.UP * 1.5, Vector3.UP)
				_cam.current = true
			if _f == 50:
				_shot("mine_drones.png")
				for b in _drones:
					b.queue_free()
				for i in 3:
					var m := Node3D.new()
					m.set_script(load("res://scripts/mine.gd"))
					_m.add_child(m)
					m.call("drop", _floor(_at + _fw * (2.2 + float(i) * 0.9) + side * (float(i) - 1.0) * 0.8) + Vector3.UP * 0.3)
					_mines.append(m)
				_step = 2
				_f = 0
		2:
			if _f == 60:
				var lit: Node3D = _mines[1].get("_lit")
				lit.visible = true
				for m in _mines:
					m.process_mode = Node.PROCESS_MODE_DISABLED
				_cam.global_position = _at + _fw * 0.6 + Vector3.UP * 1.2
				_cam.look_at(_at + _fw * 3.1, Vector3.UP)
			if _f == 70:
				_shot("mine_ground.png")
				_cam.global_position = _at - _fw * 3.0 + Vector3.UP * 1.9
				_cam.look_at(_at + _fw * 3.1, Vector3.UP)
			if _f == 78:
				_shot("mine_far.png")
				quit()
				return true
	return false
