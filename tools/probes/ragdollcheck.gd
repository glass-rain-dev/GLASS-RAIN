extends SceneTree
# Ragdolls under load (env LVL, STG, KILL how many at once, default 20, DMG
# the blow, default 1000 - a blast; 45 is a rifle round): boots
# a map, kills KILL soldiers in one frame (as a grenade into a crowd would),
# then every half second prints how many ragdoll pieces are still simulating,
# the slowest physics tick since the last line, and finally how far each corpse
# moved from where he died (the corpse origin follows the pelvis when it freezes).
const LAYER := 1 << 14
var _t0 := 0
var _killed: Array = []
var _from: Array = []
var _kt := -1.0
var _next := 0.0
var _worst := 0.0
var _last := 0
var _peak: Array = []          # per killed man: [peak pelvis speed, when (s after the kill), his kind]
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")) if OS.get_environment("LVL") != "" else 0)
	ms.set("_stage", int(OS.get_environment("STG")) if OS.get_environment("STG") != "" else 10)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m); current_scene = m
	_t0 = Time.get_ticks_msec()
func _pieces() -> int:
	var n := 0
	for b in get_root().find_children("*", "RigidBody3D", true, false):
		if (b as RigidBody3D).collision_layer == LAYER:
			n += 1
	return n
func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_worst = maxf(_worst, float(now - _last) / 1000.0)
	_last = now
	var s := float(Time.get_ticks_msec() - _t0) / 1000.0
	var p := get_first_node_in_group("player")
	if p != null:
		p.set("_hp", 100000.0)
	if s < 14.0:
		return false
	if _kt < 0.0:
		_kt = s
		var want := int(OS.get_environment("KILL")) if OS.get_environment("KILL") != "" else 20
		var k0 := Time.get_ticks_usec()
		for b in get_nodes_in_group("bots"):
			if _killed.size() >= want:
				break
			if b.get("is_gargoyle") or b.get("_dead"):
				continue
			_killed.append(b)
			_from.append((b as Node3D).global_position)
			_peak.append([0.0, 0.0, "brute" if b.get("is_brute") else ("runner" if b.get("is_runner") else ("sniper" if b.get("is_sniper") else ("warden" if b.get("is_warden") else "rifle")))])
			# DMG a hit (default 1000: one blow, a blast's push) until he is down
			var dmg := float(OS.get_environment("DMG")) if OS.get_environment("DMG") != "" else 1000.0
			for n in 60:
				if b.get("_dead"):
					break
				b.call("take_damage", dmg, (b as Node3D).global_position + Vector3(0, 1.3, 0))
		_next = s + 0.5
		_worst = 0.0
		print("RAGDOLL killed %d in %.1f ms (deaths, blood, gibs, ragdolls), pieces now %d" % [_killed.size(), float(Time.get_ticks_usec() - k0) / 1000.0, _pieces()])
		return false
	for i in _killed.size():
		var rd = _killed[i].get("_ragdoll") if is_instance_valid(_killed[i]) else null
		if rd != null and not rd.get("frozen"):
			var bodies: Array = rd.get("_bodies")
			if not bodies.is_empty():
				var v := (bodies[0] as RigidBody3D).linear_velocity
				var hv := Vector2(v.x, v.z).length()
				if hv > float(_peak[i][0]):
					_peak[i] = [hv, s - _kt, _peak[i][2]]
	if s >= _next:
		var frozen := 0
		for b in _killed:
			if is_instance_valid(b) and b.get("_ragdoll") != null and b.get("_ragdoll").get("frozen"):
				frozen += 1
		print("RAGDOLL t+%.1f s: pieces %d, frozen %d/%d, worst frame %.1f ms" % [s - _kt, _pieces(), frozen, _killed.size(), _worst])
		_worst = 0.0
		_next = s + 0.5
		if s - _kt > 5.0:
			var moved := PackedStringArray()
			for i in _killed.size():
				if is_instance_valid(_killed[i]):
					var d: Vector3 = (_killed[i] as Node3D).global_position - _from[i]
					moved.append("%.1f (dy %.1f, from y %.0f)" % [d.length(), d.y, (_from[i] as Vector3).y])
			print("RAGDOLL corpse origins moved (m): ", ", ".join(moved))
			var pk := PackedStringArray()
			for e in _peak:
				pk.append("%s %.1f m/s @%.2f" % [e[2], e[0], e[1]])
			print("RAGDOLL peak horizontal pelvis speed: ", ", ".join(pk))
			quit()
			return true
	return false
