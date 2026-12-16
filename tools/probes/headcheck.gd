# Do the soldiers' heads take headshots where they are drawn? (headless: LVL
# default 8, SECS default 20, AWAY default 12.) One man of each kind is set down
# in a ring AWAY m in front of you (unkillable), and every quarter second a ray
# from your eye is cast at the middle of each one's drawn head (his head bone,
# a little up from the skull's base) and at his chest (the chest bone): what it
# strikes, and whether bot.gd is_head_point calls it his head. A good kind reads
# near 100% of head rays as heads and none of the chest rays. Printed by kind,
# with each man's state (ready, lunging, in the air) taken at the misses.
extends SceneTree

const Soldier = preload("res://scripts/soldier.gd")
const KINDS := [
	["rifle", {}], ["elite", {"elite": true}], ["runner", {"runner": true}], ["brute", {"brute": true}],
	["ebrute", {"brute": true, "elite": true}], ["warden", {"warden": true}], ["signaller", {"signaller": true}],
	["sniper", {"sniper": true}], ["artillery", {"artillery": true}], ["subop", {"subop": true}],
	["infected", {"infested": true}], ["inf_brute", {"infested": true, "brute": true}],
]
var _m: Node
var _p: Node3D
var _t0 := 0
var _men := {}        # kind -> bot
var _tally := {}      # kind -> [head rays, as heads, chest rays, as heads, missed the man]
var _next := 0.0
var _start := -1.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "8")))
	ms.set("_stage", 8)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _process(_d: float) -> bool:
	var now := _s()
	if _p == null:
		if now < 6.0:
			return false
		_p = get_first_node_in_group("player") as Node3D
		if _p == null:
			return false
		for b in get_nodes_in_group("bots"):
			b.queue_free()
		var f := -_p.global_transform.basis.z
		f.y = 0.0
		f = f.normalized()
		var away := float(_env("AWAY", "12"))
		for i in KINDS.size():
			var a := (float(i) / float(KINDS.size()) - 0.5) * 1.6
			var at: Vector3 = _p.global_position + f.rotated(Vector3.UP, a) * away
			var o: Dictionary = KINDS[i][1]
			_m.call("_spawn_bot", at, o.get("brute", false), false, o.get("runner", false), false, o.get("warden", false),
				o.get("sniper", false), o.get("signaller", false), o.get("artillery", false), false, o.get("infested", false),
				o.get("elite", false), o.get("subop", false))
		return false
	_p.set("_hp", 99999.0)
	if _start < 0.0:
		if now < 9.0:
			return false
		# who is who: the spawn order (the muster's men were freed)
		var list := []
		for b in get_nodes_in_group("bots"):
			if not b.is_queued_for_deletion():
				list.append(b)
		for i in mini(list.size(), KINDS.size()):
			_men[KINDS[i][0]] = list[i]
			_tally[KINDS[i][0]] = [0, 0, 0, 0, 0, []]
		_start = now
		return false
	if now - _start > float(_env("SECS", "20")):
		for k in _tally:
			var t: Array = _tally[k]
			print("HEAD %-10s head rays %3d  as heads %5.1f%%   chest rays %3d  as heads %5.1f%%   rays that missed him %d   %s" % [
				k, t[0], 100.0 * t[1] / maxf(1.0, t[0]), t[2], 100.0 * t[3] / maxf(1.0, t[2]), t[4], str(t[5].slice(0, 4))])
		quit()
		return true
	if now < _next:
		return false
	_next = now + 0.25
	var cam := get_root().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else _p.global_position + Vector3(0, 1.6, 0)
	var space := _p.get_world_3d().direct_space_state
	for k in _men:
		var b = _men[k]
		if not is_instance_valid(b) or b.get("_dead") == true:
			continue
		var sk: Skeleton3D = b.get("_sk")
		if sk == null:
			continue
		var sc: float = b.get("_scale")
		var head: Vector3 = sk.to_global(sk.get_bone_global_pose(Soldier.HEAD).origin) + Vector3.UP * 0.12 * sc
		var chest: Vector3 = sk.to_global(sk.get_bone_global_pose(Soldier.CHEST).origin) + Vector3.UP * 0.05 * sc
		var t: Array = _tally[k]
		for which in [0, 1]:
			var to: Vector3 = head if which == 0 else chest
			var q := PhysicsRayQueryParameters3D.create(eye, to + (to - eye).normalized() * 1.5, 1 | (1 << 9))
			q.exclude = [_p.get_rid()]
			var hit := space.intersect_ray(q)
			var c = hit.get("collider")
			var him: bool = c == b or (c != null and c.get("body") == b)
			if not him:
				t[4] += 1
				continue
			var as_head: bool = b.call("is_head_point", hit.position)
			t[which * 2] += 1
			if as_head:
				t[which * 2 + 1] += 1
			if (which == 0) != as_head and t[5].size() < 8:
				t[5].append("%s %s y%.2f/%.2f eye%.2f d%.1f/%.1f sh%d" % ["head" if which == 0 else "chest", c.get_class(), hit.position.y - b.global_position.y, head.y - b.global_position.y, eye.y - b.global_position.y, eye.distance_to(hit.position), eye.distance_to(to), hit.get("shape", -1)])
	return false
