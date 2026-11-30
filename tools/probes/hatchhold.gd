extends SceneTree
# The shop's hatch (headless): with nothing chosen, a tap of E at the hatch must
# not drop the pod and a held E must (main HATCH_HOLD); prints what happened.
var _m: Node
var _t0 := 0
var _step := 0
var _mark := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 3)
	ms.set("_story", true)
	ms.set("_intro_shop", false)
	ms.set("_briefed", true)
	ms.set("_shop_picked", false)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _pod() -> Node:
	for p in get_root().find_children("*", "", true, false):
		if p.has_method("deploy") and p.has_method("is_descending"):
			return p
	return null
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var pod := _pod()
	var pl := get_first_node_in_group("player") as Node3D
	if pod == null or pl == null or t < 3.0:
		return t > 30.0
	match _step:
		0:
			var A: float = pod.get("A")
			pl.global_position = (pod as Node3D).to_global(Vector3(0.0, 0.2, -A + 1.0))
			_step = 1
			_mark = t
		1:
			if t - _mark > 0.5:
				Input.action_press("interact")
				_step = 2
				_mark = t
		2:
			if t - _mark > 0.15:
				Input.action_release("interact")
				_step = 3
				_mark = t
		3:
			if t - _mark > 1.0:
				print("HATCH after a tap: descending %s" % pod.call("is_descending"))
				Input.action_press("interact")
				_step = 4
				_mark = t
		4:
			if pod.call("is_descending"):
				print("HATCH held: dropped after %.2f s" % (t - _mark))
				Input.action_release("interact")
				return true
			if t - _mark > 4.0:
				print("HATCH held 4 s: never dropped")
				return true
	return false
