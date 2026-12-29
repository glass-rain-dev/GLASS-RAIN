extends Node
# ---------------------------------------------------------------------------
# The storm and the Rooftops.
#
# As a typhoon (2026-12-01, asked for: "many of the walkways should be washed out
# but it should still be navigable") the block is built with all of it done:
# roof_art.gd builds the four bridges washed out (A to B, B to C, D to E's upper
# storey, G to H; the ramps and the three left, each short a length of its rail,
# still reach every roof, and a sprinting jump clears any of the four gaps), the
# loft's water tower down on its side, Jubilee's board hung forward off its
# posts and half the signs dark. Here (`whole`) the three low roofs stand
# flooded, their water going over the edges into the street, and planks and tin
# lie strewn over everything.
#
# On the plain block (`begin`, from main.gd storm_up_live as THE RAIN calls the
# storm up at the end of Egret's scene; 2026-12-07, asked for: "when rain turns
# the weather up, the rooftops map itself visibly takes damage to become a rough
# approximation of the typhoon map ... visually communicate that it's this
# moment of intensification that sets the typhoon maps in motion") it takes its
# first blows there and then, over about twenty seconds. The signs short out,
# half of them for good; the low roofs fill, puddles running into one, and pour
# off their edges; the typhoon's litter blows in from upwind; the four bridges
# shudder and break, nearest you first, their middles gone into the gap (never
# one you stand on: it waits for you to step off), and the three lose their
# length of rail; Jubilee's board tips forward; and the water tower groans,
# topples and crashes onto its roof. What each comes to is the typhoon's own
# piece, so the block ends as a near copy of it. What will break is built as
# pieces of its own (roof_art.gd `live`), and the navmesh is baked again once it
# is all down.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Fx = preload("res://scripts/fx.gd")
const Sfx = preload("res://scripts/sfx.gd")
const RoofArt = preload("res://scripts/roof_art.gd")
const WATER = preload("res://scripts/roof_flood.gdshader")
const FALL = preload("res://scripts/roof_fall.gdshader")
const BUILT := 1 << 18         # weather.gd BUILT_LAYER: what the storm's cover map sees (the rain stops on it)
const POOL_Y := 11.07          # the water on the low roofs (their kerbs stand 4 cm over it)
const POOLS := ["G", "H", "F"]
# where it goes over: which of those, the way out, where along that side, and how
# far the cornice under it stands out
const OVER := [["G", Vector2(0.0, 1.0), -36.0], ["G", Vector2(-1.0, 0.0), 58.0], ["G", Vector2(0.0, -1.0), -37.0],
	["H", Vector2(0.0, 1.0), 1.0], ["H", Vector2(0.0, 1.0), 11.0], ["H", Vector2(0.0, -1.0), 2.8],
	["F", Vector2(1.0, 0.0), 46.0], ["F", Vector2(0.0, 1.0), 50.0], ["F", Vector2(0.0, -1.0), 51.0]]
const TOWER := Vector3(48.0, 11.0, 50.0)       # the loft's water tower
const TIP := 38.0                              # how far Jubilee's board goes over

var main                          # main.gd
var art: RoofArt
var on := false                   # the storm has started on the plain block
var over := false                 # ...and is done with it
var t := 0.0
var todo: Array = []              # [time, Callable], in time order
var bits: Array = []              # what is moving now, each a Dictionary with its "kind"
var _litter: Array = []           # [size, at, tin, rot_deg, tower]
var _falls: Array = []            # [foot, way out, width]
var _water: ShaderMaterial
var _fall_mat: ShaderMaterial
var _wet := Vector2.ZERO          # how wet it was, and is to be

func _init(owner_: Node3D, of: RoofArt) -> void:
	main = owner_
	art = of
	_plan()

# The typhoon's, all of it, while the block is still being laid.
func whole() -> void:
	for q in POOLS.size():
		_pool_full(q, [])
	for f: Array in _falls:
		_sheet(f)
	for b: Array in _litter:
		art.kit.place = int(b[4]) * 4 + 1
		art.kit.small = true
		art.stuff.litter(b[0], b[1], b[3], b[2])
	art.kit.small = false

func _process(delta: float) -> void:
	if on and not over:
		_tick(delta)
	if (over or art.gale) and art.boards != null:
		_stutter(delta)

# Where the water goes over and what is strewn where: the same every time, for
# the typhoon's block and for the plain one as it is torn.
func _plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7272
	for e: Array in OVER:
		var r: Array = RoofArt.ROOFS[e[0]]
		var out: Vector2 = e[1]
		var foot := Vector3(float(r[0]) + out.x * float(r[2]) * 0.5, POOL_Y, float(r[1]) + out.y * float(r[3]) * 0.5)
		if out.x == 0.0:
			foot.x = e[2]
		else:
			foot.z = e[2]
		_falls.append([foot, Vector3(out.x, 0.0, out.y), rng.randf_range(1.5, 2.5)])
	var roofs := ["A", "B", "C", "D", "E", "I", "J", "K", "G", "H", "F", "L", "M"]
	var tower := {"A": 1, "B": 2, "C": 3, "D": 4, "E": 5, "F": 6, "G": 7, "H": 8, "I": 9, "J": 10, "K": 11, "L": 12, "M": 13}
	for q in 52:
		var n: String = roofs[q % roofs.size()]
		var at := Vector3.ZERO
		for k in 8:
			at = _spot(n, rng)
			if _clear(Vector2(at.x, at.z), 0.7):
				break
		at.y = POOL_Y + 0.02 if n in POOLS else at.y + 0.06
		var rot := Vector3(rng.randf_range(-3.0, 3.0), rng.randf() * 360.0, rng.randf_range(-3.0, 3.0))
		if q % 3 == 0:
			_litter.append([Vector3(1.7, 0.025, 0.95), at, true, rot, tower[n]])
		else:
			_litter.append([Vector3(rng.randf_range(1.6, 2.8), 0.045, 0.22), at, false, rot, tower[n]])

func _spot(n: String, rng: RandomNumberGenerator) -> Vector3:
	if n == "L":
		var s := rng.randf_range(2.0, 24.0)
		return RoofArt.on_wedge(s, rng.randf_range(-1.0, 1.0) * lerpf(5.6, 0.9, s / 27.0))
	if n == "M":
		return RoofArt.on_drum(rng.randf() * 360.0, sqrt(rng.randf()) * 8.8)
	var r: Array = RoofArt.ROOFS[n]
	return Vector3(float(r[0]) + rng.randf_range(-1.0, 1.0) * (float(r[2]) * 0.5 - 1.2), r[4], float(r[1]) + rng.randf_range(-1.0, 1.0) * (float(r[3]) * 0.5 - 1.2))

func _clear(p: Vector2, r: float) -> bool:
	for s: Array in art.stuff.stands:
		var d := (p - (s[0] as Vector2)).rotated(float(s[3]))
		if absf(d.x) < float(s[1]) + r and absf(d.y) < float(s[2]) + r:
			return false
	return true

# ---- the water ----

func _of(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	art.dress(m)
	var g: Vector3 = main._gale_dir()
	m.set_shader_parameter("wind", Vector2(g.x, g.z))
	m.set_shader_parameter("rain", 1.0)
	return m

func _pool_size(q: int) -> Rect2:
	var r: Array = RoofArt.ROOFS[POOLS[q]]
	return Rect2(float(r[0]) - float(r[2]) * 0.5, float(r[1]) - float(r[3]) * 0.5, r[2], r[3])

# A low roof under water.
func _pool_full(q: int, puddles: Array) -> void:
	for m: Node in puddles:
		m.queue_free()
	if _water == null:
		_water = _of(WATER)
		art.boards_seen_in(_water)
	var r := _pool_size(q).grow(-0.27)
	var plane := PlaneMesh.new()
	Build.props(plane, {size = r.size, material = _water})
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = plane, position = Vector3(r.get_center().x, POOL_Y, r.get_center().y), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	main.add_child(mi)
	if on:
		mi.layers |= BUILT
	main.set("_flood_y", POOL_Y)           # (wet steps on the low roofs, inside them only: the bridges and ramps at 11 are dry)
	var rects: Array = main.get("_flood_rects")
	rects.append(_pool_size(q))

# It filling: four puddles, one to a quarter of it, spreading till they meet,
# then the one sheet in their place.
func _pool(q: int) -> void:
	if _water == null:
		_water = _of(WATER)
		art.boards_seen_in(_water)
	var r := _pool_size(q).grow(-0.27)
	var plane := PlaneMesh.new()
	Build.props(plane, {size = Vector2.ONE, material = _water})
	var mis := []
	var ends := []
	for i in 4:
		var c := r.position + r.size * Vector2(0.25 if i % 2 == 0 else 0.75, 0.25 if i < 2 else 0.75)
		c += Vector2(RoofArt.ty_hash(Vector3(c.x, 1.0, c.y)) - 0.5, RoofArt.ty_hash(Vector3(c.y, 2.0, c.x)) - 0.5) * 3.0
		var half := r.size * 0.25 + Vector2.ONE * 1.8
		var lo := (c - half).max(r.position)
		var hi := (c + half).min(r.end)
		var mi := MeshInstance3D.new()
		Build.props(mi, {mesh = plane, position = Vector3((lo.x + hi.x) * 0.5, POOL_Y - 0.004 * float(i + 1), (lo.y + hi.y) * 0.5),
			scale = Vector3(0.02, 1.0, 0.02), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
		main.add_child(mi)
		mis.append(mi)
		ends.append(hi - lo)
	bits.append({"kind": "pool", "i": q, "mis": mis, "ends": ends, "t": 0.0, "len": 7.5})

# Water going over a roof's edge: up over the kerb, out, and down as anything
# falls, the gale leaning on it, till it is mist.
func _sheet(f: Array) -> MeshInstance3D:
	if _fall_mat == null:
		_fall_mat = _of(FALL)
	var out: Vector3 = f[1]
	var across := Vector3.UP.cross(out)
	var gale: Vector3 = main._gale_dir()
	var w: float = f[2]
	var rows: Array = [[-1.1, 0.004, -0.62, 0.0], [-0.36, 0.012, -0.22, 0.45], [-0.27, 0.052, -0.17, 0.9], [0.28, 0.055, 0.0, 1.0]]
	for q in 16:
		var s := pow(float(q + 1) / 16.0, 1.25) * 2.7
		rows.append([0.28 + 1.7 * s, 0.055 - 4.9 * s * s, s, 1.0])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for q in rows.size():
		var e: Array = rows[q]
		var s := maxf(e[2], 0.0)
		var at := out * float(e[0]) + Vector3.UP * float(e[1]) + gale * 0.55 * s * s
		var next: Array = rows[mini(q + 1, rows.size() - 1)]
		var last: Array = rows[maxi(q - 1, 0)]
		var d := out * (float(next[0]) - float(last[0])) + Vector3.UP * (float(next[1]) - float(last[1]))
		var nn := d.cross(across).normalized()
		if nn.dot(out + Vector3.UP * 0.2) < 0.0:
			nn = -nn
		var spread := w * (1.0 + 0.16 * s)
		for i in 5:
			var x := float(i) / 4.0
			v.append(at + across * (x - 0.5) * spread)
			n.append(nn)
			uv.append(Vector2(x * w, e[2]))
			c.append(Color(x, 0.0, 0.0, e[3]))
		if q > 0:
			for i in 4:
				var k := (q - 1) * 5 + i
				ix.append_array(PackedInt32Array([k, k + 1, k + 5, k + 1, k + 6, k + 5]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.surface_set_material(0, _fall_mat)
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = am, position = f[0], cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	main.add_child(mi)
	return mi

func _sheet_starts(f: Array) -> void:
	var mi := _sheet(f)
	mi.set_instance_shader_parameter("run", -0.7)
	bits.append({"kind": "sheet", "mi": mi, "t": 0.0})

# ---- the plain block, torn ----

func _at(when: float, c: Callable) -> void:
	var i := 0
	while i < todo.size() and float(todo[i][0]) <= when:
		i += 1
	todo.insert(i, [when, c])

# `was` and `now`: the storm's state before and after.
func begin(was: int, now: int) -> void:
	if on:
		return
	on = true
	_wet = Vector2(RoofArt.RAIN[clampi(was, 0, 4)], RoofArt.RAIN[clampi(now, 0, 4)])
	var pl := _you()
	var pp := pl.global_position if pl != null else Vector3.ZERO
	# the power: every sign stutters as the strike comes through the block
	for s: Dictionary in art.boards.signs:
		if not s["swing"]:
			_at(randf_range(0.15, 3.2), _short.bind(s))
	# the water: the low roofs fill, and pour off their edges
	for q in POOLS.size():
		_at(0.8 + 1.1 * float(q), _pool.bind(q))
	for q in _falls.size():                       # (three to a roof, in POOLS' order)
		_at(0.8 + 1.1 * floorf(float(q) / 3.0) + 5.5 + randf() * 1.4, _sheet_starts.bind(_falls[q]))
	# what it tears loose, blown in over the block from upwind
	for q in _litter.size():
		_at(1.5 + 15.0 * float(q) / float(_litter.size()) + randf() * 0.8, _blow.bind(_litter[q]))
	# the bridges: the washed-out ones go nearest you first, and a length of rail off each of the rest
	var washed := art.bridges.filter(func(b: Dictionary) -> bool: return b["fate"] == "washed")
	washed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["at"] as Vector3).distance_to(pp) < (b["at"] as Vector3).distance_to(pp))
	for q in washed.size():
		_at(1.8 + 2.8 * float(q), _wash.bind(washed[q]))
	var torn := art.bridges.filter(func(b: Dictionary) -> bool: return b["fate"] == "torn")
	for q in torn.size():
		_at(3.2 + 2.8 * float(q), _tear_rail.bind(torn[q]))
	if not art.boards.hinge.is_empty():
		_at(3.6, _tip)
	if not art.tower.is_empty():
		_at(2.4 + 2.8 * float(washed.size()), _topple)

func _tick(delta: float) -> void:
	t += delta
	art.wet(lerpf(_wet.x, _wet.y, clampf(t / 9.0, 0.0, 1.0)))
	while not todo.is_empty() and float(todo[0][0]) <= t:
		var c: Callable = todo.pop_front()[1]
		c.call()
	var i := bits.size() - 1
	while i >= 0:
		if not _bit(bits[i], delta):
			bits.remove_at(i)
		i -= 1
	if todo.is_empty() and bits.is_empty():
		over = true
		art.wet(_wet.y)
		main._bake_nav()                  # (the bridges as they are now)

func _you() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D

func _shake(at: Vector3, reach: float, most: float) -> void:
	var pl := _you()
	if pl != null and pl.has_method("add_shake"):
		pl.call("add_shake", clampf(1.0 - pl.global_position.distance_to(at) / reach, 0.0, 1.0) * most)

# What is built in the storm is the storm's to rain on.
func _piece(build: Callable) -> void:
	var p := art.piece(build)
	_built(p["pivot"])

func _built(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers |= BUILT

func _drop(p: Dictionary) -> void:
	for k in ["pivot", "body"]:
		if is_instance_valid(p.get(k)):
			(p[k] as Node).queue_free()

# One moving thing a frame; false when it is done.
func _bit(b: Dictionary, delta: float) -> bool:
	b["t"] = float(b["t"]) + delta
	var u: float = b["t"]
	match b["kind"]:
		"sign":
			var s: Dictionary = b["s"]
			if u >= float(b["len"]):
				if s["dark"]:
					_dead(s)
				else:
					art.boards.power(s, 1.0)
				return false
			b["flip"] = float(b["flip"]) - delta
			if float(b["flip"]) <= 0.0:
				b["flip"] = randf_range(0.03, 0.12)
				var lit := randf() < 0.45
				art.boards.power(s, randf_range(0.6, 1.08) if lit else 0.03)
				if s["dark"] and lit and randf() < 0.5:
					Fx.impact(get_tree().current_scene, (s["pos"] as Vector3) + (s["out"] as Vector3) * 0.2, s["out"], s["col"], 0.6, false, false)
		"pool":
			var f := clampf(u / float(b["len"]), 0.0, 1.0)
			var k := 1.0 - (1.0 - f) * (1.0 - f)
			var mis: Array = b["mis"]
			for q in mis.size():
				var e: Vector2 = b["ends"][q]
				(mis[q] as Node3D).scale = Vector3(maxf(e.x * k, 0.02), 1.0, maxf(e.y * k, 0.02))
			if f >= 1.0:
				_pool_full(int(b["i"]), mis)
				return false
		"sheet":
			(b["mi"] as MeshInstance3D).set_instance_shader_parameter("run", u - 0.7)
			return u < 4.0
		"blow":
			var n: Node3D = b["n"]
			var to: Transform3D = b["to"]
			var f := clampf(u / float(b["len"]), 0.0, 1.0)
			var at := (b["from"] as Vector3).lerp(to.origin, f) + Vector3.UP * sin(PI * f) * 1.6
			n.transform = Transform3D(Basis(b["axis"] as Vector3, (1.0 - f) * float(b["spins"]) * TAU) * to.basis, at)
			if f >= 1.0:
				n.transform = to
				_built(n)
				return false
		"fall":
			var n: Node3D = b["n"]
			var v: Vector3 = b["v"]
			v.y -= 14.0 * delta
			b["v"] = v
			n.position += v * delta
			var w: Vector3 = b["w"]
			if w.length() > 0.01:
				n.basis = (Basis(w.normalized(), w.length() * delta) * n.basis).orthonormalized()
			if n.position.y <= float(b["floor"]):
				# down: is there still something under it, where it drifted to?
				var hit := _under(n.position + Vector3.UP * 1.0, 2.0)
				if hit.is_empty():
					b["floor"] = -INF
				else:
					var x := n.basis.x
					n.transform = Transform3D(Basis(Vector3.UP, atan2(-x.z, x.x)), Vector3(n.position.x, (hit.position as Vector3).y + float(b["lie"]), n.position.z))
					_built(n)
					return false
			if n.position.y < -46.0 or u > 9.0:
				n.queue_free()
				return false
		"shake":
			var pv: Node3D = b["piece"]["pivot"]
			if not is_instance_valid(pv):
				return false
			if u >= float(b["len"]):
				pv.position = b["rest"]
				pv.rotation = Vector3.ZERO
				(b["then"] as Callable).call()
				return false
			var a: float = b["amp"]
			pv.position = (b["rest"] as Vector3) + Vector3(randf_range(-a, a), randf_range(-a, a) * 1.5, randf_range(-a, a))
			pv.rotation = Vector3(randf_range(-a, a), 0.0, randf_range(-a, a)) * 0.2
		"tip":
			return _tipping(b, u)
		"topple":
			var pv: Node3D = art.tower["pivot"]
			if u < 1.3:
				pv.basis = Basis(Vector3.BACK, deg_to_rad(randf_range(0.0, 1.8) * u / 1.3))
				return true
			if not b["freed"]:
				b["freed"] = true
				if is_instance_valid(art.tower["body"]):
					(art.tower["body"] as Node).queue_free()
				Sfx.play_3d(main, TOWER + Vector3(-1.3, 1.0, 0.0), "rt_snap", 4.0, 0.7, 26.0)   # (its legs going)
			# a rod toppling: quicker the further over it is
			b["w"] = float(b["w"]) + 2.4 * sin(float(b["ang"]) + 0.08) * delta
			b["ang"] = float(b["ang"]) + float(b["w"]) * delta
			if float(b["ang"]) >= deg_to_rad(79.0):
				_crash()
				return false
			pv.basis = Basis(Vector3.BACK, float(b["ang"]))     # (+ about z: over to the west, -x)
	return true

func _under(from: Vector3, reach: float) -> Dictionary:
	return main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, 1))

# ---- the signs ----

# One shorting: it stutters, sparks, and goes out or comes back.
func _short(s: Dictionary) -> void:
	bits.append({"kind": "sign", "s": s, "t": 0.0, "len": randf_range(0.7, 1.5), "flip": 0.0})
	if s["dark"]:
		Sfx.play_3d(main, s["pos"], "rt_short", 2.0, randf_range(0.9, 1.1), 14.0)

# ...out for good, as the typhoon's dark ones are.
func _dead(s: Dictionary) -> void:
	art.boards.power(s, 0.0)
	if is_instance_valid(s["light"]):
		(s["light"] as Node).queue_free()
	s["light"] = null

# What is still lit runs off a generator in a gale: now and then it dips.
func _stutter(delta: float) -> void:
	for s: Dictionary in art.boards.signs:
		if s["dark"]:
			continue
		var next := float(s.get("next", randf_range(2.0, 12.0))) - delta
		if next < 0.0 and next > -float(s.get("dip", 0.2)):
			art.boards.power(s, randf_range(0.25, 0.85))
		elif next <= -float(s.get("dip", 0.2)):
			art.boards.power(s, 1.0)
			next = randf_range(5.0, 17.0)
			s["dip"] = randf_range(0.06, 0.4)
		s["next"] = next

# Jubilee's board: it shudders on its posts, goes over forward, and hangs there.
func _tip() -> void:
	var s: Dictionary = art.boards.signs[1]
	Sfx.play_3d(main, s["pos"], "rt_groan", 4.0, 1.35, 24.0)
	_short(s)
	(art.boards.hinge["body"] as StaticBody3D).collision_layer = 0       # (nothing to be struck by while it goes)
	bits.append({"kind": "tip", "t": 0.0, "hit": false})

func _tipping(b: Dictionary, u: float) -> bool:
	var pv: Node3D = art.boards.hinge["pivot"]
	var axis: Vector3 = art.boards.hinge["axis"]
	var at: Vector3 = art.boards.signs[1]["pos"]
	var deg := TIP
	if u < 0.35:
		deg = randf_range(-1.5, 1.5)
	elif u < 1.0:
		deg = (TIP + 6.0) * pow((u - 0.35) / 0.65, 2.0)
	elif u < 2.4:
		if not b["hit"]:
			b["hit"] = true
			Sfx.play_3d(main, at, "impact", 4.0, 0.6, 22.0)
			_shake(at, 30.0, 0.08)
		deg = TIP + 6.0 * cos((u - 1.0) * 11.0) * exp(-(u - 1.0) * 3.5)
	pv.basis = Basis(axis, deg_to_rad(deg))
	if u < 2.4:
		return true
	(art.boards.hinge["body"] as StaticBody3D).collision_layer = 1
	art.boards.hung(TIP)
	return false

# ---- what blows, and what falls ----

# A plank or a sheet of tin blown in from upwind, tumbling, onto where the
# typhoon's lies.
func _blow(b: Array) -> void:
	var rot: Vector3 = b[3]
	var to := Transform3D(Basis.from_euler(rot * (PI / 180.0)), b[1])
	var from := to.origin - (main._gale_dir() as Vector3) * randf_range(14.0, 26.0) + Vector3(randf_range(-3.0, 3.0), randf_range(3.0, 7.0), randf_range(-3.0, 3.0))
	var n := art.bit(art.stuff.litter.bind(b[0], b[1], Vector3.ZERO, b[2], true))
	n.position = from
	main.add_child(n)
	bits.append({"kind": "blow", "n": n, "from": from, "to": to, "t": 0.0, "len": from.distance_to(to.origin) / randf_range(10.0, 15.0),
		"axis": Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)).normalized(), "spins": randf_range(1.5, 4.0)})

# Something let go of, falling: onto whatever is under it, or into the gap. Its
# thin side is y (laid flat when it lands, `lie` its middle over the floor).
func _fall(n: Node3D, xf: Transform3D, lie: float, v: Vector3, spin: Vector3) -> void:
	n.transform = xf
	main.add_child(n)
	var floor_ := -INF
	var hit := _under(xf.origin + Vector3.DOWN * 0.6, 40.0)
	if not hit.is_empty():
		floor_ = (hit.position as Vector3).y + lie
	bits.append({"kind": "fall", "n": n, "v": v, "w": spin, "t": 0.0, "floor": floor_, "lie": lie})

# Splinters thrown off a breaking plank.
func _splinters(at: Vector3, amount := 22) -> void:
	var bm := BoxMesh.new()
	Build.props(bm, {size = Vector3(0.05, 0.05, 0.45), material = Build.mat({albedo_color = Color(0.34, 0.275, 0.21), roughness = 0.95})})
	var p := CPUParticles3D.new()
	Build.props(p, {mesh = bm, amount = amount, lifetime = 2.2, one_shot = true, explosiveness = 0.92, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 0.6, direction = Vector3.UP, spread = 75.0,
		gravity = Vector3(0.0, -14.0, 0.0) + (main._gale_dir() as Vector3) * 3.0, initial_velocity_min = 2.0, initial_velocity_max = 7.0,
		particle_flag_rotate_y = true, angle_min = -180.0, angle_max = 180.0, angular_velocity_min = -360.0, angular_velocity_max = 360.0,
		position = at})
	main.add_child(p)
	p.emitting = true             # (once it is in the tree: before, it costs ~30 ms)
	get_tree().create_timer(2.6, false).timeout.connect(p.queue_free)

# Water thrown up where the tank came down in it.
func _spray(at: Vector3) -> void:
	var bm := BoxMesh.new()
	Build.props(bm, {size = Vector3(0.07, 0.07, 0.07), material = Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED,
		albedo_color = Color(0.62, 0.68, 0.76, 0.55), transparency = BaseMaterial3D.TRANSPARENCY_ALPHA})})
	var p := CPUParticles3D.new()
	Build.props(p, {mesh = bm, amount = 70, lifetime = 1.6, one_shot = true, explosiveness = 0.95, local_coords = false,
		emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE, emission_sphere_radius = 2.0, direction = Vector3.UP, spread = 55.0,
		gravity = Vector3(0.0, -14.0, 0.0), initial_velocity_min = 3.0, initial_velocity_max = 9.0, position = at})
	main.add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(p.queue_free)

# ---- the bridges ----

func _on(br: Dictionary) -> bool:
	var pl := _you()
	if pl == null:
		return false
	var half := Vector2(float(br["len"]) * 0.5 + 1.5, 2.8) if br["x"] else Vector2(2.8, float(br["len"]) * 0.5 + 1.5)
	var d := pl.global_position - (br["at"] as Vector3)
	return absf(d.x) < half.x and absf(d.z) < half.y and absf(d.y) < 3.0

# One washed out: it shudders, then its middle goes into the gap (never from
# under you: it waits for you to step off).
func _wash(br: Dictionary) -> void:
	if _on(br):
		_at(t + 1.0, _wash.bind(br))
		return
	Sfx.play_3d(main, br["at"], "rt_snap", 6.0, randf_range(0.92, 1.05), 26.0)
	bits.append({"kind": "shake", "piece": br["piece"], "rest": (br["piece"]["pivot"] as Node3D).position, "t": 0.0, "len": 0.55,
		"amp": 0.05, "then": _break.bind(br)})

func _break(br: Dictionary) -> void:
	_drop(br["piece"])
	var c: Vector3 = br["at"]
	var ln: float = br["len"]
	var along: bool = br["x"]
	_piece(art.stuff.washed.bind(c, ln, along))
	# its middle, in lengths of deck and rail, down into the gap (two of each are
	# made, and drawn over again)
	var ax := Vector3.RIGHT if along else Vector3.BACK
	var side := Vector3.BACK if along else Vector3.RIGHT
	var turn := Basis.IDENTITY if along else Basis(Vector3.UP, -PI * 0.5)
	var span := ln - 5.6
	var n := maxi(2, int(span / 1.6))
	var one := span / float(n) * 0.94
	var decks: Array = []
	var rails: Array = []
	for q in 2:
		decks.append(art.bit(art.stuff.deck_bit.bind(one, roundi(c.x * 7.0) + q)))
		rails.append(art.bit(art.stuff.rail_bit.bind(one, c + ax * float(q) * 1.9)))
	for q in n:
		var at := c + ax * ((float(q) + 0.5) / float(n) - 0.5) * span
		var push := Vector3(randf_range(-0.8, 0.8), randf_range(-1.0, 0.6), randf_range(-0.8, 0.8)) + (main._gale_dir() as Vector3) * 0.8
		var spin := Vector3(randf_range(-2.5, 2.5), randf_range(-1.0, 1.0), randf_range(-2.5, 2.5))
		_fall((decks[q % 2] as Node3D).duplicate(), Transform3D(turn, at), 0.5, push, spin)
		for s: float in [1.0, -1.0]:
			if randf() < 0.6:
				_fall((rails[q % 2] as Node3D).duplicate(), Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), at + side * 1.22 * s + Vector3.UP * 0.52), 0.08, push + side * s * 0.6, spin * 1.4)
	for m: Node in decks + rails:
		m.free()
	for s: float in [1.0, -1.0]:
		_splinters(c + ax * s * span * 0.5, 22)
	_shake(c, 40.0, 0.12)

# A length of a bridge's rail torn off and away on the wind.
func _tear_rail(br: Dictionary) -> void:
	_drop(br["piece"])
	var c: Vector3 = br["at"]
	var along: bool = br["x"]
	var gap := RoofArt.gap_at(c, br["len"])
	_piece(art.stuff.bridge.bind(c, br["len"], along, true, gap, br["lap"]))
	var ax := Vector3.RIGHT if along else Vector3.BACK
	var side := Vector3.BACK if along else Vector3.RIGHT
	var turn := Basis.IDENTITY if along else Basis(Vector3.UP, -PI * 0.5)
	var at := c + side * 1.22 + Vector3.UP * 0.52 + ax * gap
	_fall(art.bit(art.stuff.rail_bit.bind(3.8, at)), Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), at), 0.08,
		(main._gale_dir() as Vector3) * randf_range(5.0, 8.0) + side * 2.0 + Vector3.UP * 3.0,
		Vector3(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0), randf_range(-3.0, 3.0)))
	Sfx.play_3d(main, at, "rt_snap", 0.0, 1.25, 20.0)
	_splinters(at, 10)

# ---- the loft's water tower ----

# A groan, its legs shudder, and over it goes (never onto you).
func _topple() -> void:
	var pl := _you()
	if pl != null and Rect2(34.0, 42.0, 15.0, 16.0).has_point(Vector2(pl.global_position.x, pl.global_position.z)) and absf(pl.global_position.y - 12.0) < 5.0:
		_at(t + 1.5, _topple)
		return
	Sfx.play_3d(main, TOWER + Vector3.UP * 4.0, "rt_groan", 6.0, 0.9, 30.0)
	bits.append({"kind": "topple", "t": 0.0, "ang": deg_to_rad(1.0), "w": 0.0, "freed": false})

func _crash() -> void:
	_drop(art.tower)
	_piece(art.stuff.fallen_tower.bind(TOWER))
	var tank := TOWER + Vector3(-3.6, 1.2, 1.2)
	Fx.rubble(get_tree().current_scene, tank, 1.6, Color(0.36, 0.30, 0.24))
	_spray(tank + Vector3.DOWN * 1.0)
	Sfx.play_3d(main, tank, "pod_impact", 4.0, 0.75, 40.0)
	_shake(tank, 45.0, 0.3)
