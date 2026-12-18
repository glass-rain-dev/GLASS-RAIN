extends RefCounted
# Cross-sections on the local Y axis. Each row is [height, half-width,
# half-depth, z, optional x]. Low exponents square off folded steel. The
# same surfaces as the surrounding kit collect all the details on a joint.
static func shell(st: SurfaceTool, rows: Array, power := 1.0, sides := 16, xf := Transform3D.IDENTITY) -> void:
	var last := PackedVector3Array()
	var ln := PackedVector3Array()
	for j in rows.size():
		var r: Array = rows[j]
		var row := PackedVector3Array()
		var norms := PackedVector3Array()
		var c := Vector3(r[4] if r.size()>4 else 0.0, r[0], r[3])
		var ra: Array = rows[maxi(0,j-1)]
		var rb: Array = rows[mini(rows.size()-1,j+1)]
		for i in sides:
			var p := Vector2.from_angle(TAU*i/sides)
			var a := p.sign()*Vector2(pow(absf(p.x),power),pow(absf(p.y),power))
			var n := p.sign()*Vector2(pow(absf(p.x),2.0-power),pow(absf(p.y),2.0-power))
			n = (n/Vector2(r[1],r[2])).normalized()
			var dx: float = (rb[4] if rb.size()>4 else 0.0)-(ra[4] if ra.size()>4 else 0.0)
			var drift := Vector2(dx,rb[3]-ra[3]) + a*Vector2(rb[1]-ra[1],rb[2]-ra[2])
			var slope := -n.dot(drift)/maxf(0.0001,rb[0]-ra[0])
			norms.append(xf.basis*Vector3(n.x,slope,n.y).normalized())
			row.append(xf*(c+Vector3(a.x*r[1],0.0,a.y*r[2])))
		for i in sides:
			var k := (i+1)%sides
			if j>0:
				st.set_normal(ln[i])
				st.add_vertex(last[i])
				st.set_normal(ln[k])
				st.add_vertex(last[k])
				st.set_normal(norms[i])
				st.add_vertex(row[i])
				st.set_normal(norms[i])
				st.add_vertex(row[i])
				st.set_normal(ln[k])
				st.add_vertex(last[k])
				st.set_normal(norms[k])
				st.add_vertex(row[k])
			if j==0 or j==rows.size()-1:
				st.set_normal(xf.basis.y*(-1.0 if j==0 else 1.0))
				st.add_vertex(xf*c)
				st.add_vertex(row[k if j==0 else i])
				st.add_vertex(row[i if j==0 else k])
		last=row
		ln=norms

# A tapered cord, spur or tendon. Keep the same radial frame round bends.
static func strand(st: SurfaceTool, path: Array, radii: Array, sides := 8) -> void:
	var last := PackedVector3Array()
	var prev := PackedVector3Array()
	var axis := Vector3.BACK
	for j in path.size():
		var a := maxi(0,j-1)
		var b := mini(path.size()-1,j+1)
		var d: Vector3 = path[b]-path[a]
		var base := d.normalized()
		if absf(axis.dot(base))>0.97:
			axis=Vector3.RIGHT if absf(base.x)<0.8 else Vector3.UP
		axis = axis.slide(base).normalized()
		var row := PackedVector3Array()
		var normals := PackedVector3Array()
		for i in sides:
			var n := axis.rotated(base,-TAU*i/sides)
			row.append(path[j]+n*radii[j])
			normals.append((n-base*(radii[b]-radii[a])/maxf(d.length(),0.001)).normalized())
		if j>0:
			for i in sides:
				var k := (i+1)%sides
				for v in [i,k,i+sides,i+sides,k,k+sides]:
					st.set_normal(prev[v] if v<sides else normals[v-sides])
					st.add_vertex(last[v] if v<sides else row[v-sides])
		last=row
		prev=normals

static func surface() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func attach(parent: Node3D, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi
