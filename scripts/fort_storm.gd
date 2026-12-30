extends RefCounted
# ---------------------------------------------------------------------------
# What the typhoon has done to the Stronghold (fort_art.gd): the middle wall
# down west of its archways, its stones a way over into either yard; the ditch
# full, the valleys drowned; water off the walls; the Redoubt's bridge brought
# down, its canvas gone or going, half its lamps out. Fifteen waves and a few
# hours after they moved in. (The wood is fort_land.gd's to fell, the tents, the
# mast and the lamps fort_base.gd's, each asking `gale`.)
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const Kit = preload("res://scripts/fort_kit.gd")
const Land = preload("res://scripts/fort_land.gd")
# The breach: how high the middle wall still stands, west to east.
const GAP := Vector2(-61.0, -47.5)
const STANDS := [Vector2(-61.0, 13.9), Vector2(-60.1, 11.6), Vector2(-58.9, 9.4), Vector2(-57.7, 6.8), Vector2(-56.7, 4.6), Vector2(-56.4, 2.2),
	Vector2(-51.6, 2.2), Vector2(-51.3, 4.4), Vector2(-50.2, 6.2), Vector2(-49.2, 8.8), Vector2(-48.3, 11.4), Vector2(-47.5, 14.2)]
const RUBBLE := Vector3(-54.0, 0.0, 68.5)       # its stones' middle...
const CREST := 2.6                              # ...their top, in the gap
const OFF := Rect2(-61.0, 58.0, 14.0, 21.0)     # nobody set down here (main.gd `_pool`)
const DITCH_Y := -1.45                          # the flooded ditch (its bottom is at -2.2)
const POND_Y := -25.8                           # the water standing in the valleys: 1.4 m at the deepest on the map; the camp and the pod's grounds stay dry

var art: RefCounted
var k: Kit
var fk: RefCounted
var main: Node3D
var rng := RandomNumberGenerator.new()

func _init(owner: RefCounted) -> void:
	art = owner
	k = art.kit
	fk = art.fk
	main = art.main
	rng.seed = 6113

static func stands(u: float) -> float:
	for i in STANDS.size() - 1:
		if u < (STANDS[i + 1] as Vector2).x:
			var a: Vector2 = STANDS[i]
			var b: Vector2 = STANDS[i + 1]
			return lerpf(a.y, b.y, clampf((u - a.x) / (b.x - a.x), 0.0, 1.0))
	return (STANDS[STANDS.size() - 1] as Vector2).y

# The wall in the gap, broken off stone by stone; `s` its outer face, `thick` through.
func breach(s: Kit.Front, thick: float, tint: Color) -> void:
	const N := 20
	k.use(Kit.WALL, tint)
	k.ragged(s, GAP.x, GAP.y, 0.0, thick, stands, (GAP.y - GAP.x) / float(N))
	for i in N:
		var a := lerpf(GAP.x, GAP.y, float(i) / float(N))
		var b := lerpf(GAP.x, GAP.y, float(i + 1) / float(N))
		var y := roundf(stands((a + b) * 0.5) / Kit.COURSE) * Kit.COURSE
		fk.collide_box(Vector3(b - a, y + 0.6, thick), s.frame((a + b) * 0.5, (y - 0.6) * 0.5, -thick * 0.5), "stone")
	# what came out of it: walked on as one lump, a slope of 20 degrees down into
	# either yard, its flanks too steep for anyone
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pts.append_array([Vector3(sx * 2.3, CREST, sz * 3.0), Vector3(sx * 4.7, 0.0, sz * 10.2), Vector3(sx * 4.7, -0.3, sz * 10.2)])
	fk.collide_hull(pts, Transform3D(Basis.IDENTITY, RUBBLE), "stone")
	k.heap(RUBBLE, Vector2(6.0, 11.4), CREST + 0.08, 0.27, rng, 1.0, 0.75, 0.0, 6.0)
	# a length of its gallery and three of its merlons, come down whole
	for e: Array in [[Vector3(-52.2, 1.2, 74.2), Vector3(0.22, 0.5, -0.34), Vector3(3.2, 0.75, 1.1)], [Vector3(-56.4, 1.35, 62.6), Vector3(-0.2, -0.7, 0.3), Vector3(2.6, 0.7, 0.9)],
			[Vector3(-55.8, 0.75, 76.6), Vector3(0.5, 1.1, 0.2), Vector3(1.56, 1.15, 0.55)], [Vector3(-51.2, 0.75, 60.6), Vector3(-0.3, 0.2, 0.6), Vector3(1.56, 1.15, 0.55)],
			[Vector3(-53.6, 2.62, 68.0), Vector3(0.1, 0.3, 0.12), Vector3(1.56, 0.55, 1.15)]]:
		k.use(Kit.TRIM if (e[2] as Vector3).x > 2.0 else Kit.WALL, tint, rng.randf())
		k.box(Kit.STONE, e[2], Transform3D(Basis.from_euler(e[1] as Vector3), e[0] as Vector3), 0.05)
	art.ground.dab(Land.GRAVEL, RUBBLE.x, RUBBLE.z + 8.0, 6.5, 1.0)
	art.ground.dab(Land.GRAVEL, RUBBLE.x, RUBBLE.z - 7.0, 6.5, 1.0)

func build() -> void:
	_water()
	_bridge()
	_strewn()

func _water() -> void:
	main._wet_fn = Callable(get_script(), "wet")      # (of the script, not of this: it is let go of once the map is built)
	var water: Material = main._ty_water(Color(0.3, 0.33, 0.37), 0.9, Color(0.06, 0.066, 0.062), Color(0.15, 0.135, 0.1), 0.06)
	# the ditch, in cells over the ring round the castle: the ground hides it wherever it stands higher
	const STEP := 2.0
	var v := PackedVector3Array()
	var x := -142.0
	while x < 142.0:
		var z := -142.0
		while z < 142.0:
			var d := Land.out_past(x + STEP * 0.5, z + STEP * 0.5)
			if d > 0.3 and d < 13.5:
				v.append_array([Vector3(x, DITCH_Y, z), Vector3(x + STEP, DITCH_Y, z), Vector3(x, DITCH_Y, z + STEP),
					Vector3(x + STEP, DITCH_Y, z), Vector3(x + STEP, DITCH_Y, z + STEP), Vector3(x, DITCH_Y, z + STEP)])
			z += STEP
		x += STEP
	var nm := PackedVector3Array()
	nm.resize(v.size())
	nm.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, water)
	_laid(am, 0.0)
	# the valleys': one sheet under it all, showing wherever the ground dips below it
	var plane := PlaneMesh.new()
	Build.props(plane, {size = Vector2(560.0, 560.0), material = water})
	_laid(plane, POND_Y)
	# off the walls, clear of their galleries, onto their feet; and where the battlements are gone, over the edge
	for u: float in [-74.0, -50.0, 23.0, 50.0, 71.0]:
		main._ty_sheet(Vector3(u, 0.0, 94.95), 19.1, 5.3, rng.randf_range(1.2, 1.9), Vector3.BACK)
	for e: Array in [[-35.7, 2.6], [76.2, 2.2]]:
		main._ty_sheet(Vector3(e[0], 0.0, 94.4), 19.9, 6.4 if float(e[0]) > 0.0 else 8.6, e[1], Vector3.BACK)
	for u: float in [-14.6, 10.4]:
		main._ty_sheet(Vector3(u, 0.0, 70.4), 14.1, 4.2, rng.randf_range(1.1, 1.6), Vector3.BACK)
	for u: float in [-47.6, -12.0, 36.0]:
		main._ty_sheet(Vector3(u, 0.0, 42.4), 23.1, 0.0, rng.randf_range(1.4, 2.2), Vector3.BACK)
	# what the ditch carries: planks off the camp, branches off the wood
	var planks: Array = []
	var twigs: Array = []
	while planks.size() + twigs.size() < 110:
		var q := Vector3(rng.randf_range(-128.0, 128.0), DITCH_Y + 0.01, rng.randf_range(-40.0, 128.0))
		var d := Land.out_past(q.x, q.z)
		if d < 4.2 or d > 9.4 or (absf(q.x - Land.FORK) < 7.5 and q.z > 100.0):
			continue
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.55:
			planks.append(Transform3D(b.scaled(Vector3(rng.randf_range(0.8, 2.2), 1.0, rng.randf_range(0.7, 1.3))), q))
		else:
			twigs.append(Transform3D(b.scaled(Vector3(rng.randf_range(0.6, 1.6), 1.0, 1.0)), q))
	var plank := BoxMesh.new()
	plank.size = Vector3(1.0, 0.07, 0.26)
	main._ty_drift(plank, Color(0.22, 0.15, 0.09), planks)
	var twig := BoxMesh.new()
	twig.size = Vector3(2.2, 0.09, 0.09)
	main._ty_drift(twig, Color(0.1, 0.085, 0.07), twigs)

func _laid(mesh: Mesh, y: float) -> void:
	var mi := MeshInstance3D.new()
	Build.props(mi, {mesh = mesh, position = Vector3(0.0, y, 0.0), cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF})
	main.add_child(mi)

# How high the water stands where p is in it (main.gd `water_height`).
static func wet(p: Vector3) -> float:
	if p.y < POND_Y + 0.15:
		return POND_Y
	return DITCH_Y if p.y < DITCH_Y + 0.15 and Land.out_past(p.x, p.z) < 13.5 else -INF

# The bridge the Redoubt had thrown from the outer walk to the middle one,
# broken in two: one half on its side in the bailey, the other hung down the
# middle wall by its landing.
func _bridge() -> void:
	var on_side := Transform3D(Basis(Vector3.UP, deg_to_rad(58.0)) * Basis(Vector3.BACK, deg_to_rad(74.0)), Vector3(21.0, 1.55, 77.2))
	var hung := Transform3D(Basis(Vector3.UP, 0.05) * Basis(Vector3.RIGHT, deg_to_rad(-79.0)), Vector3(20.2, 10.4, 71.9))
	for e: Array in [[on_side, 5.1], [hung, 4.4]]:
		k.frame = e[0]
		fk.frame = e[0]
		art.camp.bridge(Vector3(0.0, 0.0, -float(e[1])), Vector3(0.0, 0.0, float(e[1])))
		k.frame = Transform3D.IDENTITY
		fk.frame = Transform3D.IDENTITY

# Sheet iron, boards and canvas, where the wind has let go of them.
func _strewn() -> void:
	for i in 34:
		var in_yard := i < 22
		var x := rng.randf_range(-80.0, 80.0) if in_yard else rng.randf_range(-48.0, 40.0)
		var z := (rng.randf_range(75.0, 85.0) if i % 2 == 0 else rng.randf_range(44.0, 64.0)) if in_yard else rng.randf_range(138.0, 170.0)
		if in_yard and i % 2 == 1:
			x *= 0.7
		var p := Land.on(x, z, 0.05)
		k.cell(p)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, rng.randf_range(-0.06, 0.06)))
		if i % 3 == 0:
			k.of(8.0, rng.randf())
			k.col = Color(0.36, 0.33, 0.30)
			k.box(Kit.MASON, Vector3(1.9, 0.04, 0.85), Transform3D(turn, p), 0.0)
		else:
			k.of(7.0, rng.randf())
			k.col = Color(0.33, 0.29, 0.23)
			for j in 2:
				k.box(Kit.MASON, Vector3(rng.randf_range(1.2, 2.6), 0.05, 0.2), Transform3D(turn * Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), p + Vector3(rng.randf_range(-0.5, 0.5), 0.02 * float(j), rng.randf_range(-0.4, 0.4))), 0.004)

func let_go() -> void:
	art = null
	k = null
	fk = null
	main = null
