extends SceneTree
# Places in the Penthouse where you see through a wall (windowed, --resolution
# 640x400; TYPHOON). From every spot GRID (9) m apart it looks all round
# (TURNS 8, PITCH -35,0,35) with only the room it stands in drawn, and the ways
# through its walls, everything else one flat magenta. Where magenta shows and a
# ray says there is a wall, a ceiling or a floor of that room there (not glass,
# nor a way through), nothing was drawn: a slit, a corner that does not meet, a
# face laid the wrong way round. Each place is printed once, by how many dots of
# the screen it shows as at its worst, and tiled on out/holes_<TAG>.png, what is
# open in yellow. SPOTS=x,y,z;... looks from there instead; ONLY=i/n a share;
# LEAST (6) dots or more; LIST (40).
const Surfaces = preload("res://scripts/surfaces.gd")
const CROP := 128
var _m: Node
var _p: Node3D
var _art: Object
var _cam: Camera3D
var _spots: Array = []
var _heads: Array = []
var _i := 0
var _step := -1
var _t0 := 0
var _found := {}            # a metre -> [dots, where, from, room, plain, marked]

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	var ms: Script = load("res://scripts/main.gd")
	ms.set("_level", 6)
	ms.set("_stage", 0)
	ms.set("_dbg_boss", "none")
	_m = load("res://main.tscn").instantiate()
	get_root().add_child(_m)
	current_scene = _m
	_t0 = Time.get_ticks_msec()

func _s() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

func _begin() -> bool:
	_p = get_first_node_in_group("player") as Node3D
	if _p == null or _s() < 5.0:
		return false
	var map := _p.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	_art = _m.get("_suite")
	for g in ["bots", "weather"]:
		for n in get_nodes_in_group(g):
			n.queue_free()
	for n in _m.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("weather.gd"):
			n.queue_free()
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = false
		elif n is GPUParticles3D or n is CPUParticles3D or n is Light3D or n is FogVolume:
			(n as Node3D).visible = false
	_art.set("_seen", PackedInt32Array())
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 0, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.5)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	(_m.get("_world_env") as WorldEnvironment).environment = env
	if _env("SPOTS", "") != "":
		for s in _env("SPOTS", "").split(";", false):
			var v := s.split(",")
			_spots.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	else:
		var g := float(_env("GRID", "9"))
		var seen := {}
		for r: RID in NavigationServer3D.map_get_regions(map):
			for q in 6000:
				var at := NavigationServer3D.region_get_random_point(r, 1, true)
				var c := Vector4i(floori(at.x / g), floori(at.y / 3.0), floori(at.z / g), _art.room_at(Vector2(at.x, at.z)))
				if at != Vector3.ZERO and not seen.has(c):
					seen[c] = true
					_spots.append(at + Vector3.UP * 1.45)
		_spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x if absf(a.x - b.x) > 0.01 else a.z < b.z)
	var only := _env("ONLY", "0/1").split("/")
	var mine: Array = []
	for q in _spots.size():
		if q % int(only[1]) == int(only[0]):
			mine.append(_spots[q])
	_spots = mine
	for y in int(_env("TURNS", "8")):
		for p in _env("PITCH", "-35,0,35").split(","):
			_heads.append(Vector2(TAU * float(y) / float(_env("TURNS", "8")), deg_to_rad(float(p))))
	_cam = Camera3D.new()
	_cam.fov = 64.0
	_cam.far = 200.0
	_m.add_child(_cam)
	_cam.make_current()
	_p.visible = false
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	root.msaa_3d = Viewport.MSAA_DISABLED
	paused = true
	print("HOLES typhoon %s: %d spots, %d looks each" % [_env("TYPHOON", "0"), _spots.size(), _heads.size()])
	return true

func _process(_d: float) -> bool:
	if _step < 0:
		if _begin():
			_step = 0
		return false
	if _i >= _spots.size() * _heads.size():
		_end()
		return true
	if _step == 0:
		var h: Vector2 = _heads[_i % _heads.size()]
		var at: Vector3 = _spots[_i / _heads.size()]
		_cam.global_transform = Transform3D(Basis.from_euler(Vector3(h.y, h.x, 0.0)), at)
		var room: int = _art.room_at(Vector2(at.x, at.z))
		var homes: Array = _art.homes
		for q in homes.size():
			(homes[q] as Node3D).visible = q == room or q > 19          # (19 is what is outside; past it, what is always drawn)
	elif _step == 2:
		_judge(root.get_texture().get_image())
		_i += 1
		_step = 0
		return false
	_step += 1
	return false

func _judge(im: Image) -> void:
	im.convert(Image.FORMAT_RGB8)
	var d := im.get_data()
	var w := im.get_width()
	var h := im.get_height()
	var from := _cam.global_position
	var room: int = _art.room_at(Vector2(from.x, from.z))
	var plan: PackedVector2Array = _art.plan_of(room)[0]
	var space := _cam.get_world_3d().direct_space_state
	var real := root.get_visible_rect().size / Vector2(w, h)         # (the camera reckons in the window's own measure, not the picture's dots)
	var here := {}
	var open := {}                               # a block of the screen -> [how many of it, one of them]
	for y in range(0, h, 2):
		var o := (y * w + y / 2 % 2) * 3 + 1
		for x in range(y / 2 % 2, w, 2):
			if d[o] == 0 and d[o - 1] == 255 and d[o + 1] == 255:
				var b := (y / 6) * 4096 + x / 6
				if open.has(b):
					open[b][0] += 4
				else:
					open[b] = [4, Vector2(float(x) + 0.5, float(y) + 0.5)]
			o += 6
	for b: int in open:
		var px: Vector2 = open[b][1]
		var way := _cam.project_ray_normal(px * real)
		var a := from
		for t in 6:
			var ray := PhysicsRayQueryParameters3D.create(a, from + way * 160.0)
			ray.hit_from_inside = false
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				break
			var p: Vector3 = hit.position
			if p.y > 12.0:
				break                             # (the lantern over the round hall)
			var at := Vector2(p.x, p.z)
			var off := INF
			for q in plan.size():
				off = minf(off, at.distance_to(Geometry2D.get_closest_point_to_segment(at, plan[q], plan[(q + 1) % plan.size()])))
			var inside := Geometry2D.is_point_in_polygon(at, plan)
			if Surfaces.at(hit.collider, hit.shape, hit.normal) == "glass" or (not inside and off > 0.35):
				break                             # (a window, or out through a door)
			if inside and off > 0.35 and p.y > 0.12 and p.y < 3.4:
				a = p + way * 0.02                  # (what stands in the room is bigger to a ray than it is drawn)
				continue
			var key := Vector3i(p.round())
			if not here.has(key):
				here[key] = [0, p, []]
			here[key][0] += int(open[b][0])
			(here[key][2] as Array).append(px)
			break
	for key: Vector3i in here:
		var n: int = here[key][0]
		if n < int(_env("LEAST", "6")) or (_found.has(key) and int(_found[key][0]) >= n):
			continue
		var mid: Vector2 = here[key][2][here[key][2].size() / 2]
		var r := Rect2i(Vector2i(mid) - Vector2i(CROP / 2, CROP / 2), Vector2i(CROP, CROP))
		r.position = r.position.clamp(Vector2i.ZERO, im.get_size() - r.size)
		var plain := im.get_region(r)
		var marked := plain.duplicate() as Image
		for px: Vector2 in here[key][2]:
			var c := Vector2i(px) - r.position
			for q in 16:
				var e := c + Vector2i(q % 4, q / 4)
				if Rect2i(Vector2i.ZERO, r.size).has_point(e):
					marked.set_pixelv(e, Color.YELLOW)
		_found[key] = [n, here[key][1], from, room, plain, marked]

func _end() -> void:
	paused = false
	var all := _found.values()
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("HOLES typhoon %s: %d places open, in %.0f s" % [_env("TYPHOON", "0"), all.size(), _s()])
	var many := mini(all.size(), int(_env("LIST", "40")))
	for q in many:
		var e: Array = all[q]
		print("HOLE %5d dots  room %2d  (%.2f, %.2f, %.2f)  seen from (%.1f, %.1f, %.1f)" % [e[0], e[3], e[1].x, e[1].y, e[1].z, e[2].x, e[2].y, e[2].z])
	if many > 0:
		var side := CROP * 2
		var sheet := Image.create(3 * (side * 2 + 8), ceili(float(many) / 3.0) * (side + 4), false, Image.FORMAT_RGB8)
		sheet.fill(Color(0.1, 0.5, 0.1))
		for q in many:
			for k in 2:
				var c := (all[q][4 + k] as Image).duplicate() as Image
				c.resize(side, side, Image.INTERPOLATE_NEAREST)
				sheet.blit_rect(c, Rect2i(0, 0, side, side), Vector2i((q % 3) * (side * 2 + 8) + k * side, q / 3 * (side + 4)))
		sheet.save_png("res://tools/probes/out/holes_%s.png" % _env("TAG", "all"))
	quit()
