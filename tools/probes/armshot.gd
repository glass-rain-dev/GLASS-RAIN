extends SceneTree
# The ending's arm and blade (ending.gd _build_arm), windowed: on the Shoreline,
# the HUD hidden, the arm built in your view with the blade OUT (0..1) held at
# ARM_HOLD (or POSE=low, stab), and pictures from your eye and from SIDE views
# round it (eye, side, top, front): out/arm_<view>.png. TAG names the set.
var _t0 := 0
var _m: Node
var _e: Node
var _step := 0
var _views: PackedStringArray
var _i := 0
var _wait := 0
var _cam2: Camera3D

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 8)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
	_views = (OS.get_environment("VIEWS") if OS.get_environment("VIEWS") != "" else "eye,side,top,front").split(",")

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	match _step:
		0:
			if t < 9.0:
				return false
			for b in get_nodes_in_group("bots"):
				b.queue_free()
			var p := get_first_node_in_group("player") as Node3D
			p.set_physics_process(false)
			p.set_process_unhandled_input(false)
			p.call("disarm")
			(p.get("_cam") as Camera3D).rotation.x = -0.1
			for cl in _m.find_children("*", "CanvasLayer", true, false):
				(cl as CanvasLayer).visible = false
			_e = load("res://scripts/ending.gd").new()
			_m.add_child(_e)
			_e.set_physics_process(false)
			_e.call("_build_arm")
			_e.set("_out", float(OS.get_environment("OUT")) if OS.get_environment("OUT") != "" else 1.0)
			_e.call("_place_blade")
			var arm: Node3D = _e.get("_arm")
			match OS.get_environment("POSE"):
				"low":
					arm.position = _e.get("ARM_LOW")
					arm.rotation = _e.get("ARM_LOW_R")
				_:
					arm.transform = Transform3D(Basis(Vector3.FORWARD, float(_e.get("FIST_ROLL"))), _e.get("ARM_HOLD"))
			_cam2 = Camera3D.new()
			_cam2.fov = 40.0
			_cam2.near = 0.01
			get_root().add_child(_cam2)
			_step = 1
			_wait = 10
		1:
			_wait -= 1
			if _wait > 0:
				return false
			var p := get_first_node_in_group("player") as Node3D
			var cam: Camera3D = p.get("_cam")
			var arm: Node3D = _e.get("_arm")
			var c := arm.global_position + arm.global_basis.z * -0.15
			var v := _views[_i]
			match v:
				"eye":
					cam.make_current()
				"side":
					_cam2.global_position = c + cam.global_basis.x * 0.9
					_cam2.look_at(c)
					_cam2.make_current()
				"top":
					_cam2.global_position = c + Vector3.UP * 0.9 + cam.global_basis.z * 0.05
					_cam2.look_at(c, -cam.global_basis.z)
					_cam2.make_current()
				"front":
					_cam2.global_position = c - cam.global_basis.z * 0.9
					_cam2.look_at(c)
					_cam2.make_current()
			_step = 2
			_wait = 4
		2:
			_wait -= 1
			if _wait > 0:
				return false
			var tag := OS.get_environment("TAG") if OS.get_environment("TAG") != "" else "now"
			get_root().get_texture().get_image().save_png("res://tools/probes/out/arm_%s_%s.png" % [tag, _views[_i]])
			print("ARM shot ", _views[_i])
			_i += 1
			if _i >= _views.size():
				quit()
				return true
			_step = 1
	return false
