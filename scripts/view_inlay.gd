extends RefCounted
# Daybreak's kit. Each piece of relief is drawn in a local plane on the
# moving model, and batched once per pivot. Colours go into the vertices,
# including the darker rebates and the narrow glints along a rolled edge.
const ViewFinish = preload("res://scripts/view_finish.gd")
const Build = preload("res://scripts/build.gd")
const Ink = preload("res://scripts/view_inlay.gdshader")
const SIDE := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
const TOP := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const BLACK := Color("10131b")
const GRAPHITE := Color("303844")
const SLATE := Color("596370")
const NICKEL := Color("a9b1b1")
const BRASS := Color("da9b4c")
const OCHRE := Color("d57c24")
const IVORY := Color("ead8aa")
const COPPER := Color("af543a")
const GREEN := Color("5a674a")
const BLUE := Color("235966")
static var _library := {}
static var _mat: ShaderMaterial
var _st := SurfaceTool.new()
var _plane := Transform3D.IDENTITY
var _parent: Node3D
var _name: String

# The line art uses a thousand units to a Godot unit. Build at that scale
# to keep the normals on very short strokes well conditioned.
func _begin(parent: Node3D, key: String) -> bool:
	_parent = parent
	_name = key
	if _library.has(key):
		_attach(_library[key])
		return false
	_plane = Transform3D.IDENTITY
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return true

func _end() -> void:
	_st.index()
	var mesh := _st.commit()
	_library[_name] = mesh
	_attach(mesh)

func _attach(mesh: ArrayMesh) -> void:
	if not _mat:
		_mat = ShaderMaterial.new()
		_mat.shader = Ink
		_mat.set_shader_parameter("patina", ViewFinish.patina())
	var node := MeshInstance3D.new()
	Build.props(node,{mesh = mesh, material_override = _mat, name = "Inlay_"+_name})
	_parent.add_child(node)

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b-a).cross(c-a)
	if n.length_squared()<0.000001: return
	_st.set_color(col.srgb_to_linear())
	_st.set_normal(n.normalized())
	_st.add_vertex(a*0.001)
	_st.add_vertex(c*0.001)
	_st.add_vertex(b*0.001)

func _point(p: Vector2,h: float) -> Vector3:
	return _plane * Vector3(p.x,p.y,h)

# A convex face with a darker wall and a turned lip.
func _tile(path: PackedVector2Array, h: float, col: Color, depth := 0.0, lip := 0.0) -> void:
	var mid := Vector2.ZERO
	for v in path: mid += v
	mid /= path.size()
	var core := _point(mid,h)
	for i in path.size():
		var a := path[i]
		var b := path[(i+1)%path.size()]
		var u := _point(a.move_toward(mid,lip),h)
		var v := _point(b.move_toward(mid,lip),h)
		_tri(core,u,v,col)
		if depth<=0.0: continue
		var s := _point(a,h-depth)
		var t := _point(b,h-depth)
		var edge := col.lerp(NICKEL,0.35) if lip>0.0 else col.darkened(0.42)
		_tri(s,t,v,edge)
		_tri(s,v,u,edge)

func _panel(x: float,y: float,w: float,h: float,k: float,z: float,col: Color,d := 0.0,l := 0.0) -> void:
	var a := x-w*0.5
	var b := x+w*0.5
	var c := y-h*0.5
	var e := y+h*0.5
	_tile([Vector2(a+k,c),Vector2(b-k,c),Vector2(b,c+k),Vector2(b,e-k),Vector2(b-k,e),Vector2(a+k,e),Vector2(a,e-k),Vector2(a,c+k)],z,col,d,l)

func _line(a: Vector2,b: Vector2,w: float,z: float,col: Color) -> void:
	var t := (a-b).normalized().orthogonal()*w*0.5
	var p := _point(a-t,z)
	var q := _point(b-t,z)
	var s := _point(b+t,z)
	var u := _point(a+t,z)
	_tri(p,q,s,col)
	_tri(p,s,u,col)

func _disc(p: Vector2,r: float,z: float,col: Color,n := 16,d := 0.0) -> void:
	var path := PackedVector2Array()
	for i in n: path.append(p+Vector2.from_angle(TAU*i/n)*r)
	_tile(path,z,col,d,d*0.42)

func _pin(x: float,y: float,z: float,r := 3.0) -> void:
	var p := Vector2(x,y)
	_disc(p,r*1.3,z,BLACK)
	_disc(p,r,z+0.7,NICKEL,10,0.7)
	_disc(p,r*0.56,z+0.78,BLACK,6)

func _sun(p: Vector2,r: float,z: float,col: Color) -> void:
	_disc(p,r*0.45,z,col,24)
	for i in 13:
		var dir := Vector2.from_angle(PI*i/12.)
		_line(p+dir*r*0.54,p+dir*r*(0.82 if i%2 else 1.0),r*0.083,z,col)
	_line(p+Vector2(-r,-0.20*r),p+Vector2(r,-0.20*r),r*0.13,z+0.05,col)
	_line(p+Vector2(-0.8*r,-0.52*r),p+Vector2(0.8*r,-0.52*r),r*0.11,z,col)
	_line(p+Vector2(-0.5*r,-0.74*r),p+Vector2(0.5*r,-0.74*r),r*0.08,z,col)

# Turn the edging up either side of a sweep of enamel.
func _band(y: float,z: float,r: float,width: float,col: Color,from := 0.0,to := TAU) -> void:
	for i in 48:
		var u := Vector2.from_angle(lerpf(from,to,i/48.))
		var v := Vector2.from_angle(lerpf(from,to,(i+1)/48.))
		var prev := Vector2.ZERO
		for section: Vector2 in [Vector2(-0.8,-width*0.5),Vector2(0.5,0.7-width*0.5),Vector2(0.5,width*0.5-0.7),Vector2(-0.8,width*0.5)]:
			if prev!=Vector2.ZERO:
				var a := Vector3(u.x*(r+prev.x),y+u.y*(r+prev.x),z+prev.y)
				var b := Vector3(v.x*(r+prev.x),y+v.y*(r+prev.x),z+prev.y)
				var c := Vector3(v.x*(r+section.x),y+v.y*(r+section.x),z+section.y)
				var d := Vector3(u.x*(r+section.x),y+u.y*(r+section.x),z+section.y)
				var ink := col if section.x==prev.x else col.lerp(NICKEL,0.5)
				_tri(a,b,c,ink)
				_tri(a,c,d,ink)
			prev = section

func pistol(slide: Node3D) -> void:
	if not _begin(slide,"ember"): return
	_plane = Transform3D(SIDE,Vector3(-26,52,-151))
	_panel(0,0,125,15,4,1.4,BLACK,1.8)
	_panel(0,1,121,10,3,2.3,COPPER,0.9,0.7)
	for i in 5:
		_line(Vector2(15+i*8,-4),Vector2(20+i*8,6),3,2.4,BLACK)
	_line(Vector2(-53,1),Vector2(-1,1),1.5,2.5,IVORY)
	_plane = Transform3D(TOP,Vector3(0,82,-144))
	_panel(0,0,26,172,5,0.9,BLACK,1.)
	for s: float in [-1.,1.]:
		_line(Vector2(10*s,-76),Vector2(10*s,77),1.6,1.,COPPER)
		_line(Vector2(7*s,-18),Vector2(7*s,68),1.1,1.,BRASS)
	_sun(Vector2(0,-53),8.,1.,BRASS)
	_plane = Transform3D(Basis(Vector3.RIGHT,-0.2443),Vector3(0,56,-14.5))
	_panel(0,0,44,26,4,0.9,BLACK,1.6)
	_panel(0,1,41,21,3,1.5,GRAPHITE,0.6,0.7)
	for s: float in [-1.,1.]:
		for i in 3: _line(Vector2(8*s,6-i*4),Vector2(18*s,9-i*4),1.7,1.75,BRASS)
	_disc(Vector2(0,5),4.,1.9,COPPER,12,0.4)
	_end()

func smg(body: Node3D) -> void:
	if not _begin(body,"twin"): return
	_plane = Transform3D(SIDE,Vector3(-30,21,-116))
	_panel(0,0,216,30,8,2.1,BLACK,2.5)
	_panel(0,0,212,26,7,3.4,BLUE,1.3,1.3)
	for i in 8:
		_panel(-92+i*12,0,7,18,2,3.6,BLACK)
		_panel(-91+i*12,-1,3,14,1,4.4,SLATE,0.8,0.6)
	for i in 2: _line(Vector2(15+i*13,-12),Vector2(32+i*13,12),7,3.6,IVORY)
	_panel(78,0,46,13,3,4.,GRAPHITE,0.5)
	_pin(91,0,4.3)
	_plane = Transform3D(Basis.IDENTITY,Vector3(0,30,34))
	_panel(0,0,51,45,6,1.5,BLACK,2.2)
	_panel(0,0,48,42,5,2.6,BLUE,1.1,1.1)
	_disc(Vector2.ZERO,15,3.4,BLACK,12,1.)
	_disc(Vector2.ZERO,12,4.2,NICKEL,24,0.8)
	for x: float in [-18.,18.]:
		_pin(x,-15,2.8,2.3)
		_line(Vector2(x,2),Vector2(x,16),3.5,2.9,IVORY)
	_plane = Transform3D(TOP,Vector3(0,71.5,0))
	for z: float in [-5,25,55]: _panel(0,z,26,4,1,0.15,BLUE)
	_end()

func rifle(body: Node3D) -> void:
	if not _begin(body,"dawn"): return
	_plane = Transform3D(SIDE,Vector3(-32,74,-5))
	_panel(0,0,272,44,9,2.4,BLACK,2.8)
	_panel(0,0,268,40,8,4.4,GRAPHITE,2.0,1.6)
	_panel(-52,1,141,29,5,5.3,BLACK,0.9)
	for i in 8:
		_panel(-111+i*13,1,7,23,2,6.5,SLATE,1.2,1.0)
	_line(Vector2(-6,-12),Vector2(11,14),6,5.6,OCHRE)
	_tile([Vector2(11,-16),Vector2(110,-16),Vector2(125,0),Vector2(110,16),Vector2(28,16)],5.6,Color("97714a"),1.2,0.7)
	_sun(Vector2(53,0),14,5.8,IVORY)
	for i in 3: _line(Vector2(73,-6+i*6),Vector2(103-i*6,-6+i*6),1.9,5.8,IVORY)
	_pin(-128,0,4.5)
	_pin(116,0,6.)
	_plane = Transform3D(SIDE,Vector3(-33,-42,-63))
	_panel(0,0,73,37,6,1.8,GRAPHITE,2.,1.)
	_panel(0,0,65,28,3,2.1,BLACK)
	for x in 5: _panel(-24+12*x,-1,7,21,2,3.6,SLATE,1.5,0.9)
	_band(185,5,35.9,8,Color("896440"))
	_band(185,-47,35.9,4,BRASS)
	_band(60,183,20.3,15,GRAPHITE)
	_band(60,196,20.3,5,BRASS)
	_end()

# Two curling stems around the old silver roundel with alternating leaves.
func shotgun(body: Node3D) -> void:
	if not _begin(body,"briar"): return
	_plane = Transform3D(SIDE,Vector3(-53,50,-60))
	_disc(Vector2.ZERO,15,0.36,BRASS,28)
	_disc(Vector2.ZERO,13.3,0.54,BLACK,28)
	_sun(Vector2.ZERO,6.,1.95,BRASS)
	for s: float in [-1.,1.]:
		var span := 36.0 if s<0.0 else 60.0
		var prev := Vector2(13*s,0)
		for i in range(1,49):
			var u := i/48.0
			var v := Vector2((13+span*u)*s, sin(u*TAU)*12*s)
			_line(prev,v,1.85,0.56,BRASS)
			if i%6==0 and i<48:
				var leaf := (v-prev).normalized().rotated(1.14 if i%12 else -1.14)
				var side := leaf.orthogonal()*2.
				_tile([v,v+leaf*4+side,v+leaf*10,v+leaf*6-side],0.71,IVORY)
			prev = v
		for i in 9:
			var a := i*PI/8.
			_disc(Vector2.from_angle(a)*s*16.7,0.94,0.8,BRASS,6)
	_plane = Transform3D(TOP,Vector3(0,123,40))
	for x: float in [-9.0,9.0]: _line(Vector2(x,-73),Vector2(x,73),1.2,0.25,BRASS)
	_plane = Transform3D(Basis.IDENTITY,Vector3(0,78,45))
	for s: float in [-1.,1.]:
		_panel(s*30,4,26,29,6,1.,Color("363036"),1.2,0.75)
		_sun(Vector2(s*30,4),10,1.2,BRASS)
	_end()

func launcher(body: Node3D, drum: Node3D) -> void:
	if _begin(body,"amber"):
		_plane = Transform3D(SIDE,Vector3(-50,83,67))
		_panel(0,0,62,60,9,2.5,BLACK,3.)
		_panel(0,0,57,55,8,4.7,OCHRE,2.2,2.)
		_disc(Vector2.ZERO,21,6.,GRAPHITE,8,1.3)
		_disc(Vector2.ZERO,16.,7.4,BLACK,12,1.4)
		_sun(Vector2.ZERO,13.,7.6,BRASS)
		_panel(46,0,21,58,4,3.,GRAPHITE,3.4,1.8)
		for y in 4: _line(Vector2(38,y*10-18),Vector2(54,y*10-12),5.,3.3,BRASS)
		for x: float in [-20.,20.]:
			for y: float in [-21.,21.]: _pin(x,y,4.9,2.)
		_plane = Transform3D(Basis.IDENTITY,Vector3(0,82.5,130))
		_panel(0,0,91,76,11,2.7,BLACK,3.3)
		_panel(0,0,86,71,10,4.7,SLATE,2.,1.)
		_disc(Vector2.ZERO,34.,6.,GRAPHITE,12,1.4)
		_disc(Vector2.ZERO,28.,8.,OCHRE,12,2.)
		_disc(Vector2.ZERO,24.,9.,BLACK,24,1.1)
		for s: float in [-1.,1.]:
			for t: float in [-1.,1.]: _pin(35*s,25*t,5.)
		_band(80,155,20.2,12.,GRAPHITE)
		_end()
	if _begin(drum,"ribbon"):
		for z: float in [-51.,51.]:
			_band(0,z,72.,10.,GRAPHITE)
			_band(0,z*0.85,72.,3.,OCHRE)
		for i in 4:
			var a := i*PI/2.0
			_band(0,-24,72.,12.,OCHRE,a-0.54,a+0.54)
			_band(0,-13,72.,4.,IVORY,a-0.54,a+0.54)
		_end()

func lmg(body: Node3D, pivot: Node3D) -> void:
	if _begin(body,"moss"):
		_plane = Transform3D(SIDE,Vector3(-40,55,93))
		_panel(0,0,135,35,6,2.6,BLACK,3.)
		_panel(0,0,131,31,5,4.3,GREEN,1.7,1.)
		_panel(-29,1,63,21,4,5.,GRAPHITE,0.8)
		for i in 5:
			_panel(-53+i*12,0,6,16,2,7.,BLACK,2.,1.)
		_sun(Vector2(23,0),12.5,4.6,IVORY)
		_pin(53,0,4.7,4.)
		_end()
	if _begin(pivot,"lid"):
		_plane = Transform3D(SIDE,Vector3(-42,15,154))
		_panel(0,0,292,14,3,2.,GREEN,2.5,1.3)
		for i in 12: _panel(-129+i*15,0,9,9,2,2.2,BLACK)
		for i in 3: _line(Vector2(79+i*11,-6),Vector2(87+i*11,6),5.,2.3,IVORY)
		_plane = Transform3D(TOP,Vector3(0,30,0))
		for s: float in [-1.,1.]:
			_panel(s*24,-262,14,80,3,1.9,GREEN,2.1,1.)
			for i in 5: _panel(s*24,-287+i*12,11,5,1,3.,GRAPHITE,1.2,0.7)
		_plane = Transform3D(Basis.IDENTITY,Vector3(0,16,314))
		_panel(0,0,45,10,2,0.4,BLACK,0.5)
		for i in 6: _panel(-17.5+i*7,0,4,8,1,1.,GREEN,0.75,0.5)
		_plane = Transform3D(SIDE,Vector3(-29,106,153))
		_panel(0,0,58,40,7,2.3,GRAPHITE,2.7,1.4)
		_panel(1,0,48,27,4,2.6,BLACK)
		for x: float in [-17.,17.]: _pin(x,0,3.)
		_line(Vector2(-8,-6),Vector2(-1,6),4.,2.9,OCHRE)
		_line(Vector2(1,-6),Vector2(8,6),4.,2.9,OCHRE)
		_end()

func atrifle(body: Node3D) -> void:
	if not _begin(body,"eclipse"): return
	_plane = Transform3D(SIDE,Vector3(-25,9,26))
	_panel(0,0,208,50,10,3.,Color("261e1d"),3.5,2.)
	_panel(0,0,201,43,8,4.4,Color("754127"),1.4,0.8)
	for x in 27:
		var a := -88+x*6.5
		_line(Vector2(a,-16),Vector2(a+10,16),2.,4.6,Color("401f1b"))
	for x: float in [-89.,89.]: _pin(x,0,5.,4.)
	_disc(Vector2(-22,0),20.,6.,BRASS,20,1.5)
	_disc(Vector2(-22,0),17.5,7.,BLACK,20,1.)
	_sun(Vector2(-22,0),13.,7.3,BRASS)
	_band(85,-190,36.,21.,GRAPHITE)
	_band(85,-175,36.,5.,BRASS)
	_band(85,-39,36.,14.,Color("784732"))
	_band(85,-30,36.,3.5,BRASS)
	for a: float in [0.,PI*0.5]:
		_band(85,62,36.4,154.,Color("34383e"),a+0.22,a+1.04)
		for i in 3:
			var angle := a+0.32+i*0.29
			_band(85,62,37.,146.,BRASS if i==1 else SLATE,angle,angle+0.064)
	for i in 9:
		_band(85,143+i*5,36.2,3.7,Color("70442d"),0.05,2.45)
	_band(85,190,36.,9.,BRASS,0.05,2.45)
	_end()
