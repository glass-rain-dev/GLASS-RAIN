extends SceneTree
# Whether the support hand goes through its gun in a reload (headless, a bare
# stage, a few seconds). GUN=key (default shotgun; one that keeps _support and
# its clock as _reload_t / _reload_time). It poses the reload at N steps (default
# 50, or U=u,u,...) with the gun's own _animate and asks of a few hundred points
# on the glove whether each is inside anything solid of the gun: for the fingers,
# the palm (and thumb), the sleeve and a loose shell in the hand (not in its
# barrel), how many are more than SKIN (default 7 mm)
# in, the deepest, and what it is in. WHO=1 says which fingers, JOINTS=1 where each
# joint is in the gun's space, in mm (x right, y up, z back). Then the wrist: the angle between the back
# of the hand and the forearm (under about 30 degrees, or it looks snapped).
# The first line, REST, is the hold itself. HURRY=u,u,... the shotgun shut early
# at each, tick by tick (the line's number is u and ten a tick). LOAD=two (default), left or right:
# the shells the shotgun is fed. TOP=1 only what is wrong. SEE=1 (windowed) also
# photographs each step from the left, the eye and under, out/clip_<gun>.png.
const Main = preload("res://scripts/main.gd")
const Hands = preload("res://scripts/hands.gd")

var _p: CharacterBody3D
var _gun: Node3D
var _f := 0
var _done := false
var _solid: Array = []       # [mesh instance, its faces, its box, its name]
var _pts: Array = []         # [node, points of it, 0 finger 1 palm 2 sleeve]
var _shots: Array[Image] = []
var _cams: Array = []

func _env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _init() -> void:
	Main._level = 8
	Main._owned = {_env("GUN", "shotgun"): true}
	Main._saved_weapon = _env("GUN", "shotgun")
	var m: Node = Main.new()
	m.call("_setup_input")
	m.free()

func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		var st := Node3D.new()
		get_root().add_child(st)
		current_scene = st
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(40.0, 1.0, 40.0)
		c.shape = s
		b.add_child(c)
		b.position.y = -0.5
		st.add_child(b)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.8, 0.7, 0.0)
		st.add_child(sun)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0.6, 0.64, 0.7)
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color(0.9, 0.93, 1.0)
		we.environment.ambient_light_energy = 0.9
		st.add_child(we)
		_p = CharacterBody3D.new()
		_p.set_script(load("res://scripts/player.gd"))
		_p.position.y = 0.02
		st.add_child(_p)
		return false
	if _done or _f < 100:
		return false
	for w in get_nodes_in_group("weapon"):
		if w.get("active"):
			_gun = w
	_gun.set("_draw_t", 10.0)
	_gun.set_physics_process(false)
	_p.set_physics_process(false)
	_gather()
	_run()
	return false

func _is_hand(mi: MeshInstance3D) -> bool:
	var mat := mi.material_override if mi.material_override != null else (mi.mesh.surface_get_material(0) if mi.mesh != null and mi.mesh.get_surface_count() > 0 else null)
	return mat in Hands._mats.values()

# What the hand brings: a loose shell.
func _held_round(n: Node) -> bool:
	var held = _gun.get("_held")
	return held is Node3D and (held as Node3D).is_ancestor_of(n)

func _gather() -> void:
	var sup: Node3D = _gun.get("_support")
	var arm: Node3D = _gun.get("_forearm")
	var pivs := []
	for f: Dictionary in _gun.get("_fingers"):
		pivs.append(f["piv"][0])
	for n in (_gun.get("_gun") as Node3D).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if sup.is_ancestor_of(mi):
			var kind := 1
			if arm.is_ancestor_of(mi):
				kind = 2
			var name := ""
			for i in pivs.size():
				if (pivs[i] as Node3D).is_ancestor_of(mi):
					kind = 0
					name = ["index", "middle", "ring", "little"][i]
			if (_gun.get("_upper") as Node3D) != null and (_gun.get("_upper") as Node3D).is_ancestor_of(mi):
				continue
			var v := PackedVector3Array()
			var seen := {}
			for q in mi.mesh.get_faces():
				var k := (q * 160.0).round()          # (a point every 6 mm)
				if not seen.has(k):
					seen[k] = true
					v.append(q)
			_pts.append([mi, v, kind, name])
			continue
		if _held_round(mi):
			_pts.append([mi, mi.mesh.get_faces(), 3, ""])
			continue
		if _is_hand(mi) or not mi.is_visible_in_tree():
			continue
		var bx := mi.mesh.get_aabb()
		if bx.size.x * bx.size.y * bx.size.z < 6e-7:     # (a screw, a pin)
			continue
		_solid.append([mi, mi.mesh.get_faces(), bx, "%s %.0fx%.0fx%.0f mm" % [mi.get_parent().name, bx.size.x * 1000.0, bx.size.y * 1000.0, bx.size.z * 1000.0]])
	print("CLIP %s: %d solids, %d points on the glove" % [_env("GUN", "shotgun"), _solid.size(), _pts.reduce(func(a: int, e: Array) -> int: return a + (e[1] as PackedVector3Array).size(), 0)])

# How far along `d` from `p` you are out of the solid, or -1: not in it.
func _out(faces: PackedVector3Array, p: Vector3, d: Vector3) -> float:
	var n := 0
	var first := INF
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var h: Variant = Geometry3D.ray_intersects_triangle(p, d, a, b, c)
		if h == null:
			continue
		if (c - a).cross(b - a).dot(d) > 0.0:
			n += 1
			first = minf(first, ((h as Vector3) - p).length())
		else:
			n -= 1
	return first if n > 0 else -1.0

func _depth(s: Array, p: Vector3) -> float:
	var d := _out(s[1], p, Vector3(0.267, 0.534, 0.802))
	if d < 0.0:
		return -1.0
	for k: Vector3 in [Vector3(1, 0.02, 0.01), Vector3(-1, 0.01, 0.02), Vector3(0.02, 1, 0.01), Vector3(0.01, -1, 0.02), Vector3(0.01, 0.02, 1), Vector3(0.02, 0.01, -1),
			Vector3(0.7, 0.7, 0.01), Vector3(-0.7, 0.7, 0.01), Vector3(0.7, -0.7, 0.01), Vector3(-0.7, -0.7, 0.01)]:
		var e := _out(s[1], p, k.normalized())
		if e < 0.0:
			return -1.0               # (a seam: not really in it)
		d = minf(d, e)
	return d

# A tick of the gun being shut early (the shotgun's _hurry).
func _shut(d: float) -> void:
	_gun.set("_hand_blend", maxf(0.0, float(_gun.get("_hand_blend")) - d))
	_gun.set("_reload_t", float(_gun.get("_reload_t")) + d)
	_gun.call("_animate", d)

func _mm(p: Vector3) -> String:
	return "(%d,%d,%d)" % [roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0)]

func _pose(u: float) -> void:
	var time := float(_gun.get("RELOAD_TWO")) if _gun.get("RELOAD_TWO") != null else maxf(float(_gun.get("_reload_time")), 1.0)
	_gun.set("_reloading", u > 0.0)
	_gun.set("_reload_time", time)
	_gun.set("_reload_t", u * time)
	if _gun.get("_to_load") != null:
		var l := _env("LOAD", "two")
		(_gun.get("_to_load") as Array)[0] = l != "right"
		(_gun.get("_to_load") as Array)[1] = l != "left"
	for q in 40:
		if _gun.get_method_argument_count("_animate") == 2:
			_gun.call("_animate", 0.016, false)
		else:
			_gun.call("_animate", 0.016)

func _run() -> void:
	_done = true
	var us: Array[float] = [0.0]
	if _env("U", "") != "":
		for s in _env("U", "").split(","):
			us.append(float(s))
	else:
		var n := int(_env("N", "50"))
		for k in n:
			us.append((k + 0.5) / n)
	var skin := float(_env("SKIN", "0.007"))
	var worst := 0.0
	var bent := 0.0
	if _env("HURRY", "") != "":
		us.clear()
		for s in _env("HURRY", "").split(","):
			for k in 10:
				us.append(float(s) + 10.0 * k)          # (the step after it is shut early, in tens)
	for u: float in us:
		if u >= 10.0:
			_shut(1.0 / 60.0)
		else:
			if _gun.get("_skip_load") != null:
				_gun.set("_skip_load", false)
				_gun.set("_hand_blend", 0.0)
			_pose(u)
			if _env("HURRY", "") != "":
				_gun.set("_mag", 1)
				_gun.set("_loaded", u >= float(_gun.get("R_IN")))
				_gun.call("_hurry")
		var many := [0, 0, 0, 0]
		var deep := [0.0, 0.0, 0.0, 0.0]
		var what := ["", "", "", ""]
		var who := {}
		var out: Transform3D = (_gun.get("_gun") as Node3D).global_transform.affine_inverse()
		for s: Array in _solid:
			if not (s[0] as Node3D).is_visible_in_tree():
				continue
			var to: Transform3D = (out * (s[0] as Node3D).global_transform).affine_inverse()
			var bx: AABB = s[2]
			for e: Array in _pts:
				if e[2] == 3 and (not (e[0] as Node3D).is_visible_in_tree() or (_gun.get("_barrels") as Node3D).is_ancestor_of(s[0])):
					continue          # (a shell going into its chamber)
				var x: Transform3D = to * (out * (e[0] as Node3D).global_transform)
				if not (x * (e[0] as MeshInstance3D).mesh.get_aabb()).intersects(bx):
					continue
				for q: Vector3 in e[1]:
					var p := x * q
					if not bx.has_point(p):
						continue
					var d := _depth(s, p)
					if d > skin:
						many[e[2]] += 1
						if e[2] == 0:
							who[e[3]] = int(who.get(e[3], 0)) + 1
						if d > deep[e[2]]:
							deep[e[2]] = d
							what[e[2]] = s[3]
		var ap: Transform3D = (_gun.get("_support") as Node3D).transform * (_gun.get("_ap0") as Transform3D)
		var k := Vector3.ZERO
		for f: Dictionary in _gun.get("_fingers"):
			k += (f["knuckle"] as Vector3) / 4.0
		var back := (ap.basis * ((_gun.get("_wrist_ap") as Vector3) - k)).normalized()
		var fore: Vector3 = ((_gun.get("_support") as Node3D).transform.basis * (_gun.get("_forearm") as Node3D).get_parent().transform.basis * (_gun.get("_forearm") as Node3D).transform.basis * (_gun.get("_fore_ap") as Vector3)).normalized()
		var ang := rad_to_deg(back.angle_to(fore))
		if u > 0.0:
			worst = maxf(worst, deep.max())
		bent = maxf(bent, ang)
		if u == 0.0 or _env("TOP", "") == "" or many[0] + many[1] + many[2] + many[3] > 0 or ang > 45.0:
			var l := "CLIP %s  wrist %2.0f deg " % ["REST " if u == 0.0 else "%.3f" % u, ang]
			for i in (4 if _gun.get("_held") != null else 3):
				l += "  %s %3d %4.1f mm %s" % [["fingers", "palm", "sleeve", "shells"][i], many[i], deep[i] * 1000.0, what[i]]
			if _env("WHO", "") != "" and many[0] > 0:
				l += "  | " + ", ".join(who.keys().map(func(k): return "%s %d" % [k, who[k]]))
			print(l)
		if _env("JOINTS", "") != "":
			for f: Dictionary in _gun.get("_fingers"):
				var js := []
				for j: Node3D in f["piv"]:
					js.append(_mm(out * j.global_position))
				print("   finger ", " ".join(js))
			print("   thumb  ", _mm(out * ((_gun.get("_fingers") as Array)[3]["thumb"] as Node3D).global_position), " ", _mm(out * ((_gun.get("_fingers") as Array)[3]["thumb_tip"] as Node3D).global_position) if (_gun.get("_fingers") as Array)[3].has("thumb_tip") else "", "  wrist ", _mm(out * _gun.get("_forearm").global_position), "  forearm ", fore.snapped(Vector3.ONE * 0.01), " hand ", back.snapped(Vector3.ONE * 0.01))
		if _env("SEE", "") != "":
			await _see()
	print("CLIP worst %.1f mm, wrist at most %.0f deg" % [worst * 1000.0, bent])
	if not _shots.is_empty():
		var w := _shots[0].get_width()
		var h := _shots[0].get_height()
		var cols := int(_env("COLS", "2"))
		var sh := Image.create(w * cols, h * ceili(_shots.size() / float(cols)), false, _shots[0].get_format())
		for i in _shots.size():
			sh.blit_rect(_shots[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
		sh.save_png("res://tools/probes/out/clip_%s.png" % (_env("GUN", "shotgun") + _env("TAG", "")))
	quit()

# One step from the eye, from the left of the gun, and from under it on the left.
func _see() -> void:
	if _cams.is_empty():
		for i in 3:
			var v := SubViewport.new()
			v.size = Vector2i(420, 300)
			v.world_3d = get_root().get_world_3d()
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			get_root().add_child(v)
			var c := Camera3D.new()
			c.near = 0.01
			c.cull_mask = (1 << 20) - 1
			c.fov = 30.0 if i == 0 else 40.0
			v.add_child(c)
			_cams.append([v, c])
	var g: Transform3D = (_gun.get("_gun") as Node3D).global_transform
	var eye: Transform3D = (_p.get("_cam") as Camera3D).global_transform
	var mid := g * Vector3(0.0, -0.02, -0.18)
	(_cams[0][1] as Camera3D).look_at_from_position(eye.origin, mid - eye.basis.x * 0.08, eye.basis.y)
	(_cams[1][1] as Camera3D).look_at_from_position(g * Vector3(-0.75, 0.05, -0.1), mid, (g.basis.y).normalized())
	(_cams[2][1] as Camera3D).look_at_from_position(g * Vector3(-0.4, -0.5, 0.25), mid, (g.basis.y).normalized())
	for i in 3:
		await RenderingServer.frame_post_draw
	var row := Image.create(1260, 300, false, Image.FORMAT_RGBA8)
	for i in 3:
		var im := (_cams[i][0] as SubViewport).get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		row.blit_rect(im, Rect2i(0, 0, 420, 300), Vector2i(i * 420, 0))
	_shots.append(row)
