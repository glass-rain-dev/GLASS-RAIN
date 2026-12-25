extends RefCounted
# First-person parts shared by the guns, optics and wrist blade. Coordinates here are thousandths
# of a scene unit. Each moving assembly shares one cached mesh across maps.
# UV2 records edge polish and local occlusion for the existing gun finish.
const Finish = preload("res://scripts/view_finish.gd")
const SIDE := Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
const UP := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const FRONT := Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD)

static var _cache := {}
var _tools := {}

func fit(parent: Node3D, build: Callable, materials: Dictionary) -> MeshInstance3D:
	var key: String = get_script().resource_path + ':' + str(build.get_method())
	if not _cache.has(key):
		build.call()
		var mesh := ArrayMesh.new()
		for mat: String in _tools:
			var t: SurfaceTool = _tools[mat]
			t.index()
			t.commit(mesh)
			mesh.surface_set_name(mesh.get_surface_count()-1, mat)
		_tools.clear()
		_cache[key] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = _cache[key]
	for i in instance.mesh.get_surface_count():
		instance.set_surface_override_material(i, materials[instance.mesh.surface_get_name(i)])
	parent.add_child(instance)
	return instance

func _tool(mat: String) -> SurfaceTool:
	if not _tools.has(mat):
		var t := SurfaceTool.new()
		t.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[mat] = t
	return _tools[mat]

func _face(mat: String, points: Array, normal: Vector3, wear := 0.0, shade := 1.0) -> void:
	Finish._face(_tool(mat), points, normal, wear, shade)

func _join(mat: String, a: PackedVector3Array, b: PackedVector3Array, wear := 0.0, shade := 1.0) -> void:
	for i in a.size():
		var j := (i+1) % a.size()
		var n := (a[j]-a[i]).cross(b[i]-a[i]).normalized()
		_face(mat,[a[i],a[j],b[j],b[i]],n,wear,shade)

# Extrude an outline, including concave profiles such as the open sight notch.
# Offset adjacent edges to keep the chamfer the same width around every corner.
func _profile(mat: String, path: PackedVector2Array, lo: float, hi: float, bevel := 0.0, axes := Basis.IDENTITY, shade := 1.0, offset := Vector3.ZERO) -> void:
	if Geometry2D.is_polygon_clockwise(path):
		path.reverse()
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for i in path.size():
		var p := path[i]
		var e := (p-path[i-1]).normalized()
		var f := (path[(i+1)%path.size()]-p).normalized()
		var inset := p - (e+f).orthogonal() * (bevel/maxf(0.1,1.0+e.dot(f)))
		low.append((offset+axes*Vector3(p.x,p.y,lo+bevel))*0.001)
		high.append((offset+axes*Vector3(p.x,p.y,hi-bevel))*0.001)
		front.append((offset+axes*Vector3(inset.x,inset.y,lo))*0.001)
		back.append((offset+axes*Vector3(inset.x,inset.y,hi))*0.001)
	if bevel > 0:
		_join(mat,front,low,0.73,shade)
		_join(mat,high,back,0.83,shade)
	_join(mat,low,high,0.08,shade)
	var tris := Geometry2D.triangulate_polygon(path)
	for k in range(0,tris.size(),3):
		var a := tris[k]
		var b := tris[k+1]
		var c := tris[k+2]
		_face(mat,[front[a],front[b],front[c]],-axes.z,0.03,shade)
		_face(mat,[back[a],back[b],back[c]],axes.z,0.03,shade)

func _block(mat: String, p: Vector3, size: Vector3, bevel := 0.0, b := Basis.IDENTITY) -> void:
	var h := size*0.5
	_profile(mat,[Vector2(-h.x,-h.y),Vector2(h.x,-h.y),Vector2(h.x,h.y),Vector2(-h.x,h.y)],
		-h.z,h.z,minf(bevel,h[h.min_axis_index()]*0.82),b,1.0,p)

# Revolve a radius/depth section about local +Z. The profile runs around
# the inside too, so openings like the muzzle and hammer eye can be seen into.
func _turn(mat: String, centre: Vector3, section: Array, axes := Basis.IDENTITY, sides := 24) -> void:
	var last := PackedVector3Array()
	for row: Vector3 in section:
		var ring := PackedVector3Array()
		for i in sides:
			var a := i*TAU/sides
			ring.append((centre+axes*Vector3(row.x*cos(a),row.x*sin(a),row.y))*0.001)
		if not last.is_empty():
			_join(mat,last,ring,maxf(row.z,0),minf(1,1+row.z))
		last = ring

func _pin(mat: String, p: Vector3, r: float, axes := Basis.IDENTITY) -> void:
	_turn(mat,p,[Vector3(r,0,0),Vector3(r,0.22,-0.56),Vector3(0.82*r,0.28,-0.77),
		Vector3(0.79*r,0.6,0.34),Vector3(0.67*r,0.86,0.88),Vector3(0.01,0.86,0.09)],axes,16)
