extends SceneTree
# What you step out onto from each drop pod on a map (env LVL). For every
# POD_ARRIVE site and POD_SITES landing, at 16 headings: walk three lanes (left,
# centre, right of the ramp) out from the ramp's tip and report how far each
# gets before a wall, a step too tall to climb, or a drop. Also: does the ramp
# tip sit on the navmesh and connect to the player's normal spawn.
# Env CAND="x,y,z,yaw;..." checks candidates instead.
const A := 3.6
const DECK := 0.3
const TIP := 6.6
const OUT := 14.0
var _t0 := 0
var _m: Node
var _done := false
var _space: PhysicsDirectSpaceState3D
var _ex := []
func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(OS.get_environment("LVL")))
	ms.set("_stage", 0)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m); current_scene = _m
	_t0 = Time.get_ticks_msec()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, _ex))

# how far out the lane gets, and what stopped it ("" = nothing within OUT)
func _lane(at: Vector3, yaw: float, lat: float) -> Array:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var deck := at.y + DECK
	# the ramp itself: clear at chest height from the lip to the tip?
	var lip := at + fwd * (A + 0.2) + right * lat
	var tip := at + fwd * TIP + right * lat
	var g := _ray(Vector3(tip.x, deck + 2.0, tip.z), Vector3(tip.x, deck - 6.0, tip.z))
	if g.is_empty():
		return [0.0, "no ground at the tip"]
	var py: float = (g.position as Vector3).y
	if deck - py > 3.2:
		return [0.0, "tip over a %.1f m drop" % (deck - py)]
	if py - deck > 0.6:
		return [0.0, "tip into a rise of %.1f m" % (py - deck)]
	if not _ray(Vector3(lip.x, deck + 1.1, lip.z), Vector3(tip.x, py + 1.1, tip.z)).is_empty():
		return [0.0, "the ramp hits something"]
	var prev := Vector3(tip.x, py, tip.z)
	var d := TIP
	while d < OUT:
		d += 0.5
		var pt := at + fwd * d + right * lat
		if not _ray(prev + Vector3(0, 1.0, 0), Vector3(pt.x, prev.y + 1.0, pt.z)).is_empty():
			return [d - TIP, "wall"]
		var h := _ray(Vector3(pt.x, prev.y + 1.6, pt.z), Vector3(pt.x, prev.y - 4.0, pt.z))
		if h.is_empty():
			return [d - TIP, "drop"]
		var gy: float = (h.position as Vector3).y
		if prev.y - gy > 1.2:
			return [d - TIP, "drop %.1f" % (prev.y - gy)]
		if gy - prev.y > 0.5:
			return [d - TIP, "step %.1f" % (gy - prev.y)]
		prev = Vector3(pt.x, gy, pt.z)
	return [OUT - TIP, ""]

func _score(at: Vector3, yaw: float) -> Array:
	var worst := 99.0
	var why := ""
	for lat in [-1.0, 0.0, 1.0]:
		var r := _lane(at, yaw, lat)
		if float(r[0]) < worst:
			worst = float(r[0])
			why = str(r[1])
	return [worst, why]

func _process(_d: float) -> bool:
	for b in get_nodes_in_group("bots"):
		b.queue_free()
	if _done or Time.get_ticks_msec() - _t0 < 9000 \
			or NavigationServer3D.map_get_iteration_id(get_root().get_world_3d().navigation_map) == 0 or bool(_m.get("_nav_baking")):
		return false
	_done = true
	var lvl := int(OS.get_environment("LVL"))
	var ms: Script = load("res://scripts/main.gd")
	var w3d := (_m as Node3D).get_world_3d()
	_space = w3d.direct_space_state
	var map := w3d.navigation_map
	var p := get_first_node_in_group("player") as CharacterBody3D
	_ex = [p.get_rid()]
	var start := NavigationServer3D.map_get_closest_point(map, p.global_position)
	var checks := []
	var cm := ms.get_script_constant_map()
	if OS.get_environment("CAND") != "":
		for cs in OS.get_environment("CAND").split(";"):
			var v := cs.split(",")
			checks.append(["cand", Vector3(float(v[0]), float(v[1]), float(v[2])), float(v[3]) if v.size() > 3 else null])
	else:
		if (ms.get("POD_ARRIVE") as Dictionary).has(lvl):
			var ar: Array = (ms.get("POD_ARRIVE") as Dictionary)[lvl]
			checks.append(["arrive", ar[0], float(ar[1])])
		for s in (ms.get("POD_SITES") as Dictionary).get(lvl, []):
			checks.append(["land", s[0], null])
	for c in checks:
		var at: Vector3 = c[1]
		var row := ""
		var best := -1.0
		var best_yaw := 0.0
		for i in 16:
			var yaw := float(i) * TAU / 16.0
			var s := _score(at, yaw)
			row += "%4.1f" % float(s[0])
			var cur_bonus := 0.0
			if c[2] != null:
				cur_bonus = 0.3 * cos(angle_difference(yaw, float(c[2])))
			if float(s[0]) + cur_bonus > best:
				best = float(s[0]) + cur_bonus
				best_yaw = yaw
		var line := "EXIT L%d %-6s %s" % [lvl, c[0], str(Vector3(snappedf(at.x, 0.1), snappedf(at.y, 0.01), snappedf(at.z, 0.1)))]
		if c[2] != null:
			var cur := _score(at, float(c[2]))
			var fwd := Vector3(-sin(float(c[2])), 0.0, -cos(float(c[2])))
			var tip := at + fwd * (TIP + 1.0)
			var np := NavigationServer3D.map_get_closest_point(map, tip + Vector3(0, 0.5, 0))
			var path := NavigationServer3D.map_get_path(map, np, start, true)
			var reach := not path.is_empty() and path[path.size() - 1].distance_to(start) < 2.0
			line += " yaw %.2f: clear %.1f m %s | tip on nav %.1f m off, %s | best yaw %.2f (%.1f m)" % [float(c[2]), float(cur[0]), "(" + str(cur[1]) + ")" if str(cur[1]) != "" else "", Vector2(np.x - tip.x, np.z - tip.z).length(), "joins spawn" if reach else "CUT OFF from spawn", best_yaw, best - 0.3 * cos(angle_difference(best_yaw, float(c[2])))]
		print(line)
		print("     by heading (0..15 x 22.5 deg): " + row)
	quit()
	return true
