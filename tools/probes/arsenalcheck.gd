extends SceneTree
# ARSENAL OF CAPTIVITY's perks and fixes, checked (headless; LVL default 8,
# open ground; the garrison cleared; every new perk held at III unless UPG
# names which, e.g. UPG=panicroom,panicroom_2). In turn:
#  skull   SKULLCRACKER: a rifle round in one man's head, a second man 4 m off;
#          each one's hp and stun after (III: the second takes a headshot too)
#  pellet  the shotgun: one real pellet into a man's chest, one into another's
#          head; what each took (a pellet is a headshot only if it hits the head)
#  oda     ONE DAY ARMY: kills reported as rifle, rifle, smg, melee, lmg, smg,
#          shotgun, pistol; the stacks and damage after each
#  panic   PANIC ROOM: 35 then 30 damage (the shield goes up), a 50 under it,
#          then (shield down) a killing blow (II's save), then another
#  jumps   SKYHOOK: in the air with no jumps left, six kills and two blasts;
#          jumps left and refills given (three at most a flight)
#  ammo    every gun's reserve given 100000: what it keeps
#  medic   MEDICAL EXPERT: the pouch's size and the health
#  rag     ragdolls: eight men thrown by a blast; each freeze's height over
#          what lies under it (none should freeze in the air)
# HUD=1 (windowed, --resolution 1280x720) instead photographs the trackers:
# out/arsenal_hud.png with ADRENALINE, RAVAGING STRIKES, ONE DAY ARMY and PANIC
# ROOM recharging up, out/arsenal_shield.png with the shield up.
var _t0 := 0
var _m: Node
var _p: CharacterBody3D
var _step := 0
var _at := 0.0
var _men: Array = []
var _rag: Dictionary = {}

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	ms.set("_owned", {"pistol": true, "smg": true, "rifle": true, "shotgun": true, "lmg": true, "launcher": true, "atrifle": true})
	var up: Dictionary = ms.get("_upgrades")
	var keys := _env("UPG", "")
	if keys == "":
		for k in ["ravaging", "skullcracker", "medic", "onedayarmy", "panicroom", "triplejump", "adrenaline"]:
			for s in ["", "_2", "_3"]:
				up[k + s] = true
	else:
		for k in keys.split(",", false):
			up[k] = true
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _man(at: Vector3) -> Node3D:
	var before := get_nodes_in_group("bots").duplicate()
	_m.call("_spawn_bot", at, false)
	for b in get_nodes_in_group("bots"):
		if not before.has(b):
			b.set("ambient", true)
			return b
	return null

func _clear() -> void:
	for b in get_nodes_in_group("bots"):
		b.queue_free()

func _hud(now: float) -> void:
	_p.set("_hp", 120.0)
	if _step == 20:
		_p.set("_adren_n", 4)
		_p.set("_adren_t", 40.0)
		_p.set("_rav_t", 3.2)
		_p.set("_oda_n", 3)
		_p.set("_oda_t", 7.4)
		_p.set("_pr_cd", 21.0)
		_p.set("_pr_spent", 1)
		if now - _at > 0.6:
			get_root().get_texture().get_image().save_png("res://tools/probes/out/arsenal_hud.png")
			_p.set("_pr_cd", 0.0)
			_p.set("_pr_spent", 0)
			_p.set("_pr_t", 3.0)
			_at = now
			_step = 21
	elif now - _at > 0.5:
		get_root().get_texture().get_image().save_png("res://tools/probes/out/arsenal_shield.png")
		print("ARSENALCHECK hud done")
		quit()

func _fwd() -> Vector3:
	var f := -_p.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		if now < 6.0:
			return false
		_p = get_first_node_in_group("player") as CharacterBody3D
		if _p == null:
			return false
		_clear()
		_at = now
		if OS.get_environment("HUD") == "1":
			_step = 20
		return false
	if _step >= 20:
		_hud(now)
		return false
	if _step < 9:
		_p.set("_hp", float(_p.get("_hp_max")))
	var ms: Script = load("res://scripts/main.gd")
	match _step:
		0:
			if now - _at < 0.5:
				return false
			var f := _fwd()
			var r := f.cross(Vector3.UP)
			_men = [_man(_p.global_position + f * 12.0), _man(_p.global_position + f * 12.0 + r * 4.0)]
			_at = now
			_step = 1
		1:
			if now - _at < 0.8:
				return false
			var a: Node3D = _men[0]
			var b: Node3D = _men[1]
			var h0 := [float(a.get("_hp")), float(b.get("_hp"))]
			ms.set("_src", "rifle")
			a.take_damage(10.0, a.call("head_point"))
			ms.set("_src", "")
			_men.append(h0)
			_at = now
			_step = 2
		2:
			if now - _at < 0.1:
				return false
			var a: Node3D = _men[0]
			var b: Node3D = _men[1]
			var h0: Array = _men[2]
			print("SKULL head mult %.2f; struck: hp %.0f -> %.0f, stun %.2f s; the other: hp %.0f -> %.0f, stun %.2f s" % [
				float(ms.call("head_mult")), h0[0], float(a.get("_hp")), float(a.get("_skull_t")),
				h0[1], float(b.get("_hp")), float(b.get("_skull_t"))])
			_clear()
			_at = now
			_step = 3
		3:
			if now - _at < 0.4:
				return false
			var f := _fwd()
			var r := f.cross(Vector3.UP)
			_men = [_man(_p.global_position + f * 8.0 - r * 3.0), _man(_p.global_position + f * 8.0 + r * 3.0)]
			_at = now
			_step = 4
		4:
			if now - _at < 0.8:
				return false
			_men.append([float(_men[0].get("_hp")), float(_men[1].get("_hp"))])
			var proj: Script = load("res://scripts/projectile.gd")
			var eye: Vector3 = (_p.get("_cam") as Camera3D).global_position
			var chest: Vector3 = (_men[0] as Node3D).global_position + Vector3.UP * 1.3
			var head: Vector3 = _men[1].call("head_point")
			for aim in [chest, head]:
				var pl: Node = proj.new()
				pl.set("pellet", true)
				current_scene.add_child(pl)
				pl.call("setup", eye, aim - eye, _p, 37.4, 300.0, PackedStringArray(["bots"]))
			_at = now
			_step = 5
		5:
			if now - _at < 0.6:
				return false
			var h0: Array = _men[2]
			print("PELLET into the chest: %.1f taken; into the head: %.1f taken (37.4 a pellet; x%.2f the head)" % [
				h0[0] - float(_men[0].get("_hp")), h0[1] - float(_men[1].get("_hp")), 1.5 * float(ms.call("head_mult"))])
			_clear()
			var line := ""
			for k in ["rifle", "rifle", "smg", "melee", "lmg", "smg", "shotgun", "pistol"]:
				_p.call("on_kill", k)
				line += "  %s: x%d %.2f" % [k, int(_p.get("_oda_n")), float(_p.call("damage_mult"))]
			print("ODA" + line + "  (clock %.1f s)" % float(_p.get("_oda_t")))
			_p.call("on_kill", "melee")
			print("RAV a melee kill: guard %.1f s" % float(_p.get("_rav_t")))
			_p.set("_rav_t", 0.0)
			_p.set("_oda_n", 0)
			_at = now
			_step = 6
		6:
			# PANIC ROOM: 20 every 0.35 s until the shield goes up (the damage
			# pile softens a volley landing in one frame: this is steady fire)
			if _men.is_empty() or not (_men[0] is String):
				_men = ["panic", 150.0, now - 1.0, 0]
				_p.set("_hp", 150.0)
			_p.set("_hp", float(_men[1]))
			if float(_p.get("_pr_t")) > 0.0:
				var hp := float(_p.get("_hp"))
				_p.take_damage(50.0, _p.global_position)
				print("PANIC 20 every 0.35 s: shield up after %d hits at %.0f HP (%.0f taken); shield %.1f s, recharge %.1f s; 50 under it -> %.0f HP" % [
					int(_men[3]), hp, 150.0 - hp, float(_p.get("_pr_t")), float(_p.get("_pr_cd")), float(_p.get("_hp"))])
			elif int(_men[3]) >= 12:
				print("PANIC 12 hits and no shield (%.0f HP)" % float(_p.get("_hp")))
			else:
				if now - float(_men[2]) >= 0.35:
					_p.take_damage(20.0, _p.global_position)
					_men[2] = now
					_men[3] = int(_men[3]) + 1
				_men[1] = float(_p.get("_hp"))
				return false
			_p.set("_pr_t", 0.0)
			_p.set("_hp", 40.0)
			_p.take_damage(500.0, _p.global_position)
			print("PANIC a killing blow at 40 HP -> %.0f HP, shield %.1f s, charges spent %s, recharge %.1f s" % [
				float(_p.get("_hp")), float(_p.get("_pr_t")), str(_p.get("_pr_spent")), float(_p.get("_pr_cd"))])
			_p.set("_pr_t", 0.0)
			_p.set("_hp", 40.0)
			_p.take_damage(10.0, _p.global_position)
			print("PANIC 10 more after (no shield) -> %.0f HP" % float(_p.get("_hp")))
			_p.set("_hp", 150.0)
			_p.set("_pr_t", 0.0)
			_p.global_position += Vector3.UP * 30.0
			_p.velocity = Vector3.ZERO
			_at = now
			_step = 7
		7:
			if now - _at < 0.15:
				return false
			_p.set("_jumps_left", 0)
			var line := "SKYHOOK most %d, in the air %s:" % [int(_p.get("_max_jumps")), str(not _p.is_on_floor())]
			for i in 6:
				_p.call("on_kill", "rifle")
				line += " %d" % int(_p.get("_jumps_left"))
			_p.set("_jumps_left", 0)
			_p.call("blast_push", Vector3.UP * 5.0)
			line += "; drained, a blast -> %d (refills %d)" % [int(_p.get("_jumps_left")), int(_p.get("_air_refills"))]
			print(line)
			var am := "AMMO"
			for w in get_nodes_in_group("weapon"):
				if w.has_method("add_reserve"):
					w.call("add_reserve", 100000)
					am += "  %s %d" % [w.get_script().resource_path.get_file().get_basename(), int(w.get("_reserve"))]
			print(am)
			print("MEDIC kit cap %d, max hp %.0f, the HUD's pouch %d" % [int(ms.call("kit_cap")), float(_p.get("_hp_max")), int((_p.get("_kits_ui") as Object).get("most"))])
			_at = now
			_step = 8
		8:
			if now - _at < 3.0:
				return false     # (down again)
			var f := _fwd()
			var r := f.cross(Vector3.UP)
			_men = []
			for i in 8:
				_men.append(_man(_p.global_position + f * (10.0 + float(i % 2) * 2.0) + r * (float(i) - 3.5) * 2.0))
			_at = now
			_step = 9
		9:
			if now - _at < 0.8:
				return false
			var f := _fwd()
			ms.set("_blast_at", _p.global_position + f * 11.0 + Vector3.DOWN * 1.5)
			for b in _men:
				b.take_damage(5000.0, (b as Node3D).global_position + Vector3.UP * 1.0)
			ms.set("_blast_at", Vector3.INF)
			_at = now
			_step = 10
		10:
			for b in _men:
				if not is_instance_valid(b) or _rag.has(b):
					continue
				var rg = b.get("_ragdoll")
				if rg == null:
					continue
				if bool(rg.get("frozen")):
					var pv: Vector3 = rg.get("_pelvis_at")
					var q := PhysicsRayQueryParameters3D.create(pv + Vector3.UP * 0.1, pv + Vector3.DOWN * 50.0, 1)
					var hit := (b as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
					_rag[b] = [now - _at, pv.y - (hit.position.y if not hit.is_empty() else -999.0)]
			if _rag.size() >= _men.size() or now - _at > 18.0:
				var line := "RAG frozen (s, pelvis over the ground):"
				for b in _men:
					line += (" %.1f/%.2f" % [_rag[b][0], _rag[b][1]]) if _rag.has(b) else " never"
				print(line)
				print("ARSENALCHECK done")
				quit()
	return false
