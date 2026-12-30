extends SceneTree
# Faces fighting for the same place, as you see them (windowed, --audio-driver
# Dummy, --resolution 640x400): any map, whatever its walls are laid with
# (`zfight.gd` knows only FortKit's boxes). LVL is booted with no garrison, no
# weather and the world's clock stopped, and from every spot it looks round
# (TURNS headings, default 8, at each of PITCH, default -28,4 degrees), draws
# what it sees, moves the eye HAIR (0.3) mm and draws it again. A wall is the
# same twice; two faces in one plane flip. SPOTS=x,y,z;... or every navmesh
# point GRID (default 9) m apart; ONLY=i/n the i-th of n shares of them (from
# 0), to split it over several runs. It prints each patch that flipped (where on
# the screen, how much of it, and what is solid there), the same place once, and
# tiles a crop of each, in the order they are listed, left to right, COLS (4) to
# a row, on out/flick_<TAG>.png: as it is, and with what flipped in yellow.
# BARE=1 takes the screen's reflections and the bloom away first: on a map full
# of polished things they hop about by themselves, and what is left is faces.
var _ms: Script
var _p: Node3D
var _cam: Camera3D
var _spots: Array = []
var _heads: Array = []
var _i := 0
var _step := -1
var _at := Transform3D.IDENTITY
var _first: Image
var _t0 := 0
var _found := {}           # [metre cell] -> [share, where, line]
const BLOCK := 10
const CROP := 112

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	_ms = load("res://scripts/main.gd")
	_ms.set("_level", int(_env("LVL", "2")))
	_ms.set("_stage", int(_env("STG", "0")))
	_ms.set("_dbg_boss", "none")
	var m: Node = load("res://main.tscn").instantiate()
	get_root().add_child(m)
	current_scene = m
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
	# (the Penthouse's reflections are taken in its first few hundred frames: until they are, its polished things change by themselves)
	var su: Variant = current_scene.get("_suite")
	if su != null and is_instance_valid(su.life) and su.life._eye != null:
		return false
	if su != null and is_instance_valid(su):
		su._seen = PackedInt32Array()          # (and every room of it is drawn: paused, it would go on drawing what is seen from where you came in)
		for n: Node3D in su.homes:
			n.visible = true
	for g in ["bots", "weather"]:
		for n in get_nodes_in_group(g):
			n.queue_free()
	for n in current_scene.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s != null and s.resource_path.ends_with("weather.gd"):
			n.queue_free()
		elif n is CanvasLayer:
			(n as CanvasLayer).visible = false
		elif n is GPUParticles3D or n is CPUParticles3D:
			(n as Node3D).visible = false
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
				var c := Vector3i((at / g).floor())
				if at != Vector3.ZERO and not seen.has(c):
					seen[c] = true
					_spots.append(at + Vector3.UP * 1.5)
		_spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x if absf(a.x - b.x) > 0.01 else a.z < b.z)
	var only := _env("ONLY", "0/1").split("/")
	var mine: Array = []
	for q in _spots.size():
		if q % int(only[1]) == int(only[0]):
			mine.append(_spots[q])
	_spots = mine
	for y in int(_env("TURNS", "8")):
		for p in _env("PITCH", "-28,4").split(","):
			_heads.append(Vector2(TAU * float(y) / float(_env("TURNS", "8")), deg_to_rad(float(p))))
	_cam = Camera3D.new()
	_cam.fov = 64.0
	_cam.far = 900.0
	current_scene.add_child(_cam)
	_cam.current = true
	for c in _p.find_children("*", "Camera3D", true, false):
		(c as Camera3D).current = false
	_cam.make_current()
	_p.visible = false
	var we: Variant = current_scene.get("_world_env")
	if _env("BARE", "") == "1" and we is WorldEnvironment:
		(we as WorldEnvironment).environment.ssr_enabled = false
		(we as WorldEnvironment).environment.glow_enabled = false
	paused = true
	Engine.time_scale = 0.0
	print("FLICKER L%s: %d spots, %d looks each" % [_env("LVL", "2"), _spots.size(), _heads.size()])
	return true

func _process(_d: float) -> bool:
	if _step < 0:
		if _begin():
			_step = 0
		return false
	var n := _spots.size() * _heads.size()
	if _i >= n:
		_end()
		return true
	match _step:
		0:
			var h: Vector2 = _heads[_i % _heads.size()]
			_at = Transform3D(Basis.from_euler(Vector3(h.y, h.x, 0.0)), _spots[_i / _heads.size()])
			_cam.global_transform = _at
		2:
			_first = get_root().get_texture().get_image()
			_cam.global_transform = _at.translated_local(Vector3(0.7, 0.7, 0.0) * float(_env("HAIR", "0.3")) * 0.001)
		4:
			_judge(get_root().get_texture().get_image())
			_i += 1
			_step = 0
			return false
	_step += 1
	return false

func _judge(now: Image) -> void:
	_first.convert(Image.FORMAT_L8)
	var pic := now.duplicate() as Image
	now.convert(Image.FORMAT_L8)
	var a := _first.get_data()
	var b := now.get_data()
	var w := now.get_width()
	var h := now.get_height()
	var bw := w / BLOCK
	var hits := PackedInt32Array()
	hits.resize(bw * (h / BLOCK + 1))
	var any := false
	if a == b:
		return
	for y in h:
		var row := y * w
		if a.slice(row, row + w) == b.slice(row, row + w):
			continue
		for x in w:
			if absi(a[row + x] - b[row + x]) > 9:
				hits[(y / BLOCK) * bw + mini(x / BLOCK, bw - 1)] += 1
				any = true
	if not any:
		return
	for q in hits.size():
		if hits[q] < BLOCK * BLOCK / 6:
			continue
		var px := Vector2(float(q % bw) + 0.5, float(q / bw) + 0.5) * float(BLOCK)
		var real := get_root().get_visible_rect().size / Vector2(w, h)         # (the camera reckons in the window's own measure, not the picture's dots)
		var from := _cam.project_ray_origin(px * real)
		var dir := _cam.project_ray_normal(px * real)
		var ray := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0)
		var hit := _cam.get_world_3d().direct_space_state.intersect_ray(ray)
		var where: Vector3 = hit.position if not hit.is_empty() else from + dir * 300.0
		var key := Vector3i((where / 1.5).round())
		var share := float(hits[q]) / float(BLOCK * BLOCK)
		if not _found.has(key) or float(_found[key][0]) < share:
			var r := Rect2i(Vector2i(px) - Vector2i(CROP / 2, CROP / 2), Vector2i(CROP, CROP))
			r.position = r.position.clamp(Vector2i.ZERO, pic.get_size() - r.size)
			var plain := pic.get_region(r)
			plain.convert(Image.FORMAT_RGB8)
			var marked := plain.duplicate() as Image
			for cy in CROP:
				for cx in CROP:
					var o := (r.position.y + cy) * w + r.position.x + cx
					if absi(a[o] - b[o]) > 9:
						marked.set_pixel(cx, cy, Color.YELLOW)
			_found[key] = [share, where, "seen from (%.1f, %.1f, %.1f)%s" % [from.x, from.y, from.z, "" if not hit.is_empty() else ", nothing solid there"], plain, marked]

func _end() -> void:
	paused = false
	Engine.time_scale = 1.0
	var all := _found.values()
	all.sort_custom(func(m: Array, n: Array) -> bool: return m[0] > n[0])
	print("FLICKER L%s: %d places flip, in %.0f s" % [_env("LVL", "2"), all.size(), _s()])
	for q in mini(all.size(), int(_env("LIST", "40"))):
		var e: Array = all[q]
		print("FLICKER   %3.0f%%  (%.1f, %.1f, %.1f)  %s" % [float(e[0]) * 100.0, e[1].x, e[1].y, e[1].z, e[2]])
	var cols := int(_env("COLS", "4"))
	var many := mini(all.size(), int(_env("LIST", "40")))
	if many > 0:
		var side := CROP * 2
		var sheet := Image.create(cols * (side * 2 + 8), ceili(float(many) / float(cols)) * (side + 4), false, Image.FORMAT_RGB8)
		sheet.fill(Color.MAGENTA)
		for q in many:
			for z in 2:
				var pic: Image = all[q][3 + z]
				pic.resize(side, side, Image.INTERPOLATE_NEAREST)
				sheet.blit_rect(pic, Rect2i(0, 0, side, side), Vector2i((q % cols) * (side * 2 + 8) + z * side, (q / cols) * (side + 4)))
		sheet.save_png("res://tools/probes/out/flick_%s.png" % _env("TAG", "sheet"))
	quit()
