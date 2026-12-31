extends "res://scripts/fort_base.gd"
# ---------------------------------------------------------------------------
# One night's stop in the Homestead's house (home_art.gd). The column stood, it
# got dark, and whoever was not left with the vehicles came in out of the cold:
# a fire in the old hearth and another on the living room's floor, bedrolls
# round them, the owners' furniture broken up to burn, a map and a set on the
# dining table, bulbs on a wire from the nearest carrier. Nothing is dug, bagged
# or built, and nobody means to be here tomorrow.
# What it is made of is mostly the Stronghold's (fort_base.gd). In the typhoon
# they have run for the walls and left it: the wire is dead, the snow is in.
# ---------------------------------------------------------------------------
const House = preload("res://scripts/home_house.gd")
const Road = preload("res://scripts/home_land.gd")
const Snow = preload("res://scripts/home_kit.gd")
const BLANKETS := [Color(0.24, 0.235, 0.185), Color(0.165, 0.175, 0.150), Color(0.30, 0.255, 0.175), Color(0.19, 0.165, 0.130)]
const HOT := Color(1.0, 0.66, 0.34)

var w: Snow                    # the kit again, for the snow and the logs
var _open := 0.45              # how open to the sky what is being laid lies

func _init(owner: RefCounted) -> void:
	super(owner)
	w = art.kit
	rng.seed = 5120

func steel(kind: int, c := Color.WHITE, chance := 0.3, open := 1.0) -> void:
	super(kind, c, chance, open * _open)

func mason(kind: float, c: Color, chance := 0.5, open := 1.0) -> void:
	super(kind, c, chance, open * _open)

func cloth(kind: int, c: Color, chance := 0.5, open := 1.0) -> void:
	super(kind, c, chance, open * _open)

func build() -> void:
	_living()
	_mess()
	_galley()
	_hall()
	_upstairs()
	_porch()
	_yard()
	_open = 0.45

# ---- what a man carries ----

func bedroll(xf: Transform3D, slept := true) -> void:
	k.cell(xf.origin)
	var c: Color = BLANKETS[rng.randi() % 4] * rng.randf_range(1.05, 1.4)
	if not slept:
		cloth(CANVAS, c, rng.randf())
		k.cyl(C, 0.13, 0.13, 0.56, xf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.13, 0.0)), 12)
		return
	k.small = true
	steel(RUBBER, Color.WHITE, 0.4)
	k.box(S, Vector3(0.62, 0.014, 1.95), xf.translated_local(Vector3(0.0, 0.009, 0.0)), 0.0)
	k.small = false
	cloth(CANVAS, c, rng.randf())
	var sd := rng.randf() * 90.0
	var back := rng.randf_range(0.25, 0.7)          # (how far down it was thrown open)
	var rows: Array = []
	for j in 13:
		var v := float(j) / 12.0
		var row := PackedVector3Array()
		var hw := lerpf(0.35, 0.25, smoothstep(0.3, 1.0, v))
		for i in 9:
			var u := float(i) / 8.0 * 2.0 - 1.0
			var y := 0.115 * pow(maxf(1.0 - pow(absf(u), 3.0), 0.0), 0.6) * smoothstep(0.0, 0.06, v) * smoothstep(1.0, 0.94, v)
			y *= 0.72 + 0.8 * Snow.soft(u * 2.0 + sd, v * 7.0)
			y += 0.09 * exp(-pow((v - back * 0.5 - 0.12 * u) / 0.07, 2.0)) * (1.0 - u * u)
			row.append(xf * Vector3(u * hw + 0.03 * Snow.soft(v * 6.0, sd), maxf(y, 0.0) + 0.012, (v - 0.5) * 1.9))
		rows.append(row)
	_drape(rows, 0.2)

# A soft thing stood up: its sections from the floor, each [height, half across, half deep, how far forward].
func _stuffed(xf: Transform3D, secs: Array, square := 3.2) -> void:
	const N := 14
	var rows: Array = []
	for e: Array in secs:
		var row := PackedVector3Array()
		for i in N + 1:
			var a := -TAU * float(i) / float(N)
			var c := cos(a)
			var s := sin(a)
			var r := pow(pow(absf(c), square) + pow(absf(s), square), -1.0 / square)
			var p := Vector3(c * r * float(e[1]), e[0], s * r * float(e[2]) + float(e[3]))
			row.append(xf * (p + Vector3(0.0, 0.0, 0.018 * Snow.soft(p.x * 9.0 + xf.origin.x * 3.0, float(e[0]) * 9.0))))
		rows.append(row)
	w.grid(C, rows)

func pack(xf: Transform3D) -> void:
	k.cell(xf.origin)
	var c: Color = DUCK * rng.randf_range(0.80, 1.12)
	var o := xf * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.0)), Vector3.ZERO)
	cloth(CANVAS, c, rng.randf())
	_stuffed(o, [[0.0, 0.02, 0.02, 0.0], [0.005, 0.15, 0.085, 0.0], [0.05, 0.19, 0.125, 0.012], [0.18, 0.195, 0.135, 0.018], [0.32, 0.18, 0.12, 0.01], [0.42, 0.155, 0.10, 0.0]])
	cloth(CANVAS, c * 0.86, rng.randf())
	_stuffed(o, [[0.35, 0.183, 0.128, 0.022], [0.40, 0.186, 0.130, 0.018], [0.455, 0.165, 0.108, 0.004], [0.475, 0.09, 0.06, 0.0], [0.478, 0.01, 0.01, 0.0]])
	cloth(CANVAS, c * 0.94, rng.randf())
	_stuffed(o, [[0.05, 0.02, 0.02, 0.15], [0.055, 0.10, 0.04, 0.15], [0.12, 0.115, 0.055, 0.152], [0.21, 0.105, 0.045, 0.145], [0.235, 0.02, 0.01, 0.14]])
	k.small = true
	steel(STUFF, Color(0.055, 0.050, 0.040), 0.4)
	for s: float in [-0.075, 0.075]:
		k.box(S, Vector3(0.022, 0.20, 0.008), o * Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(s, 0.31, 0.156)), 0.0)
		k.tube(S, PackedVector3Array([o * Vector3(s * 1.2, 0.42, -0.10), o * Vector3(s * 1.7, 0.34, -0.19), o * Vector3(s * 1.9, 0.16, -0.18), o * Vector3(s * 1.7, 0.03, -0.10)]), 0.014, -1.0, 4)
	k.small = false
	if rng.randf() < 0.6:
		cloth(CANVAS, (BLANKETS[rng.randi() % 4] as Color) * 1.15, rng.randf())
		k.cyl(C, 0.070, 0.070, 0.44, o * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.535, 0.0)), 11)

# A carbine from its butt at a to its muzzle toward b.
func rifle(a: Vector3, b: Vector3) -> void:
	k.small = true
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	var o := Transform3D(Basis(x, z.cross(x), z), a)
	steel(PAINT, Color(0.055, 0.056, 0.054), 0.25)
	k.box(S, Vector3(0.042, 0.115, 0.22), o.translated_local(Vector3(0.0, -0.015, 0.11)), 0.0)
	k.box(S, Vector3(0.036, 0.040, 0.10), o.translated_local(Vector3(0.0, 0.01, 0.26)), 0.0)
	k.box(S, Vector3(0.042, 0.072, 0.27), o.translated_local(Vector3(0.0, 0.0, 0.42)), 0.0)
	k.box(S, Vector3(0.028, 0.17, 0.06), o * Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0.0, -0.11, 0.46)), 0.0)
	k.box(S, Vector3(0.034, 0.10, 0.04), o * Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.0, -0.08, 0.33)), 0.0)
	k.box(S, Vector3(0.048, 0.056, 0.23), o.translated_local(Vector3(0.0, 0.004, 0.67)), 0.0)
	k.rod(S, o * Vector3(0.0, 0.006, 0.78), o * Vector3(0.0, 0.006, 0.98), 0.011, -1.0, 5)
	k.box(S, Vector3(0.010, 0.035, 0.012), o.translated_local(Vector3(0.0, 0.035, 0.80)), 0.0)
	k.small = false

# Three of them stood together.
func piled(p: Vector3, turn := 0.0) -> void:
	k.cell(p)
	for i in 3:
		var a := turn + TAU * float(i) / 3.0
		rifle(p + Vector3(cos(a) * 0.36, 0.02, sin(a) * 0.36), p + Vector3(-cos(a) * 0.05, 0.96, -sin(a) * 0.05))

func boots(xf: Transform3D) -> void:
	k.small = true
	for s: float in [-0.075, 0.08]:
		var o := xf * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3(s, 0.0, rng.randf_range(-0.04, 0.04)))
		steel(STUFF, Color(0.062, 0.052, 0.042), 0.5)
		k.box(S, Vector3(0.10, 0.085, 0.28), o.translated_local(Vector3(0.0, 0.05, 0.03)), 0.02)
		k.box(S, Vector3(0.10, 0.20, 0.13), o * Transform3D(Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1)), Vector3(0.0, 0.18, -0.045)), 0.02)
	k.small = false

func tins(p: Vector3, n: int, r := 0.5) -> void:
	k.cell(p)
	k.small = true
	for i in n:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a), 0.0, sin(a)) * r * sqrt(rng.randf())
		var lie := rng.randf() < 0.35
		steel(GALV, Color(0.42, 0.42, 0.40) if rng.randf() < 0.6 else Color(0.30, 0.31, 0.22), 0.35)
		k.cyl(S, 0.042, 0.042, 0.10, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI * 0.5 if lie else 0.0), q + Vector3(0.0, 0.042 if lie else 0.05, 0.0)), 9)
	k.small = false

func mug(p: Vector3) -> void:
	k.small = true
	steel(PAINT, Color(0.30, 0.32, 0.30), 0.35)
	k.cyl(S, 0.042, 0.038, 0.085, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.043, 0.0)), 10)
	k.small = false

# A paraffin lantern; `on` its light.
func lantern(p: Vector3, on := true, reach := 8.0, much := 1.6) -> void:
	k.cell(p)
	k.small = true
	steel(PAINT, Color(0.15, 0.16, 0.13), 0.4)
	k.turned(S, PackedVector2Array([Vector2(0.085, 0.0), Vector2(0.085, 0.05), Vector2(0.045, 0.085), Vector2(0.050, 0.10)]), Transform3D(Basis.IDENTITY, p), 11)
	k.turned(S, PackedVector2Array([Vector2(0.058, 0.0), Vector2(0.062, 0.02), Vector2(0.030, 0.06), Vector2(0.030, 0.09)]), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.225, 0.0)), 11)
	steel(LENS, HOT, 1.0 if on else 0.0, 1.0)
	k.turned(S, PackedVector2Array([Vector2(0.040, 0.0), Vector2(0.056, 0.05), Vector2(0.052, 0.10), Vector2(0.036, 0.135)]), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.095, 0.0)), 11)
	steel(GALV, Color(0.35, 0.35, 0.35), 0.4)
	for s: float in [-0.075, 0.075]:
		k.rod(S, p + Vector3(s, 0.05, 0.0), p + Vector3(s, 0.27, 0.0), 0.005, -1.0, 4)
	k.tube(S, PackedVector3Array([p + Vector3(-0.075, 0.27, 0.0), p + Vector3(-0.05, 0.37, 0.02), p + Vector3(0.05, 0.37, 0.02), p + Vector3(0.075, 0.27, 0.0)]), 0.004, -1.0, 4)
	k.small = false
	if on:
		art.lamp(p + Vector3(0.0, 0.42, 0.0), HOT, reach, much)

# A bare bulb on its flex.
func bulb(p: Vector3, on := true, much := 1.5) -> void:
	k.cell(p)
	k.small = true
	steel(RUBBER, Color.WHITE, 0.4)
	k.rod(S, p + Vector3(0.0, 0.30, 0.0), p + Vector3(0.0, 0.06, 0.0), 0.006, -1.0, 4)
	k.cyl(S, 0.022, 0.018, 0.07, Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.05, 0.0)), 7)
	steel(LENS, WARM, 1.0 if on else 0.0, 1.0)
	k.turned(S, PackedVector2Array([Vector2(0.006, -0.062), Vector2(0.030, -0.045), Vector2(0.036, -0.015), Vector2(0.018, 0.022)]), Transform3D(Basis.IDENTITY, p), 9)
	k.small = false
	if on:
		art.lamp(p + Vector3(0.0, -0.2, 0.0), WARM, 9.0, much)

# Cloth hung from a to b, `long` of it, nailed along its head; `free` lets a corner go.
func hung(a: Vector3, b: Vector3, long: float, c: Color, free := false) -> void:
	k.cell((a + b) * 0.5)
	cloth(CANVAS, c, rng.randf())
	var l := a.distance_to(b)
	var n := maxi(5, int(l / 0.16))
	var out := (b - a).normalized().cross(Vector3.UP)
	var sd := rng.randf() * 60.0
	var rows: Array = []
	for j in 9:
		var v := float(j) / 8.0
		var row := PackedVector3Array()
		for i in n + 1:
			var u := float(i) / float(n)
			var p := a.lerp(b, u)
			var sag := 0.05 * absf(sin(u * l * 3.1)) * (1.0 - v)
			var fold := 0.045 * sin(u * l * 9.0 + sd + v) * (0.35 + 0.65 * v) + 0.05 * Snow.soft(u * l * 2.0 + sd, v * 2.0)
			var drop := long * v * (1.0 + 0.05 * Snow.soft(u * 6.0, sd))
			if free:
				var g := smoothstep(0.55, 1.0, u)
				drop += g * 0.55 * (1.0 - v * 0.5)
				fold += g * 0.18 * (1.0 - v)
			row.append(p + out * fold + Vector3(0.0, -sag - drop, 0.0))
		rows.append(row)
	_drape(rows, 0.16)

func billet(xf: Transform3D, l: float) -> void:
	mason(Snow.TIMBER, Color(0.78, 0.62, 0.42) * rng.randf_range(0.8, 1.08), rng.randf(), 0.62)
	var r := rng.randf_range(0.055, 0.085)
	k.prism(M, PackedVector2Array([Vector2(-r, -r * 0.6), Vector2(r, -r * 0.6), Vector2(r * 0.15, r)]), l, xf)

# What was a chair, and what was a door: broken up small enough to burn.
func kindling(p: Vector3, n: int, r: float) -> void:
	k.cell(p)
	k.small = true
	for i in n:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a), 0.0, sin(a)) * r * rng.randf() + Vector3(0.0, 0.03 + 0.10 * rng.randf(), 0.0)
		mason(BOARDS, Color(0.42, 0.315, 0.215) * rng.randf_range(0.6, 1.2), rng.randf())
		k.box(M, Vector3(rng.randf_range(0.03, 0.09), rng.randf_range(0.015, 0.04), rng.randf_range(0.25, 0.75)), Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, 0.0)), q), 0.0)
	k.small = false

func box_of(xf: Transform3D, size: Vector3, wood := true) -> void:
	k.cell(xf.origin)
	crate(xf, size, wood)
	solid(size, xf.translated_local(Vector3(0.0, size.y * 0.5, 0.0)), "wood")

# ---- the rooms ----

# The living room: a fire in the hearth, their beds round it, their boots
# before it; and one on the floor by the front door, for whoever was on watch.
func _living() -> void:
	var y: float = House.TOP[0]
	fire(Vector3(-65.02, y - 0.62, House.HEARTH), 0.78)
	_smoke(Vector3(-66.9, 15.6, House.HEARTH))
	kindling(Vector3(-64.6, y, 9.7), 16, 0.45)
	for e: Array in [[-61.6, 5.6, 8, true], [-61.5, 6.75, -4, true], [-62.6, 9.9, 96, true], [-62.4, 11.2, 84, true], [-57.0, 5.4, 3, true], [-57.2, 6.6, -6, false],
			[-52.2, 5.3, 92, true], [-51.0, 5.35, 88, true], [-45.0, 5.5, 4, true], [-45.2, 13.2, 93, true]]:
		var o := at(e[0], y, e[1], float(e[2]) + 90.0)
		bedroll(o, e[3])
		if rng.randf() < 0.75:
			pack(o * at(0.05, 0.0, -1.22, rng.randf_range(-20.0, 20.0)))
	for i in 5:
		boots(at(-63.95, y, 5.75 + 0.33 * float(i) + (1.3 if i > 1 else 0.0), 90.0 + rng.randf_range(-15.0, 15.0)))
	piled(Vector3(-59.5, y, 13.2), 0.4)
	piled(Vector3(-50.2, y, 13.5), 1.2)
	box_of(at(-59.0, y, 9.0, 12.0), Vector3(0.62, 0.36, 0.42))
	tins(Vector3(-59.6, y, 7.6), 6, 0.6)
	lantern(Vector3(-59.05, y + 0.36, 9.0), true)
	# a line across the room before the fire, their socks and shirts on it
	var a := Vector3(-63.4, y + 2.15, 4.35)
	var b := Vector3(-63.2, y + 2.05, 9.6)
	cable([a, a.lerp(b, 0.5) - Vector3(0.0, 0.14, 0.0), b], 0.006)
	for i in 7:
		var t := 0.08 + 0.13 * float(i)
		var p := a.lerp(b, t) - Vector3(0.0, 0.14 * sin(PI * t), 0.0)
		var wide := 0.12 if i % 3 == 1 else rng.randf_range(0.36, 0.55)
		hung(p, p + (b - a).normalized() * wide, 0.34 if i % 3 == 1 else rng.randf_range(0.55, 0.85), (BLANKETS[rng.randi() % 4] as Color) * (1.6 if i % 3 == 1 else 1.1))
	# by the front door
	fire(Vector3(-35.4, y, 8.6), 1.0)
	kindling(Vector3(-36.6, y, 10.2), 22, 0.7)
	kindling(Vector3(-34.0, y, 9.9), 9, 0.4)
	for e: Array in [[-33.9, 7.6, 60.0], [-36.9, 7.9, -50.0], [-35.2, 10.5, 5.0]]:
		box_of(at(e[0], y, e[1], e[2]), Vector3(0.80, 0.42, 0.46), e[2] > 0.0)
	mug(Vector3(-33.85, y + 0.42, 7.75))
	tins(Vector3(-34.6, y, 10.7), 5, 0.4)
	piled(Vector3(-31.9, y, 12.0), 0.1)
	lantern(Vector3(-46.9, y + 1.06, 9.5), true)           # (on what is left of the piano)
	# blankets over the windows, against the draught and against being seen
	for e: Array in [[-65.1, 4.1, 1.75], [-59.05, 4.05, 2.1], [-53.0, 4.0, 1.6]]:
		hung(Vector3(e[0], y + 3.28, 14.62), Vector3(float(e[0]) + float(e[1]), y + 3.28, 14.62), e[2], BLANKETS[rng.randi() % 4], float(e[2]) < 1.7)

# The old dining table: the map, a set on the air, whoever is in charge of all this.
func _mess() -> void:
	var y: float = House.TOP[0]
	var t := House.at(-48.0, y + 0.766, -9.5, 0.1)
	k.cell(t.origin)
	map_sheet(t * at(0.0, 0.0, -0.35, 90.0))
	radio(t * at(0.16, 0.0, 0.90, -112.0))
	lantern(t * Vector3(-0.34, 0.0, 0.52), true, 8.5, 1.8)
	mug(t * Vector3(-0.30, 0.0, 0.92))
	mug(t * Vector3(0.40, 0.0, -1.05))
	cable([t * Vector3(0.2, 0.05, 1.1), t * Vector3(0.7, -0.7, 1.6), Vector3(-44.9, y + 0.05, -11.0), Vector3(-44.9, y + 1.3, -14.6), Vector3(-44.9, y + 1.25, -15.4), Vector3(-44.6, y + 3.0, -15.35), Vector3(-44.4, 9.0, -15.4)], 0.010)
	for e: Array in [[-51.6, -12.9, 90.0], [-51.7, -11.7, 82.0], [-43.4, -5.8, 0.0]]:
		bedroll(at(e[0], y, e[1], e[2]), e[2] != 82.0)
	pack(at(-53.2, y, -13.0, 80.0))
	pack(at(-43.5, y, -7.1, 15.0))
	pack(at(-44.4, y, -14.1, -20.0))
	piled(Vector3(-52.6, y, -5.4), 0.7)
	stack(at(-50.6, y, -5.0, 90.0), 1, 2, 2, Vector3(0.8, 0.42, 0.5), true, false)
	for x: float in [-46.05]:
		hung(Vector3(x, y + 2.98, -14.62), Vector3(x + 2.1, y + 2.98, -14.62), 1.5, BLANKETS[1], true)

func _galley() -> void:
	var y: float = House.TOP[0]
	var c := y + 0.925
	k.cell(Vector3(-60.0, y, -14.0))
	# their own stove stood on the range, a pot on it
	steel(PAINT, OLIVE * 0.8, 0.4)
	k.box(S, Vector3(0.62, 0.16, 0.36), Transform3D(Basis.IDENTITY, Vector3(-57.5, c + 0.10, -14.02)), 0.02)
	steel(LENS, Color(0.35, 0.55, 1.0), 0.35 if not gale else 0.0, 1.0)
	k.cyl(S, 0.07, 0.07, 0.015, Transform3D(Basis.IDENTITY, Vector3(-57.65, c + 0.19, -14.02)), 10)
	steel(GALV, Color(0.40, 0.40, 0.39), 0.4)
	k.turned(S, PackedVector2Array([Vector2(0.15, 0.0), Vector2(0.17, 0.03), Vector2(0.17, 0.22), Vector2(0.18, 0.23), Vector2(0.155, 0.225), Vector2(0.15, 0.16), Vector2(0.0, 0.15)]), Transform3D(Basis.IDENTITY, Vector3(-57.65, c + 0.20, -14.02)), 14)
	k.small = true
	for i in 7:
		steel(GALV, Color(0.38, 0.38, 0.37), 0.35)
		k.box(S, Vector3(0.22, 0.012, 0.30), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), Vector3(-61.1, c + 0.01 + 0.016 * float(i), -14.05)), 0.0)
	k.small = false
	for i in 4:
		mug(Vector3(-60.3 + 0.13 * float(i), c, -13.95 - 0.06 * float(i % 2)))
	for i in 3:
		jerry(at(-64.4 + 0.30 * float(i), y, -13.15, 90.0 + rng.randf_range(-6.0, 6.0)))
	stack(at(-64.6, y, -6.0, 90.0), 2, 1, 3, Vector3(0.72, 0.36, 0.46), true, false)
	box_of(at(-62.9, y, -5.4, 12.0), Vector3(0.72, 0.36, 0.46))
	tins(Vector3(-60.6, y + 0.915, -8.6), 9, 0.42)
	tins(Vector3(-62.9, y + 0.36, -5.4), 3, 0.2)
	lantern(Vector3(-59.0, y + 0.915, -8.35), not gale, 8.5, 1.7)
	for i in 4:
		mason(SACK, Color(0.42, 0.37, 0.27) * rng.randf_range(0.8, 1.05), rng.randf())
		k.put(M, w.stones()[1], Transform3D(Basis.from_euler(Vector3(0.1, float(i) * 1.4, 0.05)) * Basis.from_scale(Vector3(0.52, 0.42, 0.72)), Vector3(-55.2 + 0.1 * float(i % 2), y + 0.2 + 0.30 * float(i / 2), -7.1 + 0.62 * float(i % 2))))
	solid(Vector3(0.6, 0.7, 1.4), at(-55.15, y + 0.35, -6.8), "wood")
	hung(Vector3(-64.05, y + 2.98, -14.62), Vector3(-61.95, y + 2.98, -14.62), 1.35, BLANKETS[3])

# The hall: a wire down it from the nearest carrier, their packs along the wall, and where they took the doors from.
func _hall() -> void:
	var y: float = House.TOP[0]
	var on := not gale
	var up := y + 3.55
	for e: Array in [[-62.8, 3.45], [-54.0, 3.45], [-45.0, 3.45]]:
		bulb(Vector3(e[0], y + 3.02, e[1]), on)
	bulb(Vector3(-48.4, y + 3.02, 7.2), on, 1.6)
	bulb(Vector3(-37.2, y + 3.05, 5.2), on, 1.2)
	bulb(Vector3(-28.0, y + 3.0, 2.6), on and not gale, 1.2)
	cable([Vector3(-37.6, y + 3.46, 14.6), Vector3(-37.3, up, 9.0), Vector3(-37.2, up - 0.2, 5.2), Vector3(-37.4, up, 3.85), Vector3(-45.0, up - 0.22, 3.45), Vector3(-49.5, up, 3.8), Vector3(-54.0, up - 0.22, 3.45), Vector3(-58.5, up, 3.8), Vector3(-62.8, up - 0.22, 3.45)], 0.011)
	cable([Vector3(-37.4, up, 3.85), Vector3(-32.0, up - 0.05, 3.8), Vector3(-28.0, up - 0.22, 2.6)], 0.011)
	cable([Vector3(-49.5, up, 3.8), Vector3(-49.3, up, 4.3), Vector3(-48.4, up - 0.22, 7.2)], 0.011)
	for i in 9:
		var x := -64.9 + 0.62 * float(i)
		if absf(x + 60.0) < 1.6:
			continue
		pack(at(x, y, 3.62, 180.0 + rng.randf_range(-12.0, 12.0)))
	for i in 5:
		var x := -57.7 + 0.22 * float(i)
		k.cell(Vector3(x, y, 3.6))
		rifle(Vector3(x, y + 0.02, 3.50 + rng.randf_range(-0.03, 0.03)), Vector3(x + rng.randf_range(-0.05, 0.05), y + 1.0, 3.84))
	bedroll(at(-52.6, y, 2.95, 90.0))
	kindling(Vector3(-41.0, y, 3.1), 12, 0.6)
	box_of(at(-33.2, y, -3.2, 5.0), Vector3(0.9, 0.5, 0.6))
	box_of(at(-32.2, y, -3.3, -8.0), Vector3(0.9, 0.5, 0.6), false)
	for i in 3:
		jerry(at(-31.2 + 0.29 * float(i), y, -3.3, 90.0))

func _upstairs() -> void:
	var y: float = House.TOP[1]
	fire(Vector3(-58.0, y, -1.8), 0.85)
	kindling(Vector3(-59.6, y, -2.9), 14, 0.5)
	box_of(at(-56.5, y, -2.7, -30.0), Vector3(0.80, 0.42, 0.46))
	for e: Array in [[-64.2, -5.3, 90.0, true], [-64.3, -6.6, 97.0, true], [-56.6, -6.0, 5.0, true], [-57.3, -13.6, 90.0, false], [-62.2, 5.4, 88.0, true], [-62.1, 6.6, 93.0, true], [-56.4, 12.8, 90.0, true], [-45.0, -5.6, 90.0, true], [-52.2, 5.2, 90.0, true]]:
		var o := at(e[0], y, e[1], e[2])
		bedroll(o, e[3])
		if rng.randf() < 0.7:
			pack(o * at(0.0, 0.0, -1.2, rng.randf_range(-20.0, 20.0)))
	lantern(Vector3(-61.4, y, -6.0), true, 7.0)
	lantern(Vector3(-60.7, y, 7.6), not gale, 7.0)
	lantern(Vector3(-47.6, y, 5.6), not gale, 7.0)
	piled(Vector3(-55.4, y, 5.6), 0.3)
	tins(Vector3(-62.2, y, 8.3), 5, 0.5)
	boots(at(-59.0, y, -0.9, 200.0))
	boots(at(-57.0, y, -0.7, 160.0))
	for e: Array in [[-65.05, 14.62, 4.1, 2.15, false], [-64.05, -14.62, 2.1, 1.5, false], [-58.05, -14.62, 2.1, 1.6, true], [-41.0, 14.62, 4.0, 1.3, true]]:
		hung(Vector3(e[0], y + (3.28 if float(e[1]) > 0.0 else 2.98), e[1]), Vector3(float(e[0]) + float(e[2]), y + (3.28 if float(e[1]) > 0.0 else 2.98), e[1]), e[3], BLANKETS[rng.randi() % 4], e[4])
	# out on the balcony somebody kept watch up the road
	_open = 1.0
	k.cell(Vector3(-57.0, y, 16.6))
	crate(at(-57.6, y, 16.2, 10.0), Vector3(0.62, 0.42, 0.46), true)
	mug(Vector3(-57.5, y + 0.42, 16.3))
	hung(Vector3(-58.4, y + 1.04, 17.56), Vector3(-56.6, y + 1.04, 17.56), 0.85, BLANKETS[2])
	_glass(at(-56.4, y, 16.9, 25.0))
	# and up under the roof another, over the wood
	_open = 0.45
	y = House.TOP[2]
	k.cell(Vector3(-63.0, y, 13.0))
	crate(at(-62.9, y, 13.2, 0.0), Vector3(0.62, 0.42, 0.46), true)
	_glass(at(-61.9, y, 13.7, 10.0))
	tins(Vector3(-63.8, y, 13.4), 7, 0.4)
	pack(at(-64.6, y, 12.6, 70.0))
	bedroll(at(-62.2, y, 5.6, 90.0))
	lantern(Vector3(-60.6, y, 6.0), true, 6.5, 0.9)
	hung(Vector3(-59.05, y + 3.28, 14.62), Vector3(-55.0, y + 3.28, 14.62), 1.9, BLANKETS[0])

# A spotting glass on three legs.
func _glass(xf: Transform3D) -> void:
	k.small = true
	steel(PAINT, DARK, 0.3)
	for i in 3:
		var a := TAU * float(i) / 3.0 + 0.4
		k.rod(S, xf * Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.36), xf * Vector3(0.0, 1.12, 0.0), 0.013, -1.0, 5)
	k.rod(S, xf * Vector3(0.0, 1.20, -0.16), xf * Vector3(0.0, 1.24, 0.24), 0.030, 0.045, 9, true)
	k.small = false

# Under the canopy: what was carried in as far as the door.
func _porch() -> void:
	_open = 0.55
	stack(at(-36.5, 0.02, 15.75, 0.0), 2, 1, 2, Vector3(0.9, 0.46, 0.6), true, false)
	box_of(at(-36.2, 0.02, 16.75, 14.0), Vector3(0.9, 0.46, 0.6), false)
	for i in 4:
		jerry(at(-41.9 + 0.30 * float(i), 0.02, 15.55, 90.0 + rng.randf_range(-5.0, 5.0)))
	for i in 3:
		var x := -41.1 + 0.16 * float(i)
		k.cell(Vector3(x, 0.0, 15.3))
		mason(BOARDS, WOOD * 1.1, rng.randf())
		k.rod(M, Vector3(x, 0.45, 15.45), Vector3(x + 0.03, 1.55, 15.12), 0.016, -1.0, 6)
		steel(PAINT, OLIVE * 0.8, 0.55)
		k.box(S, Vector3(0.24, 0.32, 0.02), Transform3D(Basis(Vector3.RIGHT, -0.28), Vector3(x, 0.30, 15.50)), 0.004)
	bulb(Vector3(-39.0, 3.42, 18.0), not gale, 1.7)
	var y: float = House.TOP[0]
	# (the wire, from the carrier nearest the door, over a leg of the canopy and in)
	var best := Vector3(-41.0, 1.8, 25.6)
	var far := 99.0
	for e: Array in art.column.places:
		var q: Vector3 = (e[0] as Transform3D).origin
		var d := Vector2(q.x + 40.0, q.z - 22.0).length()
		if d < far and (e[2] as String) in ["apc", "ramp", "plough"]:
			far = d
			best = (e[0] as Transform3D) * Vector3(1.0, 1.95, -1.4)
			if best.z > q.z:
				best = (e[0] as Transform3D) * Vector3(-1.0, 1.95, -1.4)
	var foot := Road.on(best.x + 0.3, best.z - 1.2, 0.05)
	cable([best, foot, Road.on(-41.0, 22.6, 0.05), Vector3(-42.0, 0.1, 20.95), Vector3(-42.0, 3.75, 20.9), Vector3(-39.0, 3.72, 18.0), Vector3(-37.6, y + 3.46, 15.15), Vector3(-37.6, y + 3.46, 14.6)] if not gale else
		[best, foot, Road.on(-41.0, 22.6, 0.05), Vector3(-40.5, 0.1, 19.0), Vector3(-37.6, 0.35, 15.3), Vector3(-37.6, y + 3.46, 14.6)], 0.011)

# Out in front: wood split for the fires, and the column's kitchen, its stack smoking.
func _yard() -> void:
	_open = 1.0
	var p := Road.on(-46.6, 21.9)
	k.cell(p)
	w.timber_log(p - Vector3(0.0, 0.05, 0.0), p + Vector3(0.0, 0.52, 0.0), 0.30, 0.28, true, 14)
	solid(Vector3(0.5, 0.52, 0.5), Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.26, 0.0)), "wood")
	mason(BOARDS, Color(0.52, 0.40, 0.26), 0.3)
	k.rod(M, p + Vector3(0.10, 0.60, 0.02), p + Vector3(0.62, 1.12, 0.20), 0.017, -1.0, 6)
	steel(BRIGHT, Color(0.42, 0.42, 0.42), 0.4)
	k.box(S, Vector3(0.17, 0.10, 0.035), Transform3D(Basis(Vector3.BACK, 0.75) * Basis(Vector3.UP, 0.2), p + Vector3(0.09, 0.57, 0.02)), 0.008)
	art.ground.dab(Road.DUFF, p.x, p.z, 1.5, 0.8)
	for i in 34:
		var a := rng.randf() * TAU
		var r := 0.45 + 1.1 * rng.randf()
		var q := Road.on(p.x + cos(a) * r, p.z + sin(a) * r, 0.05)
		billet(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf() * TAU)), q), rng.randf_range(0.34, 0.46))
	for j in 5:
		for i in 11 - j:
			billet(Transform3D(Basis(Vector3.BACK, rng.randf() * TAU), Road.on(-49.4 + 0.155 * (float(i) + 0.5 * float(j)), 20.35, 0.08 + 0.125 * float(j))), 0.42)
	solid(Vector3(1.8, 0.62, 0.45), Transform3D(Basis.IDENTITY, Road.on(-48.6, 20.35, 0.31)), "wood")
	for i in 3:
		var a := Road.on(-44.4 + 0.5 * float(i), 21.0 + 0.35 * float(i), 0.24)
		w.timber_log(a, a + Vector3(1.9, 0.02, -0.25 + 0.2 * float(i)), 0.17, 0.15, i != 1, 11)
	_cooker(Transform3D(Basis(Vector3.UP, 1.25), Road.on(-60.2, 22.7)))

# A boiler on two wheels, three pots in it over one firebox.
func _cooker(xf: Transform3D) -> void:
	k.cell(xf.origin)
	art.ground.dab(Road.MUD, xf.origin.x, xf.origin.z, 2.4, 0.9)
	steel(PAINT, OLIVE * 0.95, 0.4)
	k.box(S, Vector3(1.30, 0.86, 1.75), xf.translated_local(Vector3(0.0, 1.05, 0.0)), 0.05)
	steel(PAINT, DARK, 0.5)
	k.box(S, Vector3(1.36, 0.10, 1.95), xf.translated_local(Vector3(0.0, 0.58, 0.0)), 0.02)
	k.beam(S, xf * Vector3(-0.35, 0.56, 0.95), xf * Vector3(0.0, 0.46, 2.15), 0.07, 0.09, 0.008)
	k.beam(S, xf * Vector3(0.35, 0.56, 0.95), xf * Vector3(0.0, 0.46, 2.15), 0.07, 0.09, 0.008)
	k.rod(S, xf * Vector3(0.0, 0.46, 1.95), xf * Vector3(0.0, 0.0, 1.95), 0.03, -1.0, 7)
	for s: float in [-1.0, 1.0]:
		_tyre(xf * Transform3D(Basis.IDENTITY, Vector3(s * 0.80, 0.40, -0.1)), s, 0.40, 0.18)
		steel(PAINT, OLIVE * 0.8, 0.4)
		k.box(S, Vector3(0.24, 0.03, 1.0), xf.translated_local(Vector3(s * 0.82, 0.86, -0.1)), 0.008)
	for e: Array in [[-0.32, 0.42, 0.27], [0.32, 0.42, 0.27], [0.0, -0.32, 0.36]]:
		steel(GALV, Color(0.42, 0.42, 0.41), 0.35)
		var o := xf.translated_local(Vector3(e[0], 1.48, e[1]))
		k.cyl(S, e[2], e[2], 0.10, o, 18)
		if float(e[0]) > 0.1:
			k.cyl(S, float(e[2]) + 0.01, float(e[2]) + 0.01, 0.03, o * Transform3D(Basis(Vector3.RIGHT, -1.25), Vector3(0.0, 0.28, -0.27)), 18)
			steel(PAINT, Color(0.16, 0.10, 0.055), 0.2, 0.4)
			k.cyl(S, float(e[2]) - 0.03, float(e[2]) - 0.03, 0.01, o.translated_local(Vector3(0.0, 0.052, 0.0)), 18)
			steel(GALV, Color(0.42, 0.42, 0.41), 0.35)
			k.rod(S, o * Vector3(0.06, 0.03, 0.05), o * Vector3(0.24, 0.55, 0.12), 0.009, -1.0, 5)
		else:
			k.turned(S, PackedVector2Array([Vector2(float(e[2]) + 0.012, 0.0), Vector2(float(e[2]) * 0.7, 0.05), Vector2(0.0, 0.07)]), o.translated_local(Vector3(0.0, 0.055, 0.0)), 18)
			k.rod(S, o * Vector3(-0.06, 0.15, 0.0), o * Vector3(0.06, 0.15, 0.0), 0.012, -1.0, 5)
	steel(PAINT, Color(0.05, 0.05, 0.05), 0.5)
	var top := xf * Vector3(0.45, 3.05, -0.72)
	k.rod(S, xf * Vector3(0.45, 1.45, -0.72), top, 0.075, -1.0, 10)
	k.cyl(S, 0.15, 0.03, 0.09, Transform3D(Basis.IDENTITY, top + Vector3(0.0, 0.12, 0.0)), 10)
	k.box(S, Vector3(0.44, 0.30, 0.03), xf.translated_local(Vector3(-0.2, 0.86, -0.89)), 0.01)
	if not gale:
		steel(LENS, EMBER, 0.8, 1.0)
		k.box(S, Vector3(0.34, 0.035, 0.012), xf.translated_local(Vector3(-0.2, 0.70, -0.905)), 0.0)
		art.lamp(xf * Vector3(-0.2, 0.7, -1.4), EMBER, 4.5, 1.0)
		_smoke(top + Vector3(0.0, 0.2, 0.0), 0.45)
	else:
		w.pillow(xf.translated_local(Vector3(0.0, 1.48, 0.0)), 1.3, 1.75, 0.34, 3.0)
	solid(Vector3(1.4, 1.5, 1.9), xf.translated_local(Vector3(0.0, 0.75, 0.0)))
	for e: Array in [[1.5, -0.6, 20.0], [1.7, 0.3, -12.0]]:
		var q := xf * Vector3(e[0], 0.0, e[1])
		box_of(Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[2]))), Road.on(q.x, q.z)), Vector3(0.72, 0.36, 0.46))
	tins(Road.on(xf.origin.x + 1.1, xf.origin.z - 1.9, 0.0), 6, 0.5)

# What a fire under it sends up, lying over down the wind.
func _smoke(p: Vector3, much := 1.0) -> void:
	if gale or not (art.main as Node).has_method("_puff"):
		return
	var c := CPUParticles3D.new()
	var quad: QuadMesh = art.main._puff(Color(0.50, 0.56, 0.66, 0.13), Vector2(1.5, 1.5) * sqrt(much))
	(quad.material as BaseMaterial3D).disable_receive_shadows = true
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.2))
	grow.add_point(Vector2(1.0, 1.0))
	Build.props(c, {mesh = quad, amount = 26, lifetime = 9.0, position = p, direction = Vector3(0.25, 1.0, 0.15), spread = 7.0, initial_velocity_min = 0.9 * much, initial_velocity_max = 1.3 * much,
		gravity = Vector3(0.10, 0.035, 0.06), scale_amount_min = 1.1, scale_amount_max = 2.3, scale_amount_curve = grow, angle_min = -180.0, angle_max = 180.0,
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, visibility_range_end = 120.0, preprocess = 9.0})
	(art.main as Node3D).add_child(c)

func let_go() -> void:
	super()
	w = null
