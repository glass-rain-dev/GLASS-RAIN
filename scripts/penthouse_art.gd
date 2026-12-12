extends "res://scripts/map_art.gd"

const CLOTH := [
	["891e21", "20283c", "c7a064"],
	["162945", "792322", "cdad72"],
	["bdab88", "344f4d", "8b4829"],
	["263438", "553c36", "c8ac80"]
]

var inlay := Build.mat({albedo_color = Color("183438"), roughness = 0.29, metallic = 0.17})
var brass: Material
var cream: Material
var dark: Material
var lapis := Build.mat({albedo_color = Color("203954"), roughness = 0.18, metallic = 0.41})
var grain := Tex.masonry_grain()
var prints := []
var storm := false
var masks := Vector2i.ZERO

func prepare(m: Dictionary, rain: bool, bays: Array) -> Dictionary:
	brass = m.brass
	cream = m.cream
	dark = m.nero
	storm = rain
	if storm:
		for bay in bays:
			masks[bay[0]] |= 1 << bay[1]
	for i in 6:
		prints.append(surface(preload("res://scripts/penthouse_print.gdshader"), {paper = grain, plate = i}))
	var swaps := {}
	for pair in [[m.marble, 0], [m.nero, 1], [m.wainscot, 2], [m.brass, 3], [m.gilt, 3], [m.walnut, 6]]:
		swaps[pair[0]] = finish(pair[1])
	for key in ["plaster", "ceiling", "ceilwarm", "ceilgold", "ceilblue", "ceildark", "cream"]:
		swaps[m[key]] = finish(4, m[key].albedo_color)
	for key in ["study", "lounge", "kitchen", "bedroom", "library", "dining"]:
		var old: StandardMaterial3D = m.finish[key]
		swaps[old] = finish(5 if key in ["library", "bedroom", "dining"] else 4, old.albedo_color)
	return swaps

func finish(kind: int, tint := Color.WHITE) -> ShaderMaterial:
	return surface(preload("res://scripts/penthouse_finish.gdshader"), {grain = grain, finish = kind, tint = tint, storm = storm})

func rug(w: float, d: float, index: int) -> ShaderMaterial:
	var palette: Array = CLOTH[index]
	return surface(preload("res://scripts/penthouse_rug.gdshader"), {
		grain = grain, extent = Vector2(w, d), design = index, storm = storm, broken = masks,
		ground = Color(palette[0]), border = Color(palette[1]), braid = Color(palette[2])
	})

# Exposed brass fretwork on the six thresholds of the central gallery.
func transom(at: Vector3, along: bool, w: float) -> void:
	var old := kit.frame
	kit.frame = Transform3D(Basis(Vector3.UP, 0.0 if along else PI * 0.5), at)
	for s: float in [-1.0, 1.0]:
		block(Vector3(0, 3.74, s * 0.16), Vector3(w - 0.16, 1.07, 0.061), inlay)
		for y: float in [3.166, 3.319, 4.163, 4.322]:
			block(Vector3(0, y, s * 0.212), Vector3(w - 0.02, 0.046, 0.106), brass)
		for k in 18:
			var x := (k - 8.5) * (w - 0.33) / 18.0
			var c := Vector3(x, 3.741, s * 0.207)
			for dx: float in [-1.0, 1.0]:
				beam(c + Vector3.DOWN * 0.416, c + Vector3.RIGHT * dx * 0.184, 0.023, 0.036, brass, 0.003)
				beam(c + Vector3.UP * 0.416, c + Vector3.RIGHT * dx * 0.184, 0.023, 0.036, brass, 0.003)
			if k % 3 == 1:
				block(c, Vector3(0.105, 0.105, 0.06), cream, 0.005, Basis(Vector3.BACK, PI * 0.25))
	kit.frame = old

func panel(xf: Transform3D, w: float) -> void:
	var old := kit.frame
	kit.frame = xf
	for side: float in [-1, 1]:
		var x := side * (w * 0.5 - 0.056)
		for sign_y: float in [-1, 1]:
			var v := Vector3(x, sign_y * 1.417, 0.023)
			beam(v - Vector3.RIGHT * side * 0.18, v - Vector3.UP * sign_y * 0.18, 0.018, 0.019, brass, 0.002)
			block(v - Vector3(side * 0.041, sign_y * 0.041, 0), Vector3(0.048, 0.048, 0.023), brass, 0.004, Basis(Vector3.BACK, PI * 0.25))
		block(Vector3(x, 0, 0.009), Vector3(0.019, 2.83, 0.022), brass, 0.002)
		block(Vector3(0, side * 1.417, 0.009), Vector3(w - 0.1, 0.019, 0.022), brass, 0.002)
	kit.frame = old

# A celestial globe on the original plinth. Graduations follow the tilted
# ecliptic and the moon sits on the meridian, below the skylight.
func sphere() -> void:
	var c := Vector3.UP * 1.55
	var ecliptic := Basis(Vector3.RIGHT, 0.41)
	for i in 72:
		var b := ecliptic * Basis(Vector3.UP, TAU * i / 72.0)
		var size := 0.134 if i % 6 == 0 else 0.058
		block(c + b.z * 0.583, Vector3(0.017, size, 0.042), brass, 0.003, b)
		if i % 6 == 0:
			rod(c + b.z * 0.587, c + b.z * 0.687, 0.039, brass, 0.017)
	for k in 48:
		var angle := k * TAU / 48
		var b := Basis(Vector3.BACK, angle)
		var v := c + b.y * 0.656
		block(v, Vector3(0.021, 0.089 if k % 4 == 0 else 0.052, 0.038), brass, 0.004, b)
		if k % 6 == 0:
			rod(c + b.y * 0.154, c + b.y * 0.294, 0.015, brass, 0.003, 6)
	for i in 6:
		var p := Vector3.UP * (0.634 + i * 0.056)
		rod(p, p + Vector3.UP * 0.032, 0.133 - i * 0.014, brass, -1.0, 16)
	for s: float in [-1, 1]:
		block(Vector3(0, 0.35, s * 1.00), Vector3(1.99, 0.034, 0.03), brass)
		block(Vector3(s * 1.00, 0.35, 0), Vector3(0.03, 0.034, 1.99), brass)
		block(Vector3(0, 0.237, s * 1.0), Vector3(0.511, 0.117, 0.025), brass)
		for v in 5:
			block(Vector3(0, 0.269 - 0.018 * v, s * 1.014), Vector3(0.289 + (v % 2) * 0.147, 0.007, 0.006), dark, 0.001)

func lifts() -> void:
	for x: float in [-2.2, 2.2]:
		var p := Vector3(x, 0, 32.55)
		for s: float in [-1.0, 1.0]:
			for k in 6:
				var v := p + Vector3(s * (0.158 + k * 0.089), 0, 0)
				var shoulder := v + Vector3.UP * (1.361 + 0.105 * k)
				rod(v + Vector3.UP * 0.151, shoulder, 0.013, dark, -1, 6)
				rod(shoulder, p + Vector3(s * 0.038, 1.48 + 0.158 * k, 0), 0.013, dark, -1, 6)
			block(p + Vector3(s * 1.12, 1.71, -0.033), Vector3(0.123, 3.42, 0.128), brass)
		block(p + Vector3(0, 3.423, -0.04), Vector3(2.36, 0.113, 0.162), brass)
		block(p + Vector3(0, 3.646, -0.041), Vector3(1.8, 0.289, 0.112), inlay)
		for i in 11:
			block(p + Vector3((i - 5) * 0.146, 3.656, -0.112), Vector3(0.034, 0.176, 0.068), brass)
