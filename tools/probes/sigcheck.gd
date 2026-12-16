extends SceneTree
# The signalman at work (headless): boots map LVL (default 0), stands a
# signalman beside the garrison, and after 3 s counts the soldiers within his
# aura that are buffed (and that he is not), then kills him and checks the
# buff has worn off 3 s later. On one man in his call: no healing (wounded to
# 10 hp, read 6 s on), his round (projectile.gd: damage and colour), his aim
# lock's gain against a man out of it; and a mortar shell, a grenade and a
# missile fired as his (x1.3 and light red). Also synthesizes his three radio calls
# and prints their lengths. Prints SIG lines.
var _t0 := 0
var _m: Node
var _sig: Node3D
var _step := 0
var _mark := 0.0
var _man: Node = null    # a man in the call, wounded to 10 hp: does it heal him?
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
				and (b as Node3D).global_position.distance_to(_sig.global_position) <= float(_sig.get("SIGNALMAN_AURA")):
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
					if b.has_method("apply_buff") and not b.get("is_signalman"):
						anchor = b
						break
				if anchor == null:
					print("SIG: no garrison to stand him by"); quit(); return true
				_m.call("_spawn_bot", anchor.global_position + Vector3(4.0, 0.0, 0.0), false, false, false, false, false, false, true)
				for b in get_nodes_in_group("bots"):
					if b.get("is_signalman"):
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
					float(_sig.get("SIGNALMAN_MOVE_SPEED")), float(_sig.get("SIGNALMAN_STOP")), float(_sig.get("SIGNALMAN_PULSE"))])
				# the call's effects on one man in it: no healing, his round's damage
				# and colour, his lock's gain (against a man out of it)
				if not near.is_empty():
					var man: Node = near[0]
					print("SIG: his fire cooldown multiplier: %.2f (1.00: the call no longer speeds it)" % float(man.call("_rof_mul")))
					man.set("_hp", 10.0)
					_man = man
					var pr: Script = load("res://scripts/projectile.gd")
					var r: Node3D = pr.new()
					_m.add_child(r)
					r.call("setup", (man as Node3D).global_position + Vector3(0, 30, 0), Vector3.UP, man, 7.2)
					print("SIG: his round: called_in %s, damage %.2f of 7.2, colour %s" % [str(man.call("called_in")), float(r.get("_dmg")), str(r.get("_col"))])
					r.queue_free()
					var hi := (man as Node3D).global_position + Vector3(0, 40, 0)
					var sh: Node3D = (load("res://scripts/shell.gd") as Script).new()
					_m.add_child(sh)
					sh.call("setup", hi, Vector3(0, 30, 0), man, hi + Vector3(0, -40, 0))
					var gr: Node3D = (load("res://scripts/handgrenade.gd") as Script).new()
					_m.add_child(gr)
					gr.call("setup", hi, Vector3(0, 5, 0), man, 2.0)
					var mi: Node3D = (load("res://scripts/missile.gd") as Script).new()
					_m.add_child(mi)
					mi.call("launch", hi, Vector3.UP, man, p)
					print("SIG: his shell: x%.2f %s; his grenade: x%.2f %s; a missile: x%.2f" % [float(sh.get("_hurt")), str(sh.get("_tint")),
						float(gr.get("_hurt")), str(gr.get("_lamp_col")), float(mi.get("_hurt"))])
					for n in [sh, gr, mi]:
						n.set_physics_process(false)
						n.queue_free()
					man.set("_lock", 0.0)
					man.set("_can_see", true)
					man.call("_track", 0.25)
					var lk := float(man.get("_lock"))
					man.set("_buff_t", 0.0)
					man.set("_lock", 0.0)
					man.call("_track", 0.25)
					print("SIG: his lock gained in 0.25 s, you standing: %.3f called in, %.3f out of it" % [lk, float(man.get("_lock"))])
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
				if _man != null and is_instance_valid(_man):
					print("SIG: the man wounded to 10 hp in his call, 3 s on: %.1f (no healing)" % float(_man.get("_hp")))
				var sfx: Script = load("res://scripts/sfx.gd")
				for k in 3:
					var s: AudioStreamWAV = sfx.call("_stream", "radio%d" % k)
					print("SIG: radio%d %.2f s" % [k, s.get_length() if s != null else -1.0])
				quit()
				return true
	return false
