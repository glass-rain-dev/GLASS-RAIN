extends SceneTree
# THE ERILIM photographed (windowed: --resolution 1280x720 --audio-driver Dummy).
# On LVL (default 8) the garrison cleared, an Erilim hung still over open ground
# with a hunter drone and a rifleman beside it for scale; VIEWS (default
# three,side,front,back,below,scale,far,lock,missile): three, side, front, back
# and below close round it; scale with the drone and the man; far from your eye
# at the game's field of view, AWAY (45) m off and 14 m under it; lock its optic
# gone red with a salvo; missile one of its missiles held in flight close up.
# Out to out/erilim_<view>.png.
const OUT := "res://tools/probes/out/"
const Missile = preload("res://scripts/missile.gd")
var _t0 := 0
var _m: Node
var _p: Node3D
var _cam: Camera3D
var _step := 0
var _f := 0
var _er: Node3D
var _at := Vector3.ZERO
var _fw := Vector3.FORWARD
var _views: PackedStringArray
var _vi := 0
var _extra: Array = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 5)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_views = _env("VIEWS", "three,side,front,back,below,scale,far,lock,missile").split(",")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _floor(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 5, 0), p + Vector3(0, -10, 0), 1)
	var hit := get_root().get_world_3d().direct_space_state.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else p

func _shot(name: String) -> void:
	get_root().get_texture().get_image().save_png(OUT + "erilim_%s.png" % name)
	print("ERILIMSHOT ", name)

# The camera for a view, round the Erilim's middle (its airframe 1.25 over its origin).
func _place(v: String) -> void:
	var mid := _er.global_position + Vector3.UP * 1.25
	var side := _fw.cross(Vector3.UP)
	_cam.fov = 50.0
	match v:
		"three":
			_cam.global_position = mid - _fw * 9.0 + side * 6.0 + Vector3.UP * 3.0
		"side":
			_cam.global_position = mid + side * 10.0 + Vector3.UP * 1.0
		"front":
			_cam.global_position = mid - _fw * 10.5 + Vector3.UP * 1.5
		"back":
			_cam.global_position = mid + _fw * 10.0 + side * -3.0 + Vector3.UP * 2.5
		"below":
			_cam.global_position = mid - _fw * 7.0 + side * 2.0 + Vector3.UP * -7.0
		"scale":
			_cam.global_position = _at - _fw * 4.0 + side * 9.0 + Vector3.UP * 3.5
			_cam.look_at(_at + _fw * 6.0 + Vector3.UP * 2.0, Vector3.UP)
			return
		"far":
			_cam.fov = 64.01
			var away := float(_env("AWAY", "45"))
			_cam.global_position = mid - _fw * away + Vector3.UP * -14.0
		"lock":
			_cam.global_position = mid - _fw * 7.5 + side * 2.0 + Vector3.UP * 0.5
		"missile":
			_cam.global_position = mid - _fw * 4.0 + side * 5.0 + Vector3.UP * 2.0
			_cam.look_at(mid - _fw * 2.0 + side * 1.0 + Vector3.UP * 0.6, Vector3.UP)
			return
	_cam.look_at(mid, Vector3.UP)

func _process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	if Time.get_ticks_msec() - _t0 < 9000:
		return false
	_f += 1
	var side := _fw.cross(Vector3.UP)
	match _step:
		0:
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			_fw = -_p.global_transform.basis.z
			_fw.y = 0.0
			_fw = _fw.normalized()
			_at = _floor(_p.global_position + _fw * 3.0)
			_p.process_mode = Node.PROCESS_MODE_DISABLED
			_p.visible = false
			_cam = Camera3D.new()
			_m.add_child(_cam)
			_m.call("spawn_add", _at + _fw * 12.0 + Vector3.UP * 6.0, "erilim")
			_m.call("spawn_add", _at + _fw * 12.0 + side * -5.0 + Vector3.UP * 4.0, "gargoyle")
			_m.call("spawn_add", _floor(_at + _fw * 10.0 + side * -1.5) + Vector3.UP * 0.2, "rifle")
			_step = 1
			_f = 0
		1:
			if _f == 40:
				for b in get_nodes_in_group("bots"):
					if b.get("is_erilim") == true:
						_er = b
					else:
						_extra.append(b)
					b.process_mode = Node.PROCESS_MODE_DISABLED
				_er.global_position = _floor(_at + _fw * 12.0) + Vector3.UP * 3.2
				_er.rotation.y = atan2(_fw.x, _fw.z)            # (facing you)
				for b: Node3D in _extra:
					if b.get("is_gargoyle") == true:
						b.global_position = _er.global_position + side * -6.0 + Vector3.UP * 0.4
						b.rotation.y = _er.rotation.y
					else:
						b.global_position = _floor(_er.global_position + side * -2.0 + _fw * 1.0)
						b.rotation.y = _er.rotation.y
				_cam.current = true
				_step = 2
				_f = 0
		2:
			if _vi >= _views.size():
				quit()
				return true
			var v := _views[_vi]
			if _f == 1:
				for b: Node3D in _extra:
					b.visible = v == "scale"
				if v == "lock":
					_er.set("_er_lock", 1.0)
					_er.set("_er_salvo", 3)
					_er.call("_er_look")
				if v == "missile":
					var m := Missile.new()
					_m.add_child(m)
					var bx := (_er.get("_gn_body") as Node3D).global_transform
					m.launch(bx * preload("res://scripts/erilim.gd").tube_at(0) - bx.basis.z * 1.5, -bx.basis.z, _er, _p)
					_extra.append(m)
				_place(v)
			if v == "missile" and _f == 2:
				for m in _extra:
					if m is Missile:
						m.process_mode = Node.PROCESS_MODE_DISABLED
						m.call("_light")
						var mp := (m as Node3D).global_position
						_cam.global_position = mp + side * 2.2 - _fw * 1.2 + Vector3.UP * 0.7
						_cam.look_at(mp + _fw * 0.6, Vector3.UP)
			if _f == 14:
				_shot(v)
				_vi += 1
				_f = 0
	return false
