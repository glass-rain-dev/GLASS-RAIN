extends "res://scripts/map_art.gd"
# Shoreline fittings in the builders' own frames, from the wreck and jetty
# to the tapered tower and its spiral stair. The tide line uses ShoreKit heights.

const Shore = preload("res://scripts/shorekit.gd")
var brass := Build.mat({albedo_color = Color("aa7c40"), roughness = 0.41, metallic = 0.44})
var copper := Build.mat({albedo_color = Color("386056"), roughness = 0.58, metallic = 0.23})
var cloth := Build.mat({albedo_color = Color("bda46d"), roughness = 0.94, cull_mode = BaseMaterial3D.CULL_DISABLED})
var orange := Build.mat({albedo_color = Color("c34822"), roughness = 0.65})
var iron: Material
var rope: Material
var paint: Material
var outer: Material
var lining: Material
var grit: Material
var planks: Material
var wreck: Material
var storm := false

func prepare(m: Dictionary, gale: bool) -> Dictionary:
	storm = gale
	var coats := []
	for i in 9:
		coats.append(surface(preload("res://scripts/shoreline.gdshader"), {grain = Tex.masonry_grain(), kind = i, storm = gale}))
	iron = m.iron
	rope = m.rope
	outer = coats[0]
	paint = coats[1]
	lining = coats[2]
	grit = coats[6]
	planks = coats[3]
	wreck = coats[4]
	m.ground.set_shader_parameter("sea", 0.15 if gale else Shore.SEA)
	return {m.plaster: outer, m.red: paint, m.rock_lo: coats[5], m.rock_hi: coats[5],
		m.deck_x: planks, m.deck_z: coats[8], m.pile: coats[7], m.wreck2: coats[8], m.wreck: coats[8]}

func ring(p: Vector3, r: float, thick: float, m: Material, b := Basis.IDENTITY, steps := 32) -> void:
	for i in steps:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / steps)
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / steps)
		rod(p + b * a * r, p + b * d * r, thick, m, -1, 6, false)

func cord(a: Vector3, b: Vector3, sag: float, thickness := 0.024) -> void:
	var last := a
	for k in range(1, 13):
		var t := k / 12.0
		var p := a.lerp(b, t) + (Vector3.DOWN + Vector3.LEFT * (0.46 if storm else 0.1)) * sin(t * PI) * sag
		rod(last, p, thickness, rope, -1, 5, false)
		last = p

func porch(z: float, lamp: Material) -> void:
	# In the vestibule's own frame, looking out along -Z.
	for s: float in [-1.0, 1.0]:
		block(Vector3(s * 2.309, 2.31, z), Vector3(0.171, 3.69, 0.249), grit)
		for y: float in [0.64, 3.97]:
			block(Vector3(s * 1.82, y, z), Vector3(1.271, 0.239, 0.287), grit)
		var p := Vector3(s * 1.789, 2.997, z - 0.247)
		block(p + Vector3.BACK * 0.195, Vector3(0.259, 0.39, 0.169), copper)
		rod(p - Vector3.UP * 0.157, p + Vector3.UP * 0.157, 0.117, lamp, -1, 10)
		rod(p + Vector3.UP * 0.147, p + Vector3.UP * 0.276, 0.218, copper, 0.059, 12)
		for i in 8:
			var a := p + Vector3.RIGHT.rotated(Vector3.UP, i * PI / 4.0) * 0.132
			rod(a - Vector3.UP * 0.17, a + Vector3.UP * 0.17, 0.012, iron, -1, 4)
		rod(p - Vector3.UP * 0.239, p - Vector3.UP * 0.156, 0.053, copper, 0.174, 10)
	for j in 14:
		block(Vector3((j - 6.5) * 0.359, 4.085, z - 0.258), Vector3(0.093, 0.14, 0.499), copper)
	block(Vector3(0, 3.934, z - 0.033), Vector3(2.62, 0.267, 0.135), copper)
	for j in 7:
		block(Vector3((j - 3) * 0.266, 3.931, z - 0.11), Vector3(0.079, 0.079, 0.024), brass, 0.005, Basis(Vector3.BACK, PI * 0.25))

func tower(at: Vector3, top: float, windows: Array) -> void:
	for win: Array in windows:
		var b := Basis(Vector3.UP, -TAU * (float(win[0]) + 0.5) / 32.0)
		var y := (float(win[1]) + float(win[2])) * 0.5
		var radius := 5.2 - (y - 0.45) / 26.4
		var w := 2.0 * radius * sin(PI / 32.0)
		for r: float in [radius - 0.018, 3.38]:
			var p := at - b.z * r + Vector3.UP * y
			for s: float in [-1.0, 1.0]:
				block(p + b.x * s * w * 0.5 * r / radius, Vector3(0.082, 1.399, 0.165), copper, 0.012, b)
				block(p + Vector3.UP * s * 0.67, Vector3(w * r / radius + 0.23, 0.114, 0.284), grit, 0.015, b)
	# Rolled metal flashings and lantern cage. The storm leaves the lens dark.
	for y: float in [7.6, 11.2, 15.4, 19.0]:
		ring(at + Vector3.UP * y, 5.2 - (y - 0.45) / 26.4, 0.041, copper)
	var lens := at + Vector3.UP * (top + 4.35)
	for y: float in [0.89, 3.63, 3.83]:
		ring(lens + Vector3.UP * y, 2.601, 0.075, copper, Basis.IDENTITY, 24)
	for i in 9:
		ring(lens + Vector3.UP * (1.62 + i * 0.186), 1.089, 0.028, brass, Basis.IDENTITY, 16)
	for i in 12:
		var v := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0)
		rod(lens + v * 2.84 + Vector3.UP * 3.71, lens + v * 0.334 + Vector3.UP * 5.218, 0.061, copper)
		var p := at + v * 4.445 + Vector3.UP * (top - 2.23)
		beam(p, p + v * 1.629 + Vector3.UP * 1.966, 0.113, 0.164, iron)
	ring(at + Vector3.UP * (top - 0.212), 6.335, 0.118, copper)

func tread(c: Vector3, a: Vector3, b: Vector3) -> void:
	# Trace the uphill edge without closing any of the stair windows.
	rod(c + a * 0.712, c + a * 3.326, 0.023, brass, -1, 5, false)
	var hand := c + Vector3.UP * 0.911
	rod(hand + a * 3.26, hand + b * 3.26 + Vector3.UP * (5.0 / 26.0), 0.043, copper)
	rod(hand + a * 3.26, hand + a * 3.44 - Vector3.UP * 0.178, 0.023, iron)
	for t: float in [0.734, 3.128]:
		rod(c + a * t, c + a * t + Vector3.UP * 0.024, 0.039, iron, -1, 6, false)

func fasteners(xf: Transform3D) -> void:
	for x: float in [-2.718, -1.815, 1.815, 2.718]:
		var p := xf * Vector3(x, 0.046, 0.015)
		rod(p, p + Vector3.UP * 0.009, 0.031, iron, 0.023, 6, false)

func pier(z: float) -> void:
	var p := Vector3(36.8, 1.55, z)
	for y: float in [0.144, 0.768, 0.835, 0.902]:
		rod(p + Vector3.UP * y, p + Vector3.UP * (y + 0.057), 0.118, rope, -1, 8, false)
	rod(p + Vector3.UP * 1.117, p + Vector3.UP * 1.177, 0.137, copper, 0.107)
	if posmod(int(z), 12) == 10:
		cord(p + Vector3.UP * 0.851, p + Vector3(0, 0.851, 4), 0.351, 0.031)
		var ring_at := p + Vector3(0.23, 0.663, 0)
		var b := Basis(Vector3.BACK, PI * 0.5)
		ring(ring_at, 0.376, 0.093, orange, b, 24)
		for i in 4:
			var d := Vector3.UP.rotated(Vector3.RIGHT, PI * i * 0.5)
			var v := d.cross(Vector3.RIGHT) * 0.068
			rod(ring_at + d * 0.371 - v, ring_at + d * 0.371 + v, 0.101, cloth)
		cord(ring_at + Vector3.UP * 0.41, p + Vector3.UP * 1.116, 0.049)

func ship(frame: Transform3D) -> void:
	var old := kit.frame
	kit.frame = frame
	# One stay to each end of the broken mast, with a frayed piece of
	# canvas still caught on the aft line. Keep the hatch side clear.
	var lean := Basis(Vector3.BACK, 0.55)
	var mast := Vector3(-3.4, 8.0, 1.5)
	var head := mast + lean.y * 5.37
	for t: float in [-0.86, 0.96]:
		cord(head, Shore._hull_pt(t, 1.0, 1, 22, 7.6, 3.8), 0.61)
	for k in 5:
		var p := head + lean.y * (k - 2) * 0.116
		rod(p, p + lean.y * 0.075, 0.257, rope, -1, 10)
	for i in 7:
		var p := mast + lean.y * 6.44 + lean.x * rng.randf_range(-0.152, 0.152)
		rod(p, p + lean.y * rng.randf_range(0.17, 0.67), 0.069, planks, 0.003, 5)
	var st := kit._tool(cloth, frame * mast, false)
	var wind := Vector3(-1.0, 0.07, 0) if storm else Vector3(0.6, 0.05, 0)
	var prev_a := head
	var prev_b := mast
	for j in 14:
		var t := j / 13.0
		var v := head.lerp(Shore._hull_pt(-0.86, 1.0, 1, 22, 7.6, 3.8), t * 0.49)
		var a := v + (Vector3.DOWN + Vector3.LEFT * (0.46 if storm else 0.1)) * sin(PI * t * 0.49) * 0.61
		var b := a - lean.y * (1.0 - t) * rng.randf_range(2.47, 3.711) + wind * sin(t * PI)
		if j > 0 and j != 8:
			FortKit._poly(st, [prev_a, a, b], Vector3.RIGHT, frame)
			FortKit._poly(st, [prev_a, b, prev_b], Vector3.RIGHT, frame)
		prev_a = a
		prev_b = b
	for s: float in [-1.0, 1.0]:
		for i in 16:
			if s < 0 and i > 7: break
			var t := i / 8.0 - 1
			var a := Shore._hull_pt(t, 1.0, s, 22, 7.6, 3.8)
			var b := Shore._hull_pt(t + 0.125, 1.0, s, 22, 7.6, 3.8)
			beam(a, b, 0.162, 0.143, copper, 0.019)
			rod(a - Vector3.UP * 0.158, a + Vector3.UP * 0.115, 0.092, planks)
	for i in 5:
		ring(Vector3(-1.46, 3.711, -4.66), 0.26 + i * 0.054, 0.032, rope, Basis.IDENTITY, 14)
	kit.frame = old

func strand() -> void:
	# Bladderwrack, little groups of shell and pale shingle on the last
	# tide line. Sample the beach height so nothing hangs over the gullies.
	for i in 147:
		var x := rng.randf_range(-55, 55)
		var z := -7.71 + 2.67 * sin(x * 0.23) + rng.randf_range(-1.8, 1.8)
		var y := Shore.h(x, z)
		if y < 0.0 or y > 0.78 or absf(x - 34) < 3.4: continue
		var a := Vector3(x, y + 0.023, z)
		for j in rng.randi_range(2, 6):
			var p := a + Vector3(rng.randf_range(-0.387, 0.387), 0, rng.randf_range(-0.178, 0.178))
			p.y = Shore.h(p.x, p.z) - 0.023
			var r := rng.randf_range(0.032, 0.107)
			rod(p, p + Vector3.UP * r * 0.637, r, grit if j % 3 else cloth, r * 0.43, 6, false)
		if i % 3 == 0:
			for k in 4:
				var b := a + Vector3(rng.randf_range(0.03, 0.59), 0, rng.randf_range(-0.2, 0.2))
				b.y = Shore.h(b.x, b.z) + 0.047
				beam(a, b, 0.043, 0.026, copper, 0.0)
