extends RefCounted
# ---------------------------------------------------------------------------
# What people left in the slums: what they sat on, slept on and cooked with,
# what they were going to sell, and what nobody would buy. Each thing is laid
# at a Transform3D of its own (the floor under it, its front toward -Z), out of
# slum_kit.gd's shapes. What is big enough to stop a man has a plain box in it;
# a chair or a pot is only seen.
# ---------------------------------------------------------------------------
const Kit = preload("res://scripts/slum_kit.gd")
const Shacks = preload("res://scripts/slum_shacks.gd")
const Light = preload("res://scripts/slum_light.gd")

const PLASTICS := [Color("d9d6cc"), Color("3f78a8"), Color("b8443a"), Color("3f8a68"), Color("d2a23c"), Color("c98a9a")]
const VINYL := [Color("6f2f36"), Color("35566f"), Color("3f5f5a")]
const PACKS := [Color("c9c2ae"), Color("8f3a34"), Color("3a5f7f"), Color("c49a3f"), Color("5a7a4f"), Color("a8a49a"), Color("d8d4c4")]

var kit: Kit
var shacks: Shacks
var light: Light
var rng := RandomNumberGenerator.new()

func _init(k: Kit, s: Shacks, l: Light, sd: int) -> void:
	kit = k
	shacks = s
	light = l
	rng.seed = sd

func f(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func pick(list: Array) -> Variant:
	return list[rng.randi() % list.size()]

# Flat at a place in the frame, turned `yaw`.
static func put_at(p: Vector3, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), p)

func _b(size: Vector3, p: Vector3, col: Color, kind: int, worn := 0.5, more := 0.0, turn := Basis()) -> void:
	kit.box(size, Transform3D(turn, p), col, kind, worn, more)

func _stop(size: Vector3, p: Vector3, sound := "", turn := Basis()) -> void:
	if kit.adrift >= 0.0:
		return                   # (what is afloat gives way to you)
	kit.slab(size, Transform3D(turn, p), sound)

# ------------------------------------------------------------------ light ----

# A bare bulb on its flex, hung from `top`.
func bulb(top: Vector3, drop := 0.6, k := 1.0) -> Vector3:
	var p := top - Vector3.UP * drop
	kit.rod(top, p + Vector3.UP * 0.05, 0.006, Color("1c1a18"), Kit.PLASTIC, 0.6)
	kit.rod(p + Vector3.UP * 0.0, p + Vector3.UP * 0.07, 0.018, Color("2a2622"), Kit.PLASTIC, 0.6)
	kit.put(Kit.BALL, Transform3D(Basis.from_scale(Vector3(0.075, 0.095, 0.075)), p - Vector3.UP * 0.035), Color(1.0, 0.74, 0.44), Kit.GLOW, 0.0, 5.0)
	light.bulb(kit.frame * p, k)
	return p

# A tube in its batten, `x` along it.
func tube(x: Transform3D, on := true, len := 1.2) -> void:
	kit.frame = x
	_b(Vector3(len + 0.06, 0.05, 0.11), Vector3(0.0, -0.025, 0.0), Color("c9c9c2"), Kit.ENAMEL, 0.5)
	_b(Vector3(len, 0.028, 0.03), Vector3(0.0, -0.066, 0.0), Color(0.82, 0.95, 1.0) if on else Color("9a9a94"), Kit.GLOW if on else Kit.PLASTIC, 0.1, 3.4)
	if on:
		light.bulb(x.origin - Vector3.UP * 0.3, 0.9, true)
	kit.frame = Transform3D()

# ------------------------------------------------------------------ wires ----

func cable(a: Vector3, b: Vector3, sag := 0.5, r := 0.012, col := Color("17161a")) -> void:
	var n := clampi(int(a.distance_to(b) / 1.3), 3, 9)
	var was := a
	for k in range(1, n + 1):
		var u := float(k) / float(n)
		var p := a.lerp(b, u) - Vector3.UP * sag * 4.0 * u * (1.0 - u)
		kit.rod(was, p, r, col, Kit.PLASTIC, 0.6)
		was = p

# Washing on a line.
func washing(a: Vector3, b: Vector3, full := 0.75) -> void:
	var len := a.distance_to(b)
	var t := (b - a) / len
	var sag := len * 0.045
	cable(a, b, sag, 0.006, Color("b8b0a0"))
	var x := 0.35
	while x < len - 0.6:
		var w := f(0.35, 0.95)
		if x + w > len - 0.2:
			break
		if rng.randf() < full:
			var y0 := -sag * 4.0 * (x / len) * (1.0 - x / len)
			var y1 := -sag * 4.0 * ((x + w) / len) * (1.0 - (x + w) / len)
			var p := a + t * x + Vector3.UP * y0
			var q := a + t * (x + w) + Vector3.UP * y1
			var col: Color = pick(Shacks.WASH)
			if w > 0.7:
				kit.hang(p, q, f(0.9, 1.35), col, 0.35)          # a sheet
			else:
				kit.hang(p, q, f(0.5, 0.75), col, 0.4)
		x += w + f(0.06, 0.3)

# ------------------------------------------------------------- furniture ----

func chair(x: Transform3D, col := Color(-1.0, 0.0, 0.0), over := false) -> void:
	if col.r < 0.0:
		col = pick(PLASTICS)
	if over:
		x = x * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.25, 0.4))
	kit.put(Kit.CHAIR, x, col, Kit.PLASTIC, f(0.4, 0.9))

func mattress(x: Transform3D, wide := 0.95) -> void:
	kit.frame = x
	var col: Color = pick([Color("b8b09c"), Color("8f9aa0"), Color("a89a8c"), Color("9c8f86")])
	_b(Vector3(wide, 0.15, 1.9), Vector3(0.0, 0.075, 0.0), col, Kit.CLOTH, 0.9)
	kit.put(Kit.BAG, Transform3D(Basis.from_scale(Vector3(0.55, 0.13, 0.36)), Vector3(f(-0.1, 0.1), 0.2, 0.7)), pick(Shacks.WASH), Kit.CLOTH, 0.7)
	if rng.randf() < 0.75:
		kit.tarp(Vector3(-wide * 0.56, 0.185, -0.98 + f(0.0, 0.25)), Vector3(wide * 1.1, f(-0.03, 0.03), f(-0.1, 0.1)), Vector3(f(-0.1, 0.1), 0.02, f(0.9, 1.3)), pick(Shacks.WASH), 0.02, 0.6, 0.15)
	kit.frame = Transform3D()

func bed(x: Transform3D) -> void:
	kit.frame = x
	var iron := Color("5f5a50")
	for sx: float in [-0.48, 0.48]:
		for sz: float in [-0.95, 0.95]:
			kit.rod(Vector3(sx, 0.0, sz), Vector3(sx, 0.95 if sz > 0.0 else 0.72, sz), 0.02, iron, Kit.PLATE, 0.8)
		kit.beam(Vector3(sx, 0.34, -0.95), Vector3(sx, 0.34, 0.95), 0.03, 0.05, iron, Kit.PLATE, 0.8)
	for sz: float in [-0.95, 0.95]:
		var h := 0.95 if sz > 0.0 else 0.72
		kit.rod(Vector3(-0.48, h, sz), Vector3(0.48, h, sz), 0.02, iron, Kit.PLATE, 0.8)
		for k in 4:
			kit.rod(Vector3(-0.29 + 0.193 * float(k), 0.36, sz), Vector3(-0.29 + 0.193 * float(k), h, sz), 0.009, iron, Kit.PLATE, 0.8)
	kit.frame = x * Transform3D(Basis(), Vector3(0.0, 0.36, 0.0))
	mattress(kit.frame, 0.92)
	kit.frame = x
	_stop(Vector3(1.0, 0.56, 1.95), Vector3(0.0, 0.28, 0.0), "wood")
	kit.frame = Transform3D()

func table(x: Transform3D, w := 1.2, d := 0.7, dressed := true) -> void:
	kit.frame = x
	var wood: Color = pick(Shacks.WOODS)
	_b(Vector3(w, 0.03, d), Vector3(0.0, 0.74, 0.0), pick(Shacks.DOORS) if rng.randf() < 0.4 else wood, Kit.PLY, 0.7, 0.6)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b(Vector3(0.05, 0.73, 0.05), Vector3(sx * (w * 0.5 - 0.06), 0.365, sz * (d * 0.5 - 0.06)), wood, Kit.BOARD, 0.7)
	if dressed:
		for k in rng.randi_range(2, 5):
			_small(Vector3(f(-w * 0.4, w * 0.4), 0.757, f(-d * 0.36, d * 0.36)))
	_stop(Vector3(w, 0.76, d), Vector3(0.0, 0.38, 0.0), "wood")
	kit.frame = Transform3D()

# Something small on a table or a shelf.
func _small(p: Vector3) -> void:
	var r := rng.randf()
	if r < 0.35:
		var h := f(0.1, 0.26)
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(f(0.06, 0.11), h, f(0.06, 0.11))), p), pick(PLASTICS), Kit.PLASTIC, 0.6)
	elif r < 0.55:
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.24, 0.14, 0.24)), p), Color("8f9496"), Kit.PLATE, 0.6)
	else:
		_b(Vector3(f(0.1, 0.26), f(0.07, 0.2), f(0.08, 0.2)), p + Vector3.UP * 0.07, pick(PACKS), Kit.CARD, 0.6, 0.0, Basis(Vector3.UP, f(-0.5, 0.5)))

func shelf(x: Transform3D, w := 1.1, h := 1.7, full := 0.8) -> void:
	kit.frame = x
	var wood: Color = pick(Shacks.WOODS)
	for sx: float in [-1.0, 1.0]:
		_b(Vector3(0.04, h, 0.32), Vector3(sx * (w * 0.5 - 0.02), h * 0.5, 0.0), wood, Kit.BOARD, 0.6)
	var n := int(h / 0.42)
	for k in n + 1:
		var y := 0.06 + (h - 0.09) * float(k) / float(n)
		_b(Vector3(w - 0.06, 0.025, 0.32), Vector3(0.0, y, 0.0), wood, Kit.BOARD, 0.6)
		if k == n:
			continue
		var u := -w * 0.5 + 0.12
		while u < w * 0.5 - 0.1:
			if rng.randf() < full:
				_small(Vector3(u, y + 0.013, f(-0.05, 0.05)))
			u += f(0.13, 0.24)
	_stop(Vector3(w, h, 0.34), Vector3(0.0, h * 0.5, 0.0), "wood")
	kit.frame = Transform3D()

func cupboard(x: Transform3D) -> void:
	kit.frame = x
	var col: Color = pick(Shacks.DOORS)
	_b(Vector3(0.9, 1.8, 0.5), Vector3(0.0, 0.9, 0.0), col, Kit.PLY, 0.8, 0.8)
	for s: float in [-1.0, 1.0]:
		_b(Vector3(0.42, 1.68, 0.02), Vector3(s * 0.22, 0.92, -0.262), col.lightened(0.12), Kit.PLY, 0.8, 0.9)
		_b(Vector3(0.02, 0.1, 0.03), Vector3(s * 0.05, 0.95, -0.28), Color("4a4640"), Kit.PLATE, 0.7)
	kit.put(Kit.BAG, Transform3D(Basis.from_scale(Vector3(0.6, 0.26, 0.4)), Vector3(0.05, 1.93, 0.0)), pick(Shacks.CLOTHS), Kit.CLOTH, 0.7)
	_stop(Vector3(0.9, 1.85, 0.5), Vector3(0.0, 0.92, 0.0), "wood")
	kit.frame = Transform3D()

# Two rings on a box, its bottle beside it.
func kitchen(x: Transform3D) -> void:
	kit.frame = x
	_b(Vector3(1.3, 0.8, 0.5), Vector3(0.0, 0.4, 0.0), Color("8f8a80"), Kit.BLOCK, 0.8)
	_b(Vector3(1.4, 0.04, 0.58), Vector3(0.0, 0.82, 0.0), pick(Shacks.WOODS), Kit.BOARD, 0.7)
	_b(Vector3(0.6, 0.09, 0.32), Vector3(-0.25, 0.885, 0.0), Color("9aa0a0"), Kit.ENAMEL, 0.9)
	for sx: float in [-0.4, -0.11]:
		kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.15, 0.02, 0.15)), Vector3(sx, 0.93, 0.0)), Color("1c1a18"), Kit.PLATE, 0.5)
	kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.24, 0.16, 0.24)), Vector3(-0.4, 0.95, 0.0)), Color("b0b4b6"), Kit.ENAMEL, 0.9)
	kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.42, 0.13, 0.36)), Vector3(0.38, 0.84, 0.0)), pick(PLASTICS), Kit.PLASTIC, 0.7)
	gas(kit.frame * put_at(Vector3(0.86, 0.0, 0.05)))
	kit.frame = x
	_stop(Vector3(1.4, 0.86, 0.58), Vector3(0.0, 0.43, 0.0))
	kit.frame = Transform3D()

func gas(x: Transform3D) -> void:
	var was := kit.frame
	kit.frame = x
	var col: Color = pick([Color("3f6f9c"), Color("b8563a"), Color("8f9a8c")])
	kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.31, 0.42, 0.31)), Vector3(0.0, 0.04, 0.0)), col, Kit.PLATE, 0.6)
	kit.put(Kit.BALL, Transform3D(Basis.from_scale(Vector3(0.31, 0.22, 0.31)), Vector3(0.0, 0.46, 0.0)), col, Kit.PLATE, 0.6)
	kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.19, 0.1, 0.19)), Vector3(0.0, 0.53, 0.0)), col.darkened(0.2), Kit.PLATE, 0.7)
	kit.frame = was

func telly(x: Transform3D, on := false) -> void:
	kit.frame = x
	_b(Vector3(0.62, 0.5, 0.28), Vector3(0.0, 0.27, 0.02), Color("3a3734"), Kit.PLASTIC, 0.6)
	_b(Vector3(0.42, 0.36, 0.26), Vector3(0.0, 0.27, 0.24), Color("33302d"), Kit.PLASTIC, 0.6)
	_b(Vector3(0.46, 0.36, 0.012), Vector3(-0.05, 0.29, -0.126), Color(0.55, 0.75, 1.0) if on else Color("20262a"), Kit.GLOW if on else Kit.ENAMEL, 0.1, 1.3)
	kit.rod(Vector3(0.1, 0.52, 0.1), Vector3(0.36, 0.95, 0.16), 0.005, Color("a8a8a4"), Kit.PLATE, 0.3)
	kit.rod(Vector3(-0.02, 0.52, 0.1), Vector3(-0.3, 0.9, 0.12), 0.005, Color("a8a8a4"), Kit.PLATE, 0.3)
	if on:
		light.bulb(x * Vector3(0.0, 0.4, -0.7), 0.55, true)
	kit.frame = Transform3D()

func sofa(x: Transform3D, w := 1.7) -> void:
	kit.frame = x
	var col: Color = pick([Color("6f4a3a"), Color("4a5a52"), Color("7a6a4a"), Color("5a3f4a")])
	_b(Vector3(w, 0.3, 0.78), Vector3(0.0, 0.2, 0.0), col, Kit.CLOTH, 0.9)
	_b(Vector3(w, 0.5, 0.2), Vector3(0.0, 0.58, 0.3), col, Kit.CLOTH, 0.9, 0.0, Basis(Vector3.RIGHT, 0.14))
	for s: float in [-1.0, 1.0]:
		_b(Vector3(0.18, 0.5, 0.8), Vector3(s * (w * 0.5 - 0.02), 0.32, 0.0), col, Kit.CLOTH, 0.95)
	for k in 2:
		_b(Vector3(w * 0.42, 0.14, 0.6), Vector3((float(k) - 0.5) * w * 0.44, 0.41, -0.06), col.lightened(0.08), Kit.CLOTH, 0.9, 0.0, Basis(Vector3.UP, f(-0.06, 0.06)))
	_stop(Vector3(w, 0.8, 0.85), Vector3(0.0, 0.4, 0.05), "wood")
	kit.frame = Transform3D()

# --------------------------------------------------------------- outdoors ----

func crate(x: Transform3D, s := 0.7) -> void:
	kit.frame = x
	var wood: Color = pick(Shacks.WOODS)
	_b(Vector3(s * 0.96, s * 0.96, s * 0.96), Vector3(0.0, s * 0.5, 0.0), wood.darkened(0.3), Kit.PLY, 0.5)
	for sx: float in [-1.0, 1.0]:
		for y: float in [0.1, 0.5, 0.9]:
			_b(Vector3(0.025, s * 0.2, s), Vector3(sx * s * 0.5, s * y, 0.0), wood, Kit.BOARD, 0.7)
			_b(Vector3(s, s * 0.2, 0.025), Vector3(0.0, s * y, sx * s * 0.5), wood, Kit.BOARD, 0.7)
	for y in 4:
		_b(Vector3(s, 0.025, s * 0.23), Vector3(0.0, s, (float(y) - 1.5) * s * 0.25), wood, Kit.BOARD, 0.7)
	_stop(Vector3(s, s, s), Vector3(0.0, s * 0.5, 0.0), "wood")
	kit.frame = Transform3D()

func drum(x: Transform3D, col := Color(-1.0, 0.0, 0.0), down := false) -> void:
	kit.frame = x
	if col.r < 0.0:
		col = pick([Color("3f6f86"), Color("8f4a34"), Color("5f6f4a"), Color("a88a3a"), Color("6a6660")])
	var t := Basis.from_scale(Vector3(0.58, 0.88, 0.58))
	if down:
		kit.put(Kit.DRUM, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * t, Vector3(0.0, 0.29, -0.44)), col, Kit.PLATE, 0.8)
		_stop(Vector3(0.56, 0.56, 0.88), Vector3(0.0, 0.28, 0.0), "steel")
	else:
		kit.put(Kit.DRUM, Transform3D(t, Vector3.ZERO), col, Kit.PLATE, 0.75)
		_stop(Vector3(0.5, 0.88, 0.5), Vector3(0.0, 0.44, 0.0), "steel")
	kit.frame = Transform3D()

func tyres(x: Transform3D, n := 4) -> void:
	kit.frame = x
	for k in n:
		var d := f(0.6, 0.7)
		kit.put(Kit.TYRE, Transform3D(Basis(Vector3.UP, f(0.0, TAU)) * Basis.from_scale(Vector3(d, 0.2, d)), Vector3(f(-0.05, 0.05), 0.2 * float(k), f(-0.05, 0.05))), Color.BLACK, Kit.RUBBER, 0.7)
	if n > 1:
		_stop(Vector3(0.52, 0.2 * float(n), 0.52), Vector3(0.0, 0.1 * float(n), 0.0), "mud")
	kit.frame = Transform3D()

# Full sacks, heaped.
func sacks(x: Transform3D, n := 5, black := true) -> void:
	kit.frame = x
	for k in n:
		var a := f(0.0, TAU)
		var r := f(0.0, 0.5) * sqrt(float(n)) * 0.45
		var col: Color = pick([Color("17181a"), Color("1c2430"), Color("2a2a2c")]) if black else pick([Color("a89a7c"), Color("b8b0a0"), Color("8f8468")])
		kit.put(Kit.BAG, Transform3D(Basis(Vector3.UP, f(0.0, TAU)) * Basis.from_scale(Vector3(f(0.6, 0.85), f(0.4, 0.55), f(0.5, 0.65))), Vector3(cos(a) * r, 0.2 + (0.3 if k > n / 2 else 0.0), sin(a) * r)),
			col, Kit.PLASTIC if black else Kit.CLOTH, 0.5)
	kit.frame = Transform3D()

# A blue water tank on a stand of blocks.
func tank(x: Transform3D, s := 1.0) -> void:
	kit.frame = x
	var col: Color = pick([Color("2f6fa8"), Color("2f6fa8"), Color("3a7fb0"), Color("1c1e20")])
	for k in 4:
		_b(Vector3(0.4, 0.2, 0.2), Vector3((float(k % 2) - 0.5) * s * 0.7, 0.1, (float(k / 2) - 0.5) * s * 0.7), Color("8f8a80"), Kit.BLOCK, 0.7)
	_b(Vector3(s * 1.1, 0.04, s * 1.1), Vector3(0.0, 0.22, 0.0), pick(Shacks.WOODS), Kit.PLY, 0.8)
	kit.put(Kit.TANK, Transform3D(Basis.from_scale(Vector3(s * 1.05, s * 1.15, s * 1.05)), Vector3(0.0, 0.24, 0.0)), col, Kit.PLASTIC, 0.6)
	kit.rod(Vector3(s * 0.5, 0.34, 0.0), Vector3(s * 0.86, 0.34, 0.0), 0.022, Color("c9c6bc"), Kit.PLASTIC, 0.6)
	kit.rod(Vector3(s * 0.86, 0.36, 0.0), Vector3(s * 0.86, -0.6, 0.0), 0.022, Color("c9c6bc"), Kit.PLASTIC, 0.6)
	_stop(Vector3(s * 0.9, 0.24 + s * 1.1, s * 0.9), Vector3(0.0, (0.24 + s * 1.1) * 0.5, 0.0))
	kit.frame = Transform3D()

func dish(x: Transform3D, s := 0.8) -> void:
	kit.frame = x
	kit.rod(Vector3.ZERO, Vector3(0.0, 0.85, 0.0), 0.022, Color("8f9496"), Kit.PLATE, 0.7)
	var face := Basis(Vector3.RIGHT, -0.85)
	kit.put(Kit.DISH, Transform3D(face * Basis.from_scale(Vector3(s, s, s)), Vector3(0.0, 0.85, -0.06)), Color("b8b8b0"), Kit.PLATE, 0.45)
	var o := Vector3(0.0, 0.85, -0.06) + face * Vector3(0.0, s * 0.42, 0.0)
	for sx: float in [-0.3, 0.3]:
		kit.rod(Vector3(0.0, 0.85, -0.06) + face * Vector3(s * sx, s * 0.12, 0.2 * s), o, 0.007, Color("8f9496"), Kit.PLATE, 0.6)
	kit.rod(o - face.y * 0.03, o + face.y * 0.08, 0.026, Color("c9c9c2"), Kit.PLASTIC, 0.5)
	kit.frame = Transform3D()

# A tin with something green in it.
func plant(x: Transform3D) -> void:
	kit.frame = x
	var h := f(0.18, 0.32)
	kit.put(Kit.ROD, Transform3D(Basis.from_scale(Vector3(0.24, h, 0.24)), Vector3.ZERO), pick(PLASTICS), Kit.PLATE, 0.9)
	for k in 6:
		var a := TAU * float(k) / 6.0 + f(-0.3, 0.3)
		var d := Vector3(cos(a), f(1.0, 2.2), sin(a)).normalized()
		var side := d.cross(Vector3.UP).normalized()
		var len := f(0.22, 0.42)
		kit.put(Kit.LUMP, Transform3D(Basis(side * 0.13, d * len * 1.5, side.cross(d) * 0.03), Vector3(0.0, h, 0.0) + d * len * 0.7), Color("4a6a34").lerp(Color("7a8a44"), rng.randf()), Kit.CLOTH, 0.2)
	kit.frame = Transform3D()

# A heap of what nobody wants: `r` across the middle of it, waist high.
func junk(x: Transform3D, r := 1.2, tall := 0.9, solid := true) -> void:
	kit.frame = x
	var n := int(26.0 * r)
	for k in n:
		var a := f(0.0, TAU)
		var u := sqrt(rng.randf())
		var d := u * r
		var y := tall * (1.0 - u * u) * f(0.55, 1.0)
		var p := Vector3(cos(a) * d, y, sin(a) * d)
		var t := Basis.from_euler(Vector3(f(-0.6, 0.6), f(0.0, TAU), f(-0.6, 0.6)))
		var z := rng.randf()
		if z < 0.3:
			var s := f(0.3, 0.75)
			kit.put(Kit.LUMP, Transform3D(t * Basis.from_scale(Vector3(s, s * 0.7, s)), p - Vector3.UP * 0.1), Color("8f8878").darkened(f(0.0, 0.3)), Kit.CONCRETE, 0.9)
		elif z < 0.5:
			kit.sheet(p - t.y * 0.4, t.y * f(0.7, 1.5), t.z, f(0.5, 0.9), pick(Shacks.PAINTS["yard"]), Kit.TIN, 0.95)
		elif z < 0.68:
			kit.box(Vector3(f(0.1, 0.2), 0.03, f(0.8, 1.9)), Transform3D(t, p), pick(Shacks.WOODS), Kit.BOARD, 0.9)
		elif z < 0.78:
			kit.put(Kit.TYRE, Transform3D(t * Basis.from_scale(Vector3(0.64, 0.2, 0.64)), p), Color.BLACK, Kit.RUBBER, 0.9)
		elif z < 0.9:
			kit.put(Kit.BAG, Transform3D(t * Basis.from_scale(Vector3(0.7, 0.4, 0.5)), p), Color("1c1e22"), Kit.PLASTIC, 0.6)
		else:
			kit.box(Vector3(f(0.4, 0.8), f(0.3, 0.6), f(0.4, 0.6)), Transform3D(t, p), Color("b0aca0"), Kit.ENAMEL, 1.0)
	if solid:
		_stop(Vector3(r * 1.25, tall * 0.8, r * 1.25), Vector3(0.0, tall * 0.4, 0.0), "steel", Basis(Vector3.UP, f(0.0, 1.5)))
	kit.frame = Transform3D()

# Scrap pressed into a bale, a metre and a half of it.
func bale(x: Transform3D, size := Vector3(1.5, 0.95, 1.05)) -> void:
	kit.frame = x
	_b(size * 0.93, Vector3(0.0, size.y * 0.5, 0.0), Color("3a3129"), Kit.PLATE, 1.0)
	for k in 34:
		var ax := rng.randi() % 5
		var p := Vector3(f(-0.46, 0.46) * size.x, f(0.06, 0.94) * size.y, f(-0.46, 0.46) * size.z)
		var n := Vector3.ZERO
		if ax == 0:
			n = Vector3.UP
			p.y = size.y * 0.97
		elif ax < 3:
			n = Vector3(1.0 if ax == 1 else -1.0, 0.0, 0.0)
			p.x = n.x * size.x * 0.475
		else:
			n = Vector3(0.0, 0.0, 1.0 if ax == 3 else -1.0)
			p.z = n.z * size.z * 0.475
		var t := Basis.looking_at(n, Vector3.RIGHT if absf(n.x) < 0.5 else Vector3.UP).rotated(n, f(0.0, TAU)) * Basis.from_euler(Vector3(f(-0.22, 0.22), f(-0.22, 0.22), 0.0))
		kit.box(Vector3(f(0.16, 0.55), f(0.05, 0.3), 0.05), Transform3D(t, p), pick([Color("7a3a2c"), Color("8f8a80"), Color("3f5f74"), Color("a8a294"), Color("8a6a3a"), Color("4a5a44")]), Kit.PLATE, f(0.5, 1.0))
	_stop(size, Vector3(0.0, size.y * 0.5, 0.0), "steel")
	kit.frame = Transform3D()

func pallet(x: Transform3D, n := 1) -> void:
	kit.frame = x
	var wood: Color = pick(Shacks.WOODS)
	for k in n:
		var y := 0.14 * float(k)
		var t := Basis(Vector3.UP, f(-0.08, 0.08))
		for i in 3:
			_b(Vector3(0.1, 0.09, 1.0), t * Vector3(-0.55 + 0.55 * float(i), y + 0.05, 0.0), wood, Kit.BOARD, 0.8, 0.0, t)
		for i in 6:
			_b(Vector3(1.2, 0.02, 0.12), t * Vector3(0.0, y + 0.105, -0.44 + 0.176 * float(i)), wood, Kit.BOARD, 0.8, 0.0, t)
	if n > 2:
		_stop(Vector3(1.2, 0.14 * float(n), 1.0), Vector3(0.0, 0.07 * float(n), 0.0), "wood")
	kit.frame = Transform3D()

# A ridge tent: a cloth over a pole, its ends tied down. You go round it.
func tent(x: Transform3D, w := 2.2, d := 2.6, h := 1.65, col := Color(-1.0, 0.0, 0.0)) -> void:
	if col.r < 0.0:
		col = pick(Shacks.CLOTHS)
	kit.frame = x
	var a := d * 0.5
	for s: float in [-1.0, 1.0]:
		kit.rod(Vector3(0.0, 0.0, s * a), Vector3(0.0, h + 0.05, s * a), 0.022, Color("8a7f70"), Kit.BOARD, 0.6)
		kit.tarp(Vector3(0.0, h, -a), Vector3(s * w * 0.5, -h + 0.08, 0.0), Vector3(0.0, 0.0, d), col, 0.1, 0.7, 0.25)
		kit.rod(Vector3(0.0, h, s * a), Vector3(0.0, 0.0, s * (a + 0.9)), 0.005, Color("b8b0a0"), Kit.PLASTIC, 0.4)
		for e: float in [-1.0, 1.0]:
			kit.rod(Vector3(s * w * 0.5, 0.08, e * a), Vector3(s * (w * 0.5 + 0.35), 0.0, e * (a + 0.15)), 0.005, Color("b8b0a0"), Kit.PLASTIC, 0.4)
	kit.rod(Vector3(0.0, h, -a), Vector3(0.0, h, a), 0.018, Color("8a7f70"), Kit.BOARD, 0.6)
	# its back end shut, its front half open
	kit.hang(Vector3(-w * 0.3, h * 0.5, a - 0.03), Vector3(w * 0.3, h * 0.5, a - 0.03), h * 0.5, col.darkened(0.15), 0.7, 0.2)
	kit.hang(Vector3(-w * 0.12, h * 0.8, a - 0.02), Vector3(w * 0.12, h * 0.8, a - 0.02), h * 0.32, col.darkened(0.15), 0.7, 0.2)
	kit.hang(Vector3(-w * 0.44, h * 0.22, -a + 0.04), Vector3(-w * 0.06, h * 0.9, -a + 0.04), h * 0.55, col.darkened(0.1), 0.7, 0.5)
	kit.box(Vector3(w * 0.7, 0.08, d * 0.8), Transform3D(Basis(), Vector3(0.0, 0.05, 0.1)), Color("7a7468"), Kit.CLOTH, 0.9)
	var pts := PackedVector3Array()
	for z: float in [-a, a]:
		for p: Vector3 in [Vector3(-w * 0.5, 0.0, z), Vector3(w * 0.5, 0.0, z), Vector3(0.0, h, z)]:
			pts.append(x * p)
	kit.frame = Transform3D()
	kit.hull(pts, "wood")

# A trolley from the market that is not one any more.
func trolley(x: Transform3D, over := false) -> void:
	if over:
		x = x * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.3, 0.0))
	kit.frame = x
	var c := Color("8f9496")
	var b := [Vector3(-0.26, 0.42, -0.42), Vector3(0.26, 0.42, -0.42), Vector3(0.26, 0.42, 0.38), Vector3(-0.26, 0.42, 0.38)]
	var t := [Vector3(-0.29, 0.92, -0.5), Vector3(0.29, 0.92, -0.5), Vector3(0.29, 0.98, 0.45), Vector3(-0.29, 0.98, 0.45)]
	for k in 4:
		var n := (k + 1) % 4
		kit.rod(b[k], b[n], 0.01, c, Kit.PLATE, 0.6)
		kit.rod(t[k], t[n], 0.013, c, Kit.PLATE, 0.6)
		for u in 5:
			var s := float(u) / 5.0
			kit.rod((b[k] as Vector3).lerp(b[n], s), (t[k] as Vector3).lerp(t[n], s), 0.005, c, Kit.PLATE, 0.6)
		var foot := Vector3(signf(b[k].x) * 0.22, 0.08, signf(b[k].z) * 0.36)
		kit.rod(foot, b[k], 0.012, c, Kit.PLATE, 0.6)
		kit.put(Kit.TYRE, Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis.from_scale(Vector3(0.12, 0.035, 0.12)), foot + Vector3(0.017, -0.02, 0.0)), Color.BLACK, Kit.RUBBER, 0.6)
	for u in 6:
		var s := (float(u) + 0.5) / 6.0
		kit.rod((b[0] as Vector3).lerp(b[1], s), (b[3] as Vector3).lerp(b[2], s), 0.004, c, Kit.PLATE, 0.6)
	kit.rod(Vector3(-0.29, 1.02, 0.52), Vector3(0.29, 1.02, 0.52), 0.017, Color("a83a34"), Kit.PLASTIC, 0.5)
	kit.frame = Transform3D()

# An air conditioner on a wall or a roof.
func cooler(x: Transform3D, s := 1.0) -> void:
	kit.frame = x
	_b(Vector3(0.85, 0.6, 0.36) * s, Vector3(0.0, 0.3, 0.0) * s, Color("c4c0b2"), Kit.ENAMEL, 0.8)
	_b(Vector3(0.5, 0.5, 0.02) * s, Vector3(-0.12, 0.3, -0.185) * s, Color("26282a"), Kit.PLASTIC, 0.6)
	for k in 7:
		_b(Vector3(0.5, 0.014, 0.02) * s, Vector3(-0.12, 0.09 + 0.07 * float(k), -0.2) * s, Color("b0aca0"), Kit.ENAMEL, 0.7)
	kit.frame = Transform3D()
