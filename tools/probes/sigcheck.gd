extends SceneTree
# The signaller at work (headless): boots map LVL (default 0), stands a
# signaller beside the garrison, and after 3 s counts the soldiers within his
# aura that are buffed (and that he is not), then kills him and checks the
# buff has worn off 3 s later. Also synthesizes his three radio calls and
# prints their lengths. Prints SIG lines.
var _t0 := 0
var _m: Node
var _sig: Node3D
var _step := 0
var _mark := 0.0
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()
func _in_aura() -> Array:
	var near := []
	for b in get_nodes_in_group("bots"):
		if b != _sig and b.has_method("apply_buff") and not bool(b.get("_dead")) \
				and (b as Node3D).global_position.distance_to(_sig.global_position) <= float(_sig.get("SIGNALLER_AURA")):
			near.append(b)
	return near
func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player") as Node3D
	if p == null:
		return false
	p.set("_hp", 1000000.0)
	match _step:
		0:
			if t > 10.0:
				var anchor: Node3D = null
				for b in get_nodes_in_group("bots"):
					if b.has_method("apply_buff") and not b.get("is_signaller"):
						anchor = b
						break
				if anchor == null:
					print("SIG: no garrison to stand him by"); quit(); return true
				_m.call("_spawn_bot", anchor.global_position + Vector3(4.0, 0.0, 0.0), false, false, false, false, false, false, true)
				for b in get_nodes_in_group("bots"):
					if b.get("is_signaller"):
						_sig = b
				_mark = t
				_step = 1
		1:
			if t - _mark > 3.0:
				var near := _in_aura()
				var buffed := 0
				for b in near:
					if float(b.get("_buff_t")) > 0.0:
						buffed += 1
				print("SIG: %d of %d soldiers in his aura buffed; himself buffed: %s; hp %.0f, speed %.1f, stop %.0f, pulse %.2f" % [
					buffed, near.size(), str(float(_sig.get("_buff_t")) > 0.0), float(_sig.get("_hp")),
					float(_sig.get("SIGNALLER_MOVE_SPEED")), float(_sig.get("SIGNALLER_STOP")), float(_sig.get("SIGNALLER_PULSE"))])
				_sig.call("take_damage", 5000.0, _sig.global_position + Vector3(0, 1.2, 0))
				_mark = t
				_step = 2
		2:
			if t - _mark > 3.0:
				var still := 0
				for b in get_nodes_in_group("bots"):
					if b != _sig and b.has_method("apply_buff") and not bool(b.get("_dead")) and float(b.get("_buff_t")) > 0.0:
						still += 1
				print("SIG: 3 s after his death, %d soldiers still buffed (dead: %s)" % [still, str(_sig.get("_dead"))])
				var sfx: Script = load("res://scripts/sfx.gd")
				for k in 3:
					var s: AudioStreamWAV = sfx.call("_stream", "radio%d" % k)
					print("SIG: radio%d %.2f s" % [k, s.get_length() if s != null else -1.0])
				quit()
				return true
	return false
