extends SceneTree
# A map's floor from above, as it plays (headless): what is solid at a knee
# (grey) and at a chest (black), what hangs under 2.9 m over it (rust), where
# the navmesh lies (green; blue where it is a piece with no road to HUB), the
# garrison's spots by kind, and the pods' ground. LVL (default 6), TYPHOON, Y the
# floor's height (default 0), RECT=x0,z0,x1,z1 (default the Penthouse), SCALE
# dots a metre (default 12), HUB=x,y,z. out/plan_L<n>[t]_<Y>.png, north up, a tick
# at the edges every 10 m. Prints every spot that is not on the navmesh or is
# under a metre from something solid, and how far off each is.
# Spots: rifle yellow, runner orange, brute red, sentry cyan, sniper blue, warden
# violet, artillery brown, signalman pink, field white.
const HUES := {"rifle": Color(1.0, 0.9, 0.1), "runner": Color(1.0, 0.55, 0.0), "brute": Color(1.0, 0.1, 0.1), "sentry": Color(0.1, 0.95, 1.0),
	"sniper": Color(0.25, 0.4, 1.0), "warden": Color(0.75, 0.3, 1.0), "artillery": Color(0.6, 0.35, 0.1), "signalman": Color(1.0, 0.5, 0.8), "field": Color(1.0, 1.0, 1.0)}
var _m: Node
var _t := 0.0

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", int(_env("LVL", "6")))
	ms.set("_stage", 3)
	ms.set("_dbg_boss", "none")
	ms.set("_debug_run", true)
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m

func _process(d: float) -> bool:
	var map := get_root().get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	_t += d
	if _t < 1.0:
		return false
	for b in get_nodes_in_group("bots") + get_nodes_in_group("player"):
		b.free()
	_t = -INF
	_draw(map)
	return true

func _draw(map: RID) -> void:
	var y0 := float(_env("Y", "0"))
	var r := _env("RECT", "-52,-37,52,37").split(",")
	var sc := float(_env("SCALE", "12"))
	var lo := Vector2(float(r[0]), float(r[1]))
	var hi := Vector2(float(r[2]), float(r[3]))
	var n := Vector2i(int((hi.x - lo.x) * sc), int((hi.y - lo.y) * sc))
	var im := Image.create(n.x, n.y, false, Image.FORMAT_RGB8)
	var space: PhysicsDirectSpaceState3D = _m.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN)
	var hub := Vector3.INF
	if _env("HUB", "") != "":
		var h := _env("HUB", "").split(",")
		hub = Vector3(float(h[0]), float(h[1]), float(h[2]))
	var joined := {}
	for py in n.y:
		for px in n.x:
			var p := Vector3(lo.x + (float(px) + 0.5) / sc, y0, lo.y + (float(py) + 0.5) / sc)
			var near := NavigationServer3D.map_get_closest_point(map, p + Vector3(0.0, 0.1, 0.0))
			var on := Vector2(near.x - p.x, near.z - p.z).length() < 0.05 and absf(near.y - y0) < 0.75
			var c := Color(0.32, 0.31, 0.30)
			if on:
				c = Color(0.36, 0.55, 0.36)
				if hub != Vector3.INF:
					var k := Vector2i(px / 12, py / 12)
					if not joined.has(k):
						var way := NavigationServer3D.map_get_path(map, hub, near, true)
						joined[k] = not way.is_empty() and way[-1].distance_to(near) < 0.8
					if not joined[k]:
						c = Color(0.25, 0.4, 0.9)
			# (down through it from 2.9 m: the first thing met, and whether it starts in one)
			ray.from = p + Vector3(0.0, 2.9, 0.0)
			ray.to = p + Vector3(0.0, 0.32, 0.0)
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				var top := float((hit["position"] as Vector3).y) - y0
				if top > 1.0:
					# is it there at a chest too, or only over your head?
					ray.from = p + Vector3(0.0, 1.45, 0.0)
					var low := space.intersect_ray(ray)
					c = Color(0.05, 0.05, 0.06) if not low.is_empty() and float((low["position"] as Vector3).y) - y0 > 1.0 else Color(0.62, 0.36, 0.22)
				else:
					c = Color(0.55, 0.55, 0.58)
			im.set_pixel(px, py, c)
	for k in range(ceili(lo.x / 10.0), floori(hi.x / 10.0) + 1):
		im.fill_rect(Rect2i(int((float(k) * 10.0 - lo.x) * sc) - 1, 0, 3, 14 if k != 0 else 30), Color.RED)
	for k in range(ceili(lo.y / 10.0), floori(hi.y / 10.0) + 1):
		im.fill_rect(Rect2i(0, int((float(k) * 10.0 - lo.y) * sc) - 1, 14 if k != 0 else 30, 3), Color.RED)
	var pools: Dictionary = _m.get("_pools")
	var ball := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 2.3
	ball.shape = cap
	for kind: String in pools:
		for s: Vector3 in pools[kind]:
			var at := Vector2i(int((s.x - lo.x) * sc), int((s.z - lo.y) * sc))
			for q in range(-5, 6):
				for w in range(-5, 6):
					var o := at + Vector2i(q, w)
					if q * q + w * w < 26 and o.x >= 0 and o.y >= 0 and o.x < n.x and o.y < n.y and absf(s.y - 1.0 - y0) < 1.5:
						im.set_pixelv(o, HUES.get(kind, Color.MAGENTA) if q * q + w * w < 15 else Color.BLACK)
			var foot := NavigationServer3D.map_get_closest_point(map, s - Vector3(0.0, 0.9, 0.0))
			ball.transform = Transform3D(Basis.IDENTITY, foot + Vector3(0.0, 1.32, 0.0))
			var off := Vector2(foot.x - s.x, foot.z - s.z).length()
			if off > 0.3 or absf(foot.y - s.y + 1.0) > 1.2:
				print("PLAN %s at %.1f %.1f %.1f is %.1f m off the navmesh" % [kind, s.x, s.y, s.z, off])
			elif not space.intersect_shape(ball, 1).is_empty():
				print("PLAN %s at %.1f %.1f %.1f stands against something" % [kind, s.x, s.y, s.z])
	var ms: Script = _m.get_script()
	var lvl := int(_env("LVL", "6"))
	var sites: Array = (ms.get("POD_SITES") as Dictionary).get(lvl, []).duplicate()
	if (ms.get("POD_ARRIVE") as Dictionary).has(lvl):
		sites.append(ms.get("POD_ARRIVE")[lvl])
	for s: Array in sites:
		for a in 720:
			var o := Vector2i(int(((s[0] as Vector3).x + cos(float(a) / 720.0 * TAU) * 4.2 - lo.x) * sc), int(((s[0] as Vector3).z + sin(float(a) / 720.0 * TAU) * 4.2 - lo.y) * sc))
			if Rect2i(Vector2i.ZERO, n).has_point(o):
				im.set_pixelv(o, Color(1.0, 0.0, 1.0))
	var name := "plan_L%d%s_%s" % [lvl, "t" if ms.get("_typhoon") else "", str(snappedf(y0, 0.1))]
	im.save_png("res://tools/probes/out/%s.png" % name)
	print("PLAN out/%s.png, %d x %d" % [name, n.x, n.y])
