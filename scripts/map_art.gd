extends RefCounted
# Visual detail for the map builders. Everything goes into the level's
# existing material batches with no collision or navigation geometry.
const FortKit = preload("res://scripts/fortkit.gd")
const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")

var kit: FortKit
var rng := RandomNumberGenerator.new()

func _init(batch: FortKit, sd: int) -> void:
	kit = batch
	rng.seed = sd

static func surface(shader: Shader, parameters: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for key in parameters:
		m.set_shader_parameter(key, parameters[key])
	return m

func block(p: Vector3, size: Vector3, m: Material, bevel := 0.012, b := Basis.IDENTITY, shadow := true) -> void:
	kit.box(size, Transform3D(b, p), m, false, bevel, shadow)

func rod(a: Vector3, b: Vector3, r: float, m: Material, tip := -1.0, sides := 8, shadow := true) -> void:
	var length := a.distance_to(b)
	if length < 0.0001: return
	var rot := Basis(Quaternion(Vector3.UP, (b - a) / length))
	kit.cyl(r, r if tip < 0.0 else tip, length, Transform3D(rot, (a + b) * 0.5), m, false, sides, shadow)

func beam(a: Vector3, b: Vector3, w: float, depth: float, m: Material, bevel := 0.01) -> void:
	var d := b - a
	if d.length_squared() < 0.000001: return
	var up := Vector3.BACK if absf(d.normalized().y) > 0.995 else Vector3.UP
	block((a + b) * 0.5, Vector3(w, depth, d.length()), m, bevel, Basis.looking_at(d, up))

# A wedge of a vaulted surround, extruded along local Z. The same
# cross section works as a fan of voussoirs or a deep arch soffit.
func wedge(xf: Transform3D, a: Vector2, b: Vector2, c: Vector2, d: Vector2, depth: float, m: Material) -> void:
	xf = kit.frame * xf
	var st := kit._tool(m, xf.origin, true)
	var front: Array = []
	var rear: Array = []
	var mid := (a + b + c + d) * 0.25
	for v: Vector2 in [a, b, c, d]:
		front.append(Vector3(v.x, v.y, depth * 0.5))
		rear.append(Vector3(v.x, v.y, -depth * 0.5))
	for i in 4:
		var j := (i + 1) % 4
		var edge: Vector3 = front[j] - front[i]
		if edge.length_squared() < 0.000001: continue
		var n := Vector3(-edge.y, edge.x, 0).normalized()
		if n.dot(front[i] - Vector3(mid.x, mid.y, 0)) < 0: n = -n
		FortKit._poly(st, [front[i], front[j], rear[j], rear[i]], n, xf)
	FortKit._poly(st, front, Vector3.BACK, xf)
	FortKit._poly(st, rear, Vector3.FORWARD, xf)

func arch(xf: Transform3D, radius: float, rise: float, band: float, depth: float, count: int, material: Material, gap := 0.012) -> void:
	var inner := Vector2(radius, rise)
	for i in count:
		var a := Vector2.from_angle(PI * i / count + gap / radius)
		var b := Vector2.from_angle(PI * (i + 1) / count - gap / radius)
		var width := band * (1.28 if i * 2 + 1 == count else rng.randf_range(0.97, 1.03))
		var outer := inner + Vector2.ONE * width
		wedge(xf, a * inner, b * inner, b * outer, a * outer, depth * rng.randf_range(0.94, 1.045), material)
