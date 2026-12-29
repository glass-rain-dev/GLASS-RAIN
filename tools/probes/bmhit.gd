extends SceneTree
# The Bad Man's hitbox against his drawn figure (headless, LVL default 8; env
# BEN=1 for BEN): held in each state (waiting, charging, a flurry's strike,
# stunned), rays from the front, both sides and above eye height at points all
# over his head as it is drawn, and down his trunk: how many of the lines that
# pass through him meet the hitbox, and how many of the head's count as his head.
const Main = preload("res://scripts/main.gd")
var _t0 := 0
var _b: Node3D
var _k := -1
var _n := 0
const STATES := ["hiding", "charging", "flurry", "stunned"]
const LEAN := [0.0, -0.5, -0.3, 0.3]

func _init() -> void:
	var l := OS.get_environment("LVL")
	Main._level = int(l) if l != "" else 8
	Main._stage = 4
	Main._dbg_boss = "badman"
	Main._debug_run = true
	var m: Node = load("res://main.tscn").instantiate()
	root.add_child(m)
	current_scene = m
	_t0 = Time.get_ticks_msec()

func _physics_process(_d: float) -> bool:
	if Time.get_ticks_msec() - _t0 < 6000:
		return false
	if _b == null:
		for b in get_nodes_in_group("bots"):
			if b.get("is_boss") == true:
				_b = b
			else:
				b.queue_free()
		if _b == null:
			return false
		_b.set_physics_process(false)
		_b.global_position += Vector3.UP * 60.0
	_n += 1
	if _k >= 0 and _b.has_method("_fit_hitbox"):
		_b.call("_fit_hitbox")            # (as every tick of the fight: BEN's head moves by itself)
	if _n < 6:
		return false
	if _k >= 0:
		_measure()
	_k += 1
	_n = 0
	if _k >= STATES.size():
		return true
	var lean: Node3D = _b.get("_lean")
	lean.visible = true
	_b.set("_state", STATES[_k])
	lean.rotation = Vector3(LEAN[_k], 0.0, 0.0)
	lean.position = Vector3(0.0, -0.16 if STATES[_k] == "stunned" else 0.0, 0.0)
	if _b.has_method("_fit_hitbox"):
		_b.call("_fit_hitbox")
	return false

func _measure() -> void:
	var skull: Node3D = _b.get("_skull")
	var lean: Node3D = _b.get("_lean")
	var up := 0.3 if _b.get("_ben") != null else 0.0
	var sets := {"head": [], "trunk": []}
	for y in [-0.2, -0.1, 0.0, 0.1, 0.18, 0.23]:
		for x in [-0.12, 0.0, 0.12]:
			sets["head"].append(skull.global_transform * Vector3(x * (0.6 if absf(y) > 0.15 else 1.0), y + up, 0.0))
	for y in [1.3, 1.6, 1.9, 2.2, 2.45]:
		for x in [-0.1, 0.0, 0.1]:
			sets["trunk"].append(lean.global_transform * Vector3(x, y, 0.0))
	var space := _b.get_world_3d().direct_space_state
	var line := "BMHIT %-9s" % STATES[_k]
	for part: String in sets:
		var hit := 0
		var head := 0
		var n := 0
		for p: Vector3 in sets[part]:
			for a: float in [0.0, PI * 0.5, -PI * 0.5]:
				var d := (-_b.global_basis.z).rotated(Vector3.UP, a).normalized()
				var from := p + d * 12.0
				var q := PhysicsRayQueryParameters3D.create(from, p - d * 3.0, 1 << 9)
				var h := space.intersect_ray(q)
				n += 1
				if not h.is_empty():
					hit += 1
					if bool(_b.call("is_head_point", h.position)):
						head += 1
		line += "  %s %d of %d hit, %d as the head" % [part, hit, n, head]
	print(line)
