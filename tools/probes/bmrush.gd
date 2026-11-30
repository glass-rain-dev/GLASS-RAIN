extends SceneTree
# The Bad Man's rush between flurry strikes (headless): starts his full charge
# at you on the Homestead, lets the flurry run untouched, and prints how far his
# figure (_lean) strayed from you and from his body (what you hit), how far it
# stood from you at each strike, and how far off facing you it turned.
var _t0 := 0
var _b: Node3D
var _p: Node3D
var _go := false
var _hp := 0.0
var _far := 0.0
var _near := 99.0
var _sep := 0.0
var _face := 0.0
var _at: Array = []
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 4); ms.set("_stage", 4); ms.set("_dbg_boss", "badman"); ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	_p = get_first_node_in_group("player") as Node3D
	if _p == null:
		return false
	if _b == null:
		for n in get_nodes_in_group("bots"):
			if n.get("is_boss") == true:
				_b = n
		return false
	_p.set("_hp", 9999.0) if not _go else null
	var st := str(_b.get("_state"))
	if not _go:
		if t > 9.0 and st == "hiding":
			for n in get_nodes_in_group("bots"):
				if n != _b:
					(n as Node).queue_free()
			_p.set_process_input(false)
			_hp = 9999.0
			_b.call("_begin_charge")
			_go = true
		return false
	var lean: Node3D = _b.get("_lean")
	var lp := lean.global_position
	var pp := _p.global_position
	if float(_p.get("_hp")) < _hp:
		_hp = float(_p.get("_hp"))
		_at.append("%.2f" % Vector2(lp.x - pp.x, lp.z - pp.z).length())
	if st == "flurry":
		var d := Vector2(lp.x - pp.x, lp.z - pp.z).length()
		_far = maxf(_far, d)
		_near = minf(_near, d)
		_sep = maxf(_sep, Vector2(lp.x - _b.global_position.x, lp.z - _b.global_position.z).length())
		var fw := -lean.global_basis.z
		_face = maxf(_face, rad_to_deg(absf(Vector2(fw.x, fw.z).angle_to(Vector2(pp.x - lp.x, pp.z - lp.z)))))
	elif _at.size() > 0 and st != "charging":
		print("RUSH: figure %.2f..%.2f m off you, up to %.2f m from his body, facing off by up to %.0f deg; at each strike %s m; home after: %s" % [_near, _far, _sep, _face, ", ".join(_at), str(lean.position)])
		quit()
	if t > 30.0:
		print("RUSH: no flurry (%s)" % st); quit()
	return false
