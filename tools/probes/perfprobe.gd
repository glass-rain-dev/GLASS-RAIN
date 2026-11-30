extends SceneTree
var _t0 := 0
var _m: Node
var _n := 0
var _sum := 0.0
var _worst := 0.0
var _last := 0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL"))); ms.set("_stage", 0); ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	var t := float(now - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 150.0)
	if t > 10.0 and t < 18.0:
		if _last > 0:
			var dt := float(now - _last)
			_sum += dt
			_n += 1
			_worst = maxf(_worst, dt)
	elif t >= 18.0:
		print("PERF L%s: mean frame %.1f ms (%.0f fps), worst %.0f ms over %d frames" % [OS.get_environment("LVL"), _sum / maxf(_n, 1), 1000.0 / maxf(_sum / maxf(_n, 1), 0.1), _worst, _n])
		quit()
	_last = now
	return false
