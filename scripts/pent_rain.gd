extends Node3D
# ---------------------------------------------------------------------------
# The rain in the round hall: a thousand drops of glass on threads from its
# lantern, stopped where they were on their way down, over a black basin with
# water in it. pent_drop.gdshader draws them. `flash` is the lightning's, `blow`
# the gale's, when it has the lantern in.
# ---------------------------------------------------------------------------
const Build = preload("res://scripts/build.gd")
const THREADS := 250
const WIDE := 4.35
const TOP := 11.05

var art: RefCounted
var _drops: ShaderMaterial
var _threads: ShaderMaterial
var _boxes: Array[MultiMeshInstance3D] = []

static func low(r: float, a: float) -> float:
	return 2.75 + 2.5 * pow(r / WIDE, 1.5) + 0.35 * sin(a * 3.0 + r * 1.1)

func _init(a: RefCounted) -> void:
	art = a
	name = "GlassRain"
	var rng := RandomNumberGenerator.new()
	rng.seed = 1931
	var at: Array[Transform3D] = []
	var own: Array[Color] = []
	var lines: Array[Transform3D] = []
	var lown: Array[Color] = []
	for i in THREADS:
		var r := WIDE * sqrt((float(i) + 0.5) / float(THREADS))
		var ang := float(i) * 2.399963
		var o := Vector2(cos(ang), sin(ang)) * r + Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05))
		var y := low(r, ang) + rng.randf_range(-0.22, 0.35)
		var ph := rng.randf()
		# (the storm has had some of them down)
		if art.gale and rng.randf() < 0.30:
			y += rng.randf_range(1.2, 6.0)
		lines.append(Transform3D(Basis.IDENTITY, Vector3(o.x, TOP, o.y)))
		lown.append(Color(rng.randf(), clampf((TOP - y) / 12.0, 0.02, 1.0), ph, 0.0))
		var step := rng.randf_range(0.30, 0.6)
		while y < 9.6:
			var s := rng.randf_range(0.55, 1.15) * (1.15 if step < 0.6 else 0.9)
			at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.95, 1.35), s)), Vector3(o.x, y, o.y)))
			own.append(Color(rng.randf(), (TOP - y) / 12.0, ph, 0.0))
			y += step
			step *= rng.randf_range(1.35, 1.8)
	if art.gale:
		for q in 74:                           # (on the floor round the basin, and in it)
			var round_ := rng.randf() * TAU
			var r := rng.randf_range(0.3, 1.6) if q < 8 else rng.randf_range(2.4, 6.6)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
			at.append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.6, 1.1)), Vector3(cos(round_) * r, 0.045 if q >= 8 else 0.13, sin(round_) * r)))
			own.append(Color(rng.randf(), 0.0, 0.0, 0.0))
	_drops = art.dress(art.shaded("res://scripts/pent_drop.gdshader"))
	_threads = art.shaded("res://scripts/pent_thread.gdshader")
	_lay(_drop(), at, own, _drops)
	_lay(_line(), lines, lown, _threads)
	if art.gale:
		blow(1.0)

func _lay(mesh: Mesh, at: Array[Transform3D], own: Array[Color], m: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, own[i])
	var mi := MultiMeshInstance3D.new()
	Build.props(mi, {multimesh = mm, material_override = m, layers = 2 | 4, cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		custom_aabb = AABB(Vector3(-7.5, 0.0, -7.5), Vector3(15.0, 12.0, 15.0))})
	add_child(mi)
	_boxes.append(mi)

static func _drop() -> Mesh:
	var prof := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.034, 0.010), Vector2(0.052, 0.040), Vector2(0.049, 0.072), Vector2(0.030, 0.118), Vector2(0.012, 0.165), Vector2(0.0, 0.215)])
	const N := 8
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for j in prof.size():
		var d := prof[mini(j + 1, prof.size() - 1)] - prof[maxi(j - 1, 0)]
		var q := Vector2(d.y, -d.x).normalized()
		if j == 0:
			q = Vector2(0.0, -1.0)
		for i in N + 1:
			var a := TAU * float(i) / float(N)
			v.append(Vector3(cos(a) * prof[j].x, prof[j].y - 0.215, sin(a) * prof[j].x))
			n.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
	for j in prof.size() - 1:
		for i in N:
			var k := j * (N + 1) + i
			if j > 0:
				ix.append_array(PackedInt32Array([k, k + 1, k + N + 1]))
			if j < prof.size() - 2:
				ix.append_array(PackedInt32Array([k + 1, k + N + 2, k + N + 1]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

static func _line() -> Mesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	const P := 6
	for j in P + 1:
		for x: float in [-0.5, 0.5]:
			v.append(Vector3(x, -float(j) / float(P), 0.0))
	for j in P:
		var k := j * 2
		ix.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func flash(v: float) -> void:
	_threads.set_shader_parameter("flash", v)      # (the drops are told with everything else)

func blow(k: float) -> void:
	for m: ShaderMaterial in [_drops, _threads]:
		m.set_shader_parameter("gust", k)

func shroud(much: float) -> void:
	_threads.set_shader_parameter("left", much)      # (the drops are told with everything else)
