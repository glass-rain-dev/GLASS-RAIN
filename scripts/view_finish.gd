extends RefCounted
# Local-space grain and low-contrast edge wear for the first-person meshes.
const Tex = preload("res://scripts/tex.gd")
const Build = preload("res://scripts/build.gd")
const Finish = preload("res://scripts/view_finish.gdshader")

static var _blocks := {}
static var _patina: Texture2D
var _surfaces := {}

# The same small sheet supplies broad patches of oil, a fine tooth and scuffs
# at three lengths. Wrap the lines at both borders before making mipmaps.
static func patina() -> Texture2D:
	if _patina:
		return _patina
	const N := Tex.SIZE
	var rng := RandomNumberGenerator.new()
	rng.seed = 61129
	var oil := Tex._layer(4922, 0.022, 4)
	var tooth := Tex._layer(4923, 0.52, 2)
	var data := PackedByteArray()
	data.resize(3*N*N)
	for i in N*N:
		data[3*i] = oil[i]
		data[3*i+1] = tooth[i]
	for i in 260:
		var dir := Vector2.RIGHT.rotated(rng.randf_range(-0.4,0.4) if i%3 else rng.randf()*PI)
		var origin := Vector2(rng.randf()*N, rng.randf()*N)
		var steps := rng.randi_range(8, 92 if i%9==0 else 34)
		var ink := rng.randf_range(0.24, 1.0)
		for j in steps:
			var p := origin + dir * (j * 0.58)
			var f := ink * sin(PI * j / steps)
			var k := (posmod(floori(p.y), N)*N + posmod(floori(p.x), N))*3+2
			data[k] = maxi(data[k], int(255.0*f))
	_patina = Tex._tex(data,N)
	return _patina

func surface(mat: Material) -> Material:
	var m := mat as StandardMaterial3D
	if not m or not m.uv1_triplanar or not m.albedo_texture or m.emission_enabled:
		return mat
	if _surfaces.has(m):
		return _surfaces[m]
	var skin := ShaderMaterial.new()
	skin.shader = Finish
	skin.set_shader_parameter("base", m.albedo_texture)
	skin.set_shader_parameter("relief", m.normal_texture)
	skin.set_shader_parameter("gloss", m.roughness_texture)
	skin.set_shader_parameter("patina", patina())
	skin.set_shader_parameter("pigment", m.albedo_color)
	skin.set_shader_parameter("grain", m.uv1_scale.x)
	skin.set_shader_parameter("tooth", m.normal_scale)
	skin.set_shader_parameter("metal", m.metallic)
	skin.set_shader_parameter("matte", m.roughness)
	skin.set_shader_parameter("timber", m.has_meta(&"timber"))
	skin.set_shader_parameter("ferrous", m.has_meta(&"ferrous"))
	_surfaces[m] = skin
	return skin

# Four rings, continuous across the ends. A single watertight mesh replaces
# overlapping boxes and their coplanar end faces. Its material lives on the
# instance, so the same mesh serves every repeat and every map.
static func block(size: Vector3, bevel := 0.0) -> ArrayMesh:
	var key := Vector4(size.x,size.y,size.z,bevel)
	if _blocks.has(key):
		return _blocks[key]
	var h := size * 0.5
	var r := minf(minf(h.x,h.y)*0.43, bevel if bevel>0.0 else minf(0.0032, size[size.min_axis_index()]*0.155))
	var end := minf(minf(r*0.4, h.z*0.3),0.0016)
	var rolled := r >= 0.0018
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0,1.0]:
		var a := _ring(h.x-end,h.y-end,r-end*0.5,side*h.z,rolled)
		var b := _ring(h.x,h.y,r,side*(h.z-end),rolled)
		for i in b.size():
			var j := (i+1)%b.size()
			var n := Vector3.BACK*side
			var t := (b[j]-b[i]).cross(Vector3.BACK).normalized()
			_face(st,[Vector3(0,0,side*h.z),a[i],a[j]],n,0.0)
			_face(st,[a[i],a[j],b[j],b[i]],(n+t).normalized(),1.0)
			if side>0.0:
				var offset := Vector3.FORWARD*(h.z-end)*2.0
				var wear := 0.58 if i%2 else 0.0
				if rolled:
					wear = [0.82, 0.0, 0.82, 0.23][i%4]
				_face(st,[b[i],b[j],b[j]+offset,b[i]+offset],t,wear)
	st.index()
	var mesh := st.commit()
	_blocks[key] = mesh
	return mesh

static func _ring(x: float,y: float,r: float,z: float,rolled: bool) -> PackedVector3Array:
	var outline := PackedVector3Array([Vector3(x-r,y,z),Vector3(-x+r,y,z),Vector3(-x,y-r,z),Vector3(-x,-y+r,z),
		Vector3(-x+r,-y,z),Vector3(x-r,-y,z),Vector3(x,-y+r,z),Vector3(x,y-r,z)])
	if not rolled:
		return outline
	# Ease the shoulders of each broad bevel. The thin facets take the
	# highlight as the object moves without outlining the whole face.
	var ring := PackedVector3Array()
	var roll := minf(r * 0.24, 0.00085)
	for i in outline.size():
		ring.append(outline[i].move_toward(outline[i-1], roll))
		ring.append(outline[i].move_toward(outline[(i+1)%outline.size()], roll))
	return ring

static func _face(st: SurfaceTool, pts: Array, n: Vector3, wear: float, shade := 1.0) -> void:
	var reverse := ((pts[1]-pts[0]) as Vector3).cross(pts[2]-pts[0]).dot(n)>0.0
	st.set_normal(n)
	st.set_uv2(Vector2(wear,shade))
	for i in range(1,pts.size()-1):
		st.add_vertex(pts[0])
		st.add_vertex(pts[i+1 if reverse else i])
		st.add_vertex(pts[i if reverse else i+1])

# Small, unpainted impressions on the larger flat surfaces. Each row is a
# section through the relief, from its dark perimeter to its centre.
# UV2.x carries polish, UV2.y carries the shadow under the rolled edge.
const SIDE := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
const TOP := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
const STUD := [
	Vector4(1.0, 0.018, 0.06, 0.35), Vector4(0.84, 0.024, 0.0, 0.12),
	Vector4(0.76, 0.24, 0.78, 0.94), Vector4(0.59, 0.31, 0.42, 1.0),
	Vector4(0.34, 0.31, 0.13, 0.91), Vector4(0.26, 0.16, 0.0, 0.2),
]
const PRESS := [
	Vector4(1.0, 0.01, 0.0, 0.45), Vector4(0.90, 0.04, 0.07, 0.64),
	Vector4(0.69, 0.26, 0.30, 0.97), Vector4(0.44, 0.32, 0.08, 1.0),
]
static var _reliefs := {}

func relief(parent: Node3D, mat: Material, key: String, marks: Array) -> void:
	if not _reliefs.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mark: Array in marks:
			_stamp(st, mark[0], mark[1], mark[2], mark[3] if mark.size() > 3 else 0.0)
		st.index()
		_reliefs[key] = st.commit()
	var node := MeshInstance3D.new()
	Build.props(node, {mesh = _reliefs[key], material_override = surface(mat)})
	parent.add_child(node)

# Work on a local plane in thousandths of a scene unit. A straight middle
# section makes an elongated pressing with two rounded ends.
static func _stamp(st: SurfaceTool, basis: Basis, at: Vector3, radius: float, span: float) -> void:
	var profile := PRESS if span > 0.0 else STUD
	var previous := PackedVector3Array()
	for section: Vector4 in profile:
		var ring := PackedVector3Array()
		for side in [-1.0, 1.0]:
			for i in 9:
				if span == 0.0 and i == 8:
					continue
				var v := Vector2.from_angle(PI * (float(i) / 8.0 - 0.5)) * float(side) * radius * section.x
				v.x += float(side) * span * 0.5
				ring.append((at + basis * Vector3(v.x, v.y, radius * section.y)) * 0.001)
		if not previous.is_empty():
			for i in ring.size():
				var j := (i + 1) % ring.size()
				var slope := (previous[j] - previous[i]).cross(ring[i] - previous[i]).normalized()
				_face(st, [previous[i], previous[j], ring[j], ring[i]], slope, section.z, section.w)
		previous = ring
	var last: Vector4 = profile.back()
	_face(st, Array(previous), basis.z, last.z, last.w)
