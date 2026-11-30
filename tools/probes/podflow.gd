extends SceneTree
# The drop pod, end to end (env LVL, SEED; SHOTS=1 to photograph): clear the
# map, time the pod's fall, slam and hatch; walk in until it seals; check the
# player arrives in the shop at the same place in the pod, facing the same
# way; work the hatch control; check the same into the next map; walk out and
# see the pod leave. Prints each step with its time.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _phase := 0
var _scene: Node
var _pod: Node3D
var _last_state := -1
var _carry_xf := Transform3D.IDENTITY
var _carry_pitch := 0.0
var _pt := 0.0
var _frame := 0
var _shots := OS.get_environment("SHOTS") != ""
var _cam: Camera3D
func _init() -> void:
	if OS.get_environment("SEED") != "":
		seed(int(OS.get_environment("SEED")))
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 5)
	ms.set("_stage", 0)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_scene = m
	_t0 = Time.get_ticks_msec()
func _now() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0
func _log(s: String) -> void:
	print("FLOW %6.2f  %s" % [_now(), s])
func _player() -> CharacterBody3D:
	return get_first_node_in_group("player") as CharacterBody3D
func _local(p: Node3D) -> Transform3D:
	return _pod.global_transform.affine_inverse() * p.global_transform
func _snap(name: String) -> void:
	if _shots:
		get_root().get_texture().get_image().save_png(OUT + "pf_" + name + ".png")
func _process(d: float) -> bool:
	_frame += 1
	var p := _player()
	if p != null:
		p.set("_hp", 9999.0)
	if current_scene != _scene and current_scene != null:
		_scene = current_scene
		_log("scene changed: level %d" % int(load("res://scripts/main.gd").get("_level")))
		_pod = null
		_last_state = -1
		_pt = 0.0
	if _scene == null:
		return false
	var pod = _scene.get("_pod_node")
	if pod != null and is_instance_valid(pod) and pod != _pod:
		_pod = pod
		_last_state = -1
	if _pod != null and is_instance_valid(_pod):
		var st := int(_pod.get("state"))
		if st != _last_state:
			_log("pod state %d at %s" % [st, Vector3i(_pod.global_position)])
			_last_state = st
	_pt += d
	match _phase:
		0:
			if _now() > 4.0:
				var n := 0
				for b in get_nodes_in_group("bots"):
					if not b.get("_dead"):
						b.call("take_damage", 99999.0, (b as Node3D).global_position + Vector3(0, 1, 0))
						n += 1
				_log("killed %d bots" % n)
				_phase = 1
		1:
			if _pod != null and is_instance_valid(_pod):
				if int(_pod.get("state")) == 1 and _pt > 0.0 and _frame % 30 == 0 and _shots:
					_shoot_pod_from_player("falling")
				if _pod.call("is_open"):
					_log("pod open; walking in")
					_snap("landed_view")
					var yaw: float = _pod.global_transform.basis.get_euler().y
					p.global_position = _pod.to_global(Vector3(0.0, 0.3, -(3.6 + 0.35) - 5.5))
					p.rotation.y = yaw + PI
					(p.get("_cam") as Camera3D).rotation.x = -0.12
					_phase = 2
					_pt = 0.0
		2:
			if _frame % 2 == 0:
				Input.action_press("move_fwd")
			else:
				Input.action_release("move_fwd")
			if int(_pod.get("state")) == 3:          # SEALING
				Input.action_release("move_fwd")
				_carry_xf = _local(p)
				_carry_pitch = (p.get("_cam") as Camera3D).rotation.x
				_log("sealing; player at pod-local %s yaw %.3f" % [_carry_xf.origin, _carry_xf.basis.get_euler().y])
				_phase = 3
			elif _pt > 12.0:
				_log("FAILED to get inside: player at pod-local %s" % (_local(p).origin))
				quit()
		3:
			if _pod != null and is_instance_valid(_pod) and int(_pod.get("state")) == 3 and _pt > 0.0:
				_carry_xf = _local(p)
				_carry_pitch = (p.get("_cam") as Camera3D).rotation.x
			if int(load("res://scripts/main.gd").get("_level")) == 3 and _pod != null and is_instance_valid(_pod) and int(_pod.get("state")) == 4 and p != null:
				var l := _local(p)
				_log("in the shop: pod-local %s yaw %.3f pitch %.3f | moved %.3f m, turned %.4f, pitch off %.4f" % [l.origin, l.basis.get_euler().y, (p.get("_cam") as Camera3D).rotation.x,
					l.origin.distance_to(_carry_xf.origin), absf(angle_difference(l.basis.get_euler().y, _carry_xf.basis.get_euler().y)), absf((p.get("_cam") as Camera3D).rotation.x - _carry_pitch)])
				_phase = 4
				_pt = 0.0
		4:
			if _pt > 0.5 and _pt - d <= 0.5:
				_snap("shop_dark")
			if _pt > 2.6 and _pt - d <= 2.6:
				_snap("shop_lit")
				var yaw2: float = _pod.global_transform.basis.get_euler().y
				p.global_position = _pod.to_global(Vector3(0.0, 0.35, -2.4))
				p.rotation.y = yaw2
				_log("at the hatch control")
			if _pt > 2.8:
				if _frame % 2 == 0:
					Input.action_press("interact")
				else:
					Input.action_release("interact")
				if int(_pod.get("state")) == 5:      # DESCENDING
					Input.action_release("interact")
					_log("descending")
					_phase = 5
			if _pt > 6.0 and _phase == 4:
				_log("FAILED to deploy (prompt: %s)" % str(_scene.get("_shop_prompt").get("text")))
				quit()
		5:
			if _pod != null and is_instance_valid(_pod) and int(_pod.get("state")) == 5:
				_carry_xf = _local(p)
				_carry_pitch = (p.get("_cam") as Camera3D).rotation.x
			var lv := int(load("res://scripts/main.gd").get("_level"))
			if lv != 3 and _pod != null and is_instance_valid(_pod) and int(_pod.get("state")) == 6 and p != null:
				var l2 := _local(p)
				_log("arrived in level %d: pod-local %s | moved %.3f m, turned %.4f, pitch off %.4f" % [lv, l2.origin, l2.origin.distance_to(_carry_xf.origin),
					absf(angle_difference(l2.basis.get_euler().y, _carry_xf.basis.get_euler().y)), absf((p.get("_cam") as Camera3D).rotation.x - _carry_pitch)])
				_phase = 6
				_pt = 0.0
			elif lv != 3 and _pt > 3.0 and (_pod == null or not is_instance_valid(_pod)) and p != null:
				_log("arrived in level %d WITHOUT a pod (no arrival site): player at %s" % [lv, Vector3i(p.global_position)])
				quit()
		6:
			if _pt > 0.6 and _pt - d <= 0.6:
				_snap("arrive_dark")
			if _pod != null and is_instance_valid(_pod) and _pod.get("_door") != null and float(_pod.get("_door")) > 0.95 and _phase == 6:
				_log("hatch open in the new map")
				_snap("arrive_open")
				var yaw3: float = _pod.global_transform.basis.get_euler().y
				p.rotation.y = yaw3
				(p.get("_cam") as Camera3D).rotation.x = -0.05
				_phase = 7
				_pt = 0.0
		7:
			if _pod != null and is_instance_valid(_pod) and int(_pod.get("state")) != 7:
				if _frame % 2 == 0:
					Input.action_press("move_fwd")
				else:
					Input.action_release("move_fwd")
			else:
				Input.action_release("move_fwd")
				if _pt > 0.0 and _phase == 7:
					_log("out; the pod is leaving (roofed %s)" % str(_pod.get("roofed") if _pod != null and is_instance_valid(_pod) else "?"))
					_phase = 8
					_pt = 0.0
					if _pod != null and is_instance_valid(_pod):
						p.rotation.y = (_pod.global_transform.basis.get_euler().y) + PI
		8:
			if _pt > 2.0 and _pt - d <= 2.0:
				_snap("departing")
			if _pod == null or not is_instance_valid(_pod):
				_log("the pod is gone")
				quit()
				return true
			if _pt > 12.0:
				_log("FAILED: the pod never left (state %d, y %.1f)" % [int(_pod.get("state")), _pod.global_position.y])
				quit()
				return true
	if _now() > 90.0:
		_log("TIMEOUT in phase %d" % _phase)
		quit()
		return true
	return false
func _shoot_pod_from_player(_n: String) -> void:
	pass
