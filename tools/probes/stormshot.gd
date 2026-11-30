extends SceneTree
# The storm at a state (env LVL, STORM; windowed): a picture from where you
# stand, the frame time with it, and what the wind does to you standing still.
const OUT := "res://tools/probes/out/"
var _t0 := 0
var _m: Node
var _n := 0
var _sum := 0.0
var _last := 0
var _start := Vector3.ZERO
var _shot := false
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL"))); ms.set("_stage", 0); ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	var t := float(now - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 150.0)
	if t > 9.0 and _start == Vector3.ZERO:
		for b in get_nodes_in_group("bots"):
			(b as Node).queue_free()
		_start = p.global_position
		if OS.get_environment("POS") != "":
			var c := OS.get_environment("POS").split(",")
			p.global_position = Vector3(float(c[0]), float(c[1]), float(c[2]))
			_start = p.global_position
	if t > 9.5 and t < 15.5:
		if _last > 0:
			_sum += float(now - _last)
			_n += 1
	if t > 12.0 and not _shot:
		_shot = true
		get_root().get_texture().get_image().save_png(OUT + "storm_L%s_S%s.png" % [OS.get_environment("LVL"), OS.get_environment("STORM")])
	if t > 15.5:
		var ms: Script = load("res://scripts/main.gd")
		var moved := Vector2(p.global_position.x - _start.x, p.global_position.z - _start.z).length()
		var env: Environment = null
		for c in _m.get_children():
			if c is WorldEnvironment:
				env = (c as WorldEnvironment).environment
		print("STORM L%s state %s: %.1f ms a frame; the wind moved you %.1f m in 6 s standing still (push now %s); fog %.4f; sight %.0f" % [OS.get_environment("LVL"), OS.get_environment("STORM"), _sum / maxf(_n, 1), moved, str((ms.get("_wind_push") as Vector3).snapped(Vector3.ONE * 0.1)), env.fog_density if env else -1.0, float(ms.get("_storm_sight"))])
		quit()
	_last = now
	return false
