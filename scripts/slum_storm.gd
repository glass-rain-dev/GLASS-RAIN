extends RefCounted
# ---------------------------------------------------------------------------
# THE SLUMS in the typhoon. The hill drains into the bottom of it, and the
# bottom of it has gone under: the street, the shops, the scrapyard and every
# one of the lowest ways stand chest deep (slum.gd DEEP_Y), and the valley to
# the south is a lake. Water comes down the steps cut in the bank and off the
# roofs, a good few of which have gone altogether (slum.gd leaves them off:
# what was under them is open, its rafters across it). Everything that floats is
# going round the houses. You come in at the top, on the pitch, and what holds
# the place holds the dry levels.
# ---------------------------------------------------------------------------
const Plan = preload("res://scripts/slum_plan.gd")
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const WATER = preload("res://scripts/slum_flood.gdshader")

const H := Plan.HALF
const FALLS := 22            # sheets of water, at most
const SPRAYS := 6            # ...and how many of them throw it up, and are heard
const ADRIFT := 100          # and whole things going round on the flood
const LITTER := 330          # ...and the small stuff between them

var slum: RefCounted
var game: Node3D
var kit: Kit
var flood := 1.4
var rng := RandomNumberGenerator.new()

func _init(of: RefCounted, sd: int) -> void:
	slum = of
	game = of.game
	kit = of.kit
	rng.seed = sd
	flood = of.DEEP_Y

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func go() -> void:
	_water()
	_rafters()
	_falls()
	_steps()
	_afloat()

# One sheet of it, under everything and away over the valley.
func _water() -> void:
	var m: ShaderMaterial = kit.own(WATER)
	m.render_priority = -20          # (first of all that is seen through: smoke and rain are laid over it, never under)
	var plane := PlaneMesh.new()
	plane.size = Vector2(700.0, 700.0)
	plane.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0.0, flood, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)
	game.set("_flood_y", flood)
	game.set("_wade", true)           # (and it hobbles you: player.gd WADING)

# What is left over a room with its roof gone: the poles that held it, some
# down at one end, and a sheet of iron that caught on them.
func _rafters() -> void:
	for z: String in slum.bare:
		var cells: Array = slum.plan.rooms[z]
		for c: Plan.Cell in cells:
			var q := Plan.quad(c.i, c.j)
			var y := (c.lo + 2.0) * H - 0.12
			for k in 3:
				if rng.randf() < 0.3:
					continue
				var u := (float(k) + 0.5) / 3.0 + f(-0.08, 0.08)
				var a: Vector2 = q[0].lerp(q[1], u)
				var b: Vector2 = q[3].lerp(q[2], u + f(-0.06, 0.06))
				var low := rng.randf() < 0.22
				kit.beam(Vector3(a.x, y, a.y), Vector3(b.x, y - (1.25 if low else 0.0), b.y) if not low else Vector3(a.x, y, a.y).lerp(Vector3(b.x, y - 1.6, b.y), 0.8), 0.07, 0.09, Shacks.WOODS[rng.randi() % Shacks.WOODS.size()], Kit.BOARD, 0.9)
			if rng.randf() < 0.45:
				var m := Plan.middle(c.i, c.j)
				var turn := f(0.0, TAU)
				kit.sheet(Vector3(m.x + f(-0.8, 0.8), y + 0.1, m.y + f(-0.8, 0.8)), Vector3(cos(turn), f(-0.35, 0.35), sin(turn)) * f(1.6, 2.4), Vector3(f(-0.2, 0.2), 1.0, f(-0.2, 0.2)).normalized(), 0.9, Color("8f8a80"), Kit.TIN, 0.9)

# Water off the edge of a roof into a way beside it, and off a way into the one below.
func _falls() -> void:
	var found := []
	for c: Plan.Cell in slum.plan.cells:
		if c.dir >= 0 or c.zone != "":
			continue
		var key := Vector2i(c.i, c.j)
		var y: float = c.lo * H
		var here = slum.span_at(c.i, c.j, y + 1.0)
		if here == null:
			continue
		var base := maxf(y, flood)
		for d in 4:
			var nb: Vector2i = key + Plan.STEP[d]
			var e: Array = slum.side(c.i, c.j, d)
			var out := Vector3(e[2].x, 0.0, e[2].y)
			var m: Vector2 = (e[0] as Vector2).lerp(e[1], f(0.35, 0.65))
			var wide := minf((e[0] as Vector2).distance_to(e[1]) * 0.7, f(0.8, 1.7))
			if here.y1 > 500.0 and c.to[d] == null:
				# off the roof there, if it stands over this and is open to the sky
				var top: float = slum.top(nb.x, nb.y)
				if top > base + 1.9 and top < base + 9.0 and slum.span_at(nb.x, nb.y, y + 1.0) == null:
					found.append([Vector3(m.x, 0.0, m.y) - out * 0.3, top - 0.05, base, wide, -out, top - base])
			if y > flood + 1.2 and c.to[d] == null and slum.top(nb.x, nb.y) < y - 1.5 and here.y1 > 500.0:
				# over the edge of this one, down to whatever is under it
				var foot := maxf(slum.top(nb.x, nb.y), flood)
				found.append([Vector3(m.x, 0.0, m.y) + out * 0.24, y - 0.02, foot, wide, out, y - foot + 2.0])
	# the longest and widest apart of them
	for k in found.size():
		var o := rng.randi_range(k, found.size() - 1)
		var t: Array = found[k]
		found[k] = found[o]
		found[o] = t
	var up := []
	for w: Array in found:
		if up.size() >= FALLS:
			break
		var ok := true
		for p: Vector3 in up:
			if p.distance_to(w[0]) < 5.0:
				ok = false
				break
		if not ok:
			continue
		game.call("_ty_sheet", w[0], w[1], w[2], w[3], w[4])
		if up.size() < SPRAYS:
			game.call("_br_ty_spray", w[0], w[3], w[4], w[2], -7.0)
		up.append(w[0])

# Down the steps cut in the bank.
func _steps() -> void:
	var sh := Shader.new()
	sh.code = game.get("RUN_SHADER")
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("deep", Color(0.075, 0.06, 0.042))
	mat.set_shader_parameter("silt", Color(0.24, 0.19, 0.135))
	mat.set_shader_parameter("speed", 3.4)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for c: Plan.Cell in slum.plan.cells:
		if c.dir < 0 or c.layer != 0 or c.hi * H < flood + 0.5 or (c.i >= 26 or (c.i >= 8 and c.i <= 20 and c.j >= 12)):
			continue
		var q := Plan.quad(c.i, c.j)
		var fl: Vector2 = q[(c.dir + 3) % 4]
		var fr: Vector2 = q[(c.dir + 2) % 4]
		var hl: Vector2 = q[c.dir]
		var hr: Vector2 = q[(c.dir + 1) % 4]
		var y0: float = c.lo * H + 0.07
		var y1: float = c.hi * H + 0.07
		var half := fl.distance_to(fr) * 0.33
		var a := Vector3(hl.x + hr.x, 0.0, hl.y + hr.y) * 0.5 + Vector3.UP * y1
		var b := Vector3(fl.x + fr.x, 0.0, fl.y + fr.y) * 0.5 + Vector3.UP * y0
		var down := (b - a)
		var flat := Vector3(down.x, 0.0, down.z).normalized()
		var side := flat.cross(Vector3.UP)
		var col := Color(flat.x * 0.5 + 0.5, half / 8.0, flat.z * 0.5 + 0.5)
		var len := down.length()
		var from := f(3.0, 30.0)
		var v := [a - side * half, a + side * half, b + side * half, b - side * half]
		var uv := [Vector2(-half, 5.0 + from), Vector2(half, 5.0 + from), Vector2(half, 5.0 + from + len), Vector2(-half, 5.0 + from + len)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(col)
			st.set_uv(uv[k])
			st.set_normal(Vector3.UP)
			st.add_vertex(v[k])
		n += 1
	if n == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)

# Everything that floats.
func _afloat() -> void:
	var low := []
	for c: Plan.Cell in slum.plan.cells:
		if c.lo < 0.1 and c.layer == 0 and c.dir < 0:
			low.append(Plan.middle(c.i, c.j))
	for k in LITTER:
		var p := Vector2(f(-40.0, 40.0), f(25.0, 39.0)) if k % 3 == 0 else (Vector2(f(-32.0, 29.0), f(13.0, 23.6)) if k % 3 == 1 else (low[rng.randi() % low.size()] as Vector2) + Vector2(f(-1.1, 1.1), f(-1.1, 1.1)))
		var at := Vector3(p.x, flood + 0.01, p.y)
		var t := Basis(Vector3.UP, f(0.0, TAU))
		var s := f(0.7, 1.4)
		kit.adrift = rng.randf()
		match k % 7:
			0, 3: kit.box(Vector3(1.1 * s, 0.03, 0.17), Transform3D(t, at), Color("6b5a44"), Kit.BOARD, 0.9)
			1, 4: kit.rod(at - t.x * 0.12, at + t.x * 0.12, 0.036, [Color("8fb3bd"), Color("a8c4a0"), Color("c9ccc6")][k / 7 % 3], Kit.PLASTIC, 0.3)
			2: kit.box(Vector3(0.36, 0.24, 0.28) * s, Transform3D(t * Basis(Vector3.RIGHT, f(-0.3, 0.3)), at), Color("8a6f4c"), Kit.CARD, 0.9)
			5: kit.box(Vector3(0.28, 0.008, 0.2) * Vector3(s, 1.0, s), Transform3D(t, at), Color("b8b4a6"), Kit.CARD, 0.6)
			6: kit.box(Vector3(0.34, 0.2, 0.24), Transform3D(t * Basis(Vector3.BACK, f(-0.4, 0.4)), at), Color("9c3a30"), Kit.PLASTIC, 0.6)
	# and whole things of theirs, some of them the right way up
	var stuff = slum.stuff
	for k in ADRIFT:
		var p: Vector2 = Vector2(f(-37.0, 37.0), f(25.6, 38.4)) if k % 3 == 0 else (low[rng.randi() % low.size()] as Vector2) + Vector2(f(-0.6, 0.6), f(-0.6, 0.6))
		var x := Transform3D(Basis(Vector3.UP, f(0.0, TAU)) * Basis.from_euler(Vector3(f(-0.13, 0.13), 0.0, f(-0.13, 0.13))), Vector3(p.x, flood, p.y))
		kit.adrift = rng.randf()
		match k % 10:
			0, 5: stuff.pallet(x.translated(Vector3.DOWN * 0.07))
			1, 6:
				var s := f(0.45, 0.75)
				stuff.crate(x.translated(Vector3.DOWN * s * 0.6), s)
			2: stuff.drum(x.translated(Vector3.DOWN * 0.3), Color(-1.0, 0.0, 0.0), true)
			3, 8: stuff.chair(x.translated(Vector3.DOWN * 0.22), Color(-1.0, 0.0, 0.0), true)
			4: stuff.tyres(x.translated(Vector3.DOWN * 0.11), 1)
			7: stuff.sacks(x.translated(Vector3.DOWN * 0.24), rng.randi_range(2, 4))
			9:
				kit.box(Vector3(0.95, 0.15, 1.9), x, Color("a89a8c"), Kit.CLOTH, 1.0)
	kit.adrift = -1.0

