extends SceneTree
# Who stands still, and why (headless: LVL, STG, TYPHOON, SECS default 60, PX, PY,
# PZ where you are held, unkillable; HOLD default 10; ALL=1 to print every stand,
# not only the ones with no good reason). Every quarter second each man on foot is
# looked at; one who has not left a 1 m circle for HOLD s is a stand, sorted by
# what he was doing for most of it:
#   sees     had you in sight (he fights from where he is)
#   gunner, post, ward   a gunner in his range; a sentry or marksman; a warden at
#            his man's side
#   near     within 6 m of you
#   foe      turned on one of the infected, or on one of the garrison
#   road     on his way to you or to his post, and getting nowhere: STUCK (a sentry
#            or marksman off his post, looking for you, among them)
#   lip      has you in sight, out of his band, with no floor either side: STUCK
# At the end the count of each, and each stuck man with his place, what his
# thinking meant, what the avoidance gave him and what is round him.
var _m: Node
var _ms: Script
var _p: Node3D
var _t0 := 0
var _next := 0.0
var _w := {}            # id -> {at, t, why: {}, last}
var _out := {}
var _lines: Array[String] = []
var _seen := 0

func _e(k: String, d: float) -> float:
	var s := OS.get_environment(k)
	return float(s) if s != "" else d

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(_e("LVL", 12)))
	_ms.set("_stage", int(_e("STG", 13)))
	_ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _kind(b: Node) -> String:
	var k := "infested " if b.get("infested") == true else ""
	for s in ["is_brute", "is_runner", "is_warden", "is_signalman", "is_artillery", "is_subop", "is_sentry", "is_sniper"]:
		if b.get(s) == true:
			return k + s.substr(3)
	return k + ("elite" if b.get("is_elite") == true else "rifle")

func _why(b: Node3D) -> String:
	var d := b.global_position.distance_to(_p.global_position)
	if b.get("_foe") != null and is_instance_valid(b.get("_foe")):
		return "foe"
	if d < 6.0:
		return "near"
	if b.get("is_artillery") == true and d < 135.0 and b.get("_rush") != true:
		return "gunner"
	if b.get("is_sniper") == true or b.get("is_sentry") == true:
		# (`_sn_left`: he is off his post on his way to find you; his road ending under
		# his feet, it is one with no way down: a roof in the City, a ledge at Fallback)
		var ag: NavigationAgent3D = b.get("_agent")
		return "road" if not (ag.is_navigation_finished() and ag.get_final_position().distance_to(b.global_position) < 1.5) and b.get("_can_see") != true and b.get("_sn_left") == true else "post"
	if b.get("is_warden") == true and b.get("_shield_up") == true:
		var wd = b.get("_ward")
		if wd != null and is_instance_valid(wd):
			var to: Vector3 = _p.global_position - (wd as Node3D).global_position
			to.y = 0.0
			if to.length() >= 4.9:
				var post: Vector3 = (wd as Node3D).global_position + to.normalized() * 2.4
				var fin: Vector3 = (b.get("_agent") as NavigationAgent3D).get_final_position() - b.global_position      # (or as near it as there is floor)
				return "ward" if post.distance_to(b.global_position) < 1.1 or Vector2(fin.x, fin.z).length() < 0.7 else "road"
	if b.get("_can_see") == true:
		if _kind(b) in ["rifle", "elite"] and d > 14.0 * float(b.get("_aggr")) * 1.3 and float(b.get("velocity").length()) < 0.1:
			return "lip"
		return "sees"
	return "road"

func _tell(b: Node3D, w: Dictionary) -> String:
	var ag: NavigationAgent3D = b.get("_agent")
	var nx := ag.get_next_path_position()
	var g := b.global_position
	var round_him := []
	for o in get_nodes_in_group("bots"):
		if o != b and o.get("_dead") != true and (o as Node3D).global_position.distance_to(g) < 2.2:
			round_him.append("%s %.1f m v%.1f" % [_kind(o), (o as Node3D).global_position.distance_to(g), (o.get("velocity") as Vector3).length()])
	var hits := []
	var dir := nx - g
	dir.y = 0.0
	if dir.length() > 0.05:
		var kc := KinematicCollision3D.new()
		if (b as CharacterBody3D).test_move(b.global_transform, dir.normalized() * 0.4, kc, 0.001, false, 3):
			for c in kc.get_collision_count():
				hits.append("%s n(%.1f,%.1f,%.1f) %.2f up" % [(kc.get_collider(c) as Node).name, kc.get_normal(c).x, kc.get_normal(c).y, kc.get_normal(c).z, kc.get_position(c).y - g.y])
	var foe = b.get("_foe")
	var wd = b.get("_ward")
	return "%s at (%.1f, %.1f, %.1f), %.0f m from you: %s\n      v %s want %s safe %s side_t %.2f prog_t %.2f blind %.1f sees %s on flight %s floor %s | next (%.1f, %.1f, %.1f) %.1f m, goal %s, end %s, finished %s | hits %s | round him %s%s%s" % [
		_kind(b), g.x, g.y, g.z, g.distance_to(_p.global_position), str(w["why"]),
		str((b.get("velocity") as Vector3).snapped(Vector3.ONE * 0.01)), str((b.get("_want_v") as Vector3).snapped(Vector3.ONE * 0.01)), str((b.get("_safe_v") as Vector3).snapped(Vector3.ONE * 0.01)),
		float(b.get("_side_t")), float(b.get("_prog_t")), float(b.get("_blind_t")), str(b.get("_can_see")), str(b.get("_fl_on")), str(b.call("is_on_floor")), nx.x, nx.y, nx.z, dir.length(), str(ag.target_position.snapped(Vector3.ONE * 0.1)), str(ag.get_final_position().snapped(Vector3.ONE * 0.1)), str(ag.is_navigation_finished()),
		str(hits), str(round_him),
		"" if foe == null or not is_instance_valid(foe) else " | foe %s at %s, %.1f m, hp %.0f" % [_kind(foe), str((foe as Node3D).global_position.snapped(Vector3.ONE * 0.1)), (foe as Node3D).global_position.distance_to(g), float(foe.get("_hp"))],
		"" if wd == null or not is_instance_valid(wd) else " | ward %s at %s" % [_kind(wd), str((wd as Node3D).global_position.snapped(Vector3.ONE * 0.1))]]

func _process(_d: float) -> bool:
	var t := float(Time.get_ticks_msec() - _t0) / 1000.0
	if _p == null:
		_p = get_first_node_in_group("player") as Node3D
		return false
	_p.set("_hp", 99999.0)
	if OS.get_environment("PX") != "":
		_p.global_position = Vector3(_e("PX", 0), _e("PY", 1), _e("PZ", 0))
	if t < _next:
		return false
	_next = t + 0.25
	var held: bool = _ms.call("soldiers_held")
	for b in get_nodes_in_group("bots"):
		var n := b as Node3D
		if n == null or b.get("_dead") == true or b.get("is_gargoyle") == true or b.get("is_brute") == null or held or float(b.get("rising")) > 0.0:
			continue
		var id := b.get_instance_id()
		if not _w.has(id) or (_w[id]["at"] as Vector3).distance_to(n.global_position) > 1.0:
			if not _w.has(id): _seen += 1
			_close(id)
			_w[id] = {"at": n.global_position, "t": t, "why": {}, "said": false}
		var w: Dictionary = _w[id]
		var y := _why(n)
		w["why"][y] = int(w["why"].get(y, 0)) + 1
		if t - float(w["t"]) > _e("HOLD", 10) and not w["said"]:
			w["said"] = true
			w["tell"] = _tell(n, w)
			w["top"] = _top(w["why"])
		if w["said"]:
			w["long"] = t - float(w["t"])
	if t < _e("SECS", 60):
		return false
	for id in _w.keys():
		_close(id)
	print("STANDWATCH L%d stg %d: %d men seen, stands over %.0f s: %s" % [int(_e("LVL", 12)), int(_e("STG", 13)), _seen, _e("HOLD", 10), str(_out)])
	for l in _lines:
		print(l)
	quit()
	return true

func _top(why: Dictionary) -> String:
	var best := ""
	for k: String in why:
		if best == "" or why[k] > why[best]:
			best = k
	return best

func _close(id: int) -> void:
	if not _w.has(id) or not _w[id]["said"]:
		return
	var w: Dictionary = _w[id]
	var y: String = w["top"]
	_out[y] = int(_out.get(y, 0)) + 1
	if y in ["road", "lip", "foe"] or OS.get_environment("ALL") != "":
		_lines.append("  %s %.0f s from %.0f: %s" % [y.to_upper(), float(w["long"]), float(w["t"]) - 0.0, w["tell"]])
	w["said"] = false
