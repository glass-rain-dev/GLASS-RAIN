extends RefCounted
# A shared edge profile for the close meshes. The narrow faces catch the sky
# as the hand turns. Carry their wear mask in UV2.x so that the paint can rub
# through on the ridge without putting a light line round every silhouette.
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
	for i in 470:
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
	var end := minf(minf(r*0.56, h.z*0.32),0.0022)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0,1.0]:
		var a := _ring(h.x-end,h.y-end,r-end*0.5,side*h.z)
		var b := _ring(h.x,h.y,r,side*(h.z-end))
		for i in 8:
			var j := (i+1)%8
			var n := Vector3.BACK*side
			var t := (b[j]-b[i]).cross(Vector3.BACK).normalized()
			_face(st,[Vector3(0,0,side*h.z),a[i],a[j]],n,0.0)
			_face(st,[a[i],a[j],b[j],b[i]],(n+t).normalized(),1.0)
			if side>0.0:
				var offset := Vector3.FORWARD*(h.z-end)*2.0
				_face(st,[b[i],b[j],b[j]+offset,b[i]+offset],t,0.58 if i%2 else 0.0)
	st.index()
	var mesh := st.commit()
	_blocks[key] = mesh
	return mesh

static func _ring(x: float,y: float,r: float,z: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(x-r,y,z),Vector3(-x+r,y,z),Vector3(-x,y-r,z),Vector3(-x,-y+r,z),
		Vector3(-x+r,-y,z),Vector3(x-r,-y,z),Vector3(x,-y+r,z),Vector3(x,y-r,z)])

static func _face(st: SurfaceTool, pts: Array, n: Vector3, wear: float) -> void:
	var reverse := ((pts[1]-pts[0]) as Vector3).cross(pts[2]-pts[0]).dot(n)>0.0
	st.set_normal(n)
	st.set_uv2(Vector2(wear,1.0))
	for i in range(1,pts.size()-1):
		st.add_vertex(pts[0])
		st.add_vertex(pts[i+1 if reverse else i])
		st.add_vertex(pts[i if reverse else i+1])
