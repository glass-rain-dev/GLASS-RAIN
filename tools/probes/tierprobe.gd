extends SceneTree
# The perk tiers (II / III), measured on the Stronghold (the Crucible until it was
# cut): the stat formulas, then each tier's behaviour on the live player, guns
# and soldiers.
var _t0 := 0
var _m: Node
var _ms: Script
var _p: Node3D
var _phase := 0
var _mark := 0.0
var _bots: Array = []
var _home := Vector3.ZERO

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", 0)
	_ms.set("_stage", 10)
	_ms.set("_dbg_boss", "none")
	_ms.set("_debug_run", true)
	_ms.set("_owned", {"pistol": true, "smg": false, "rifle": true, "shotgun": false, "lmg": false, "launcher": false})
	_ms.set("_saved_weapon", "pistol")
	_ms.set("_upgrades", {})
	_formulas()
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _up(d: Dictionary) -> void:
	_ms.set("_upgrades", d)

func _tiers(keys: Array, t: int) -> Dictionary:
	var u := {}
	for k in keys:
		if t >= 1: u[k] = true
		if t >= 2: u[k + "_2"] = true
		if t >= 3: u[k + "_3"] = true
	return u

func _formulas() -> void:
	for t in 4:
		_up(_tiers(["firerate", "reload", "extmags", "strider"], t))
		print("TIER %d: fire interval x%.3f, shots %d, reload x%.3f, mags pistol %d smg %d shotgun %d lmg %d launcher %d, speed x%.2f" % [t,
			_ms.call("fire_rate_mult"), _ms.call("shots_per_round"), _ms.call("reload_mult"),
			_ms.call("mag_cap", 15), _ms.call("mag_cap", 36), _ms.call("mag_cap", 2), _ms.call("mag_cap", 100), _ms.call("mag_cap", 4),
			_ms.call("speed_mult")])
	for t in [1, 2, 3]:
		_up(_tiers(["executioner"], t))
		print("TIER EXECUTIONER %d (a 10 blow, hp 100): soldier at 50 %.0f, at 30 %.0f, at 30 head %.0f | boss at 30 %.0f, at 20 %.0f, at 20 head %.0f" % [t,
			_ms.call("execute", 10.0, 50.0, 100.0, false, false), _ms.call("execute", 10.0, 30.0, 100.0, false, false), _ms.call("execute", 10.0, 30.0, 100.0, false, true),
			_ms.call("execute", 10.0, 30.0, 100.0, true, false), _ms.call("execute", 10.0, 20.0, 100.0, true, false), _ms.call("execute", 10.0, 20.0, 100.0, true, true)])

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 4, 0), at + Vector3(0, -8, 0))
	q.exclude = [(_p as CollisionObject3D).get_rid()]
	var h := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return (h.position as Vector3) if not h.is_empty() else at

func _weapon(k: String) -> Node:
	var keys: Array = _p.get("_weapon_keys")
	_p.call("_set_weapon", keys.find(k))
	return (_p.get("_weapons") as Array)[keys.find(k)]

func _hit(amount: float) -> float:
	_p.set("_pile", 0.0)
	var hp0 := float(_p.get("_hp"))
	_p.call("take_damage", amount, Vector3.ZERO)
	return hp0 - float(_p.get("_hp"))

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _process(_d: float) -> bool:
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	if _s() < 7.0:
		return false
	match _phase:
		0:
			for b in get_nodes_in_group("bots"):
				if _bots.size() < 6 and not b.get("is_gargoyle") and not b.get("is_signaller") and not b.get("is_brute"):
					b.set_physics_process(false)
					b.set_process(false)
					_bots.append(b)
				else:
					b.queue_free()
			print("TIER soldiers kept: %d" % _bots.size())
			_home = _p.global_position
			_p.global_position += Vector3(0, 40, 0)     # up in the air for the airborne tiers
			_mark = _s()
			_phase = 1
		1:
			if _s() - _mark < 0.2:
				return false
			for t in [1, 2, 3]:
				_up(_tiers(["skyfall"], t))
				_p.set("_air_t", 3.0)
				print("TIER DEATH FROM ABOVE %d: airborne %s, damage x%.2f with 3 s up (want 1.40 / 1.50 / 1.80)" % [t, not bool(_p.call("is_on_floor")), float(_p.call("damage_mult"))])
			_up(_tiers(["triplejump"], 3))
			_p.call("apply_upgrades")
			_p.set("_jumps_left", 0)
			_p.call("on_kill")
			var one := int(_p.get("_jumps_left"))
			for i in 5:
				_p.call("on_kill")
			print("TIER SKYHOOK III: airborne %s; a kill -> %d jumps, five more -> %d (max %d)" % [not bool(_p.call("is_on_floor")), one, int(_p.get("_jumps_left")), int(_p.get("_max_jumps"))])
			_p.set_physics_process(false)
			_p.global_position = _home
			# AEGIS: a flat chance by tier (III's always-shrugged first hit after 6 s
			# unhurt was cut 2026-11-06)
			for t in [1, 2, 3]:
				_up(_tiers(["aegis"], t))
				var shrugged := 0
				for i in 2000:
					_p.set("_hp", 150.0)
					if _hit(10.0) <= 0.0:
						shrugged += 1
				print("TIER AEGIS %d: %.1f%% of 2000 hits shrugged (want ~%d)" % [t, shrugged / 20.0, [0, 11, 16, 20][t]])
			# LAST RESORT: a kill gives back 1 HP (2 at III), only while under the cap
			# (30 / 45 / 50), and never past it
			for t in [1, 2, 3]:
				_up(_tiers(["lastresort"], t))
				var got := []
				for start in [20.0, 29.5, 44.0, 49.0, 60.0]:
					_p.set("_hp", start)
					for i in 5:
						_p.call("on_kill")
					got.append("%.1f->%.1f" % [start, float(_p.get("_hp"))])
				print("TIER LAST RESORT %d: five kills from %s" % [t, ", ".join(got)])
			_up({})
			_p.set("_hp", 20.0)
			_p.call("on_kill")
			print("TIER LAST RESORT 0: a kill at 20 HP without it -> %.1f (want 20)" % float(_p.get("_hp")))
			# ADRENALINE III: the cap, the clock, the armour
			_up(_tiers(["adrenaline"], 3))
			_p.set("_adren_n", 0)
			for i in 14:
				_p.set("_hp", 150.0)
				_hit(10.0)
			_p.set("_hp", 150.0)
			var full := _hit(10.0)
			print("TIER ADRENALINE III: 15 hits -> %d stacks (cap 10), clock %.0f s; a 10 hit at full stacks took %.1f (want 7); damage x%.2f (want 1.80)" % [int(_p.get("_adren_n")), float(_p.get("_adren_t")), full, float(_p.call("damage_mult"))])
			_p.set("_adren_n", 0)
			# DEATH WISH III at 20% health
			_up(_tiers(["berserker"], 3))
			_p.set("_hp", 30.0)
			_p.set("_medkits", 2)
			var with_kits := float(_p.call("_wish"))
			_p.set("_medkits", 0)
			print("TIER DEATH WISH III at 20%% health: bonus +%.0f%% with medkits, +%.0f%% with none" % [with_kits * 100.0, float(_p.call("_wish")) * 100.0])
			_p.set("_hp", 150.0)
			_phase = 2
		2:
			_up(_tiers(["firerate"], 3).merged({"wu_pistol_bore": true}))
			_p.call("refresh_weapons")
			(_bots[0] as Node3D).global_position = _ground(_p.global_position + _fwd() * 5.0)
			_mark = _s()
			_phase = 20
		20:
			if _s() - _mark < 0.2:
				return false
			# RAPID ACTION III: one pistol round into a soldier at 5 m (MATCH BARREL: both land)
			var w := _weapon("pistol")
			var b: Node3D = _bots[0]
			b.set("_hp", 1000.0)
			b.set("_hp_max", 1000.0)
			_p.call("force_look", b.global_position + Vector3(0, 1.0, 0))
			var mag0 := int(w.get("_mag"))
			w.call("_fire")
			print("TIER RAPID ACTION III: one pull did %.1f (one pistol round is 36.7), mag %d -> %d" % [1000.0 - float(b.get("_hp")), mag0, int(w.get("_mag"))])
			# SCRAP HARVEST III then II: a melee with the pistol empty, from arm's length
			_up(_tiers(["scrap"], 3))
			b.global_position = _ground(_p.global_position + _fwd() * 1.6)
			_mark = _s()
			_phase = 21
		21:
			if _s() - _mark < 0.2:
				return false
			var w := _weapon("pistol")
			var b: Node3D = _bots[0]
			_p.call("force_look", b.global_position + Vector3(0, 1.0, 0))
			b.set("_hp", 150.0)
			b.set("_hp_max", 150.0)
			w.set("_mag", 0)
			w.call("melee_strike")
			var dead := bool(b.get("_dead"))
			print("TIER SCRAP HARVEST III: an empty-gun melee on 150 hp -> dead %s, hp %.0f; pistol mag after %d (II: full, %d)" % [dead, float(b.get("_hp")), int(w.get("_mag")), int(_ms.call("mag_cap", 15)) + 1])
			_phase = 3
		3:
			# FUSE III: a brute and four soldiers in a line at 0, 6, 11.5, 17, 22.5 m
			var right := _fwd().cross(Vector3.UP)
			var line := []
			for i in range(1, _bots.size()):
				line.append(_bots[i])
			if line.size() < 5:
				print("TIER FUSE III: only %d soldiers" % line.size())
			else:
				for i in 5:
					var b: Node3D = line[i]
					b.global_position = _ground(_p.global_position + _fwd() * 30.0 + right * [0.0, 6.0, 10.5, 15.0, 19.5][i])
					b.set("_hp", 30.0)
					b.set("_hp_max", 100.0)
				for t in [2, 3]:
					if t == 3:
						# set the line up again for III
						for i in 5:
							var b: Node3D = line[i]
							if bool(b.get("_dead")):
								print("TIER FUSE: (soldier %d already dead before III; can't rerun)" % i)
					_up(_tiers(["fuse"], t))
					if t == 2:
						continue
					var gaps := []
					for i in 4:
						gaps.append("%.1f" % (line[i] as Node3D).global_position.distance_to((line[i + 1] as Node3D).global_position))
					print("TIER FUSE III: gaps between them %s m (a chained blast reaches 6.5)" % [gaps])
					(line[0] as Node).set("is_brute", true)
					(line[0] as Node).call("take_damage", 500.0, Vector3.ZERO)
					var dead := []
					for b in line:
						dead.append(bool((b as Node).get("_dead")))
					print("TIER FUSE III: the brute dies; dead at 0 / 6 / 11.5 / 17 / 22.5 m: %s (II alone would stop at 6 m)" % [dead])
					print("TIER FUSE III: the last soldier: hp %.1f of 30, scale %.2f, kind brute %s signaller %s shield %s" % [float((line[4] as Node).get("_hp")), float((line[4] as Node).get("_scale")), (line[4] as Node).get("is_brute"), (line[4] as Node).get("is_signaller"), (line[4] as Node).get("_shield") != null])
			_phase = 4
			_mark = _s()
		4:
			if _s() - _mark < 1.0:
				return false
			# STRIDER: move speed and nothing else, +10%, +20%, +35%
			var mults := []
			for t in 4:
				_up(_tiers(["strider"], t))
				mults.append("%.2f" % float(_ms.call("speed_mult")))
			print("TIER STRIDER: move speed at 0, I, II, III: %s (want 1.00, 1.10, 1.20, 1.35)" % ", ".join(mults))
			quit()
			return true
	return false
