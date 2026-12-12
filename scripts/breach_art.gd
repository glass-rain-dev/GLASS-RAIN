extends "res://scripts/map_art.gd"
# Breachsite. Fittings on the shaft walls, the headhouse and the hall behind
# the broken containment door. The centre of the shaft stays clear all the way.
const FINISH = preload("res://scripts/foundry.gdshader")
var m: Dictionary
var steel: Material
var dark: Material
var red: Material
var white: Material
var amber: Material
var red_paint: Material
var nickel := Build.mat({albedo_color = Color("849097"), metallic = 0.45, roughness = 0.42})
var cream := Build.mat({albedo_color = Color("cbc5a1"), roughness = 0.64})
var teal := Build.mat({albedo_color = Color("234949"), roughness = 0.54})
var crt := Build.mat({albedo_color = Color("1c806f"), emission_enabled = true, emission = Color("45ecbc"), emission_energy_multiplier = 1.6})

static func finish(mode: int, storm: bool, paint := Color("245355")) -> ShaderMaterial:
	return surface(FINISH, {kind = mode, rain = float(storm), grain = Tex.masonry_grain(), paint = paint})

func build(materials: Dictionary, storm: bool) -> Dictionary:
	m = materials
	steel = m["steel"]
	dark = m["dark"]
	red = m["red"]
	white = m["white"]
	amber = m["amber"]
	red_paint = m["rust"]
	entry()
	shaft()
	hall()
	var finishes := {}
	var names := ["concrete","floor","grate","steel","rock","stone","rust"]
	for mode in names.size():
		finishes[m[names[mode]]] = finish(mode, storm)
	return finishes

# Fractured columns with a battered foot, a shoulder and a tilted break.
func basalt(size: Vector3, xf: Transform3D, rock: Material) -> void:
	var st := kit._tool(rock, xf.origin, false)
	var points: Array[Vector3] = []
	for i in 8:
		var a := (float(i)+0.5)*PI/4.0
		var d := Vector3(cos(a),0,sin(a))*rng.randf_range(0.51,0.637)
		for tier in 4:
			var q := d * [1.08,1.0,0.9,0.65][tier] as Vector3
			q.y = [-0.68, -0.06, 0.34, 0.5][tier] + rng.randf_range(-0.077,0.077) + q.x*0.184
			q.x += 0.138*q.y
			points.append(xf*(q*size))
	for i in 8:
		var j := (i+1)%8
		for k in 3:
			var a := i*4+k
			var b := j*4+k
			for idx: Array in [[a,a+1,b],[b,a+1,b+1]]:
				face(st, points[idx[0]],points[idx[1]],points[idx[2]],xf.origin)
		face(st,points[i*4+3],points[j*4+3],xf*(Vector3.UP*size.y*0.55),xf.origin)

func face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, center: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.dot(a-center)<0.0: n = -n
	FortKit._tri(st,a,b,c,n,n,n,n)

func pipe(a: Vector3, b: Vector3, radius: float, mat: Material, distance := 3.6) -> void:
	rod(a,b,radius,mat,-1,10,false)
	var dir := (b-a).normalized()
	var n := maxi(1,roundi(a.distance_to(b)/distance))
	for j in n:
		var p := a.lerp(b,(j+0.5)/n)
		rod(p-dir*0.064,p+dir*0.064,radius*1.26,nickel,-1,10,false)

func cable(a: Vector3,b: Vector3,sag: float) -> void:
	var prev := a
	for i in range(1,10):
		var t := float(i)/9.
		var p := a.lerp(b,t)-Vector3.UP*4.0*t*(1.0-t)*sag
		rod(prev,p,0.031,dark,-1,5,false)
		prev = p

func vent(o: Vector3, b: Basis, w: float, h: float) -> void:
	block(o,Vector3(w+0.16,h+0.16,0.16),steel,0.026,b)
	block(o+b.z*0.085,Vector3(w,h,0.04),dark,0.0,b,false)
	for i in 9:
		block(o+b*Vector3(0,h*((i+0.5)/9.-0.5),0.129),Vector3(w,0.032,0.1),nickel,0.,b*Basis(Vector3.RIGHT,0.45),false)
	for side: float in [-1.,1.]:
		block(o+b*Vector3(w*side*0.345,0,0.192),Vector3(0.041,h,0.047),steel,0.,b,false)

func entry() -> void:
	block(Vector3(0,67.5,17.13),Vector3(10.6,2.71,0.4),steel,0.12)
	block(Vector3(0,67.5,17.36),Vector3(10.25,2.42,0.1),teal,0.018)
	for k in 10:
		block(Vector3(0,66.085,16.12+0.09*k),Vector3(7.97,0.154,0.058),nickel,0.)
	for side: float in [-1.,1.]:
		var x := side*4.36
		block(Vector3(x,63,17.18),Vector3(0.72,6.,0.44),steel,0.06)
		block(Vector3(x,63,17.41),Vector3(0.31,5.87,0.04),m["hazard"],0.)
		for y: float in [60.29,61.25,64.4,65.65]:
			block(Vector3(x,y,17.427),Vector3(0.81,0.18,0.17),nickel)
			for f: float in [-0.285,0.285]:
				block(Vector3(x+f,y,17.53),Vector3(0.12,0.12,0.1),dark)
		block(Vector3(x,67.5,17.42),Vector3(0.11,1.98,0.12),amber)
		block(Vector3(side*2.4,66.24,17.454),Vector3(3.76,0.081,0.052),white)
		for k in 8:
			block(Vector3(side*3.07,60.006,18.1+k*1.98),Vector3(0.14,0.009,1.41),cream,0.,Basis.IDENTITY,false)
		vent(Vector3(side*7.94,62.6,17.05),Basis.IDENTITY,3.88,1.86)
		for dx: float in [5.34,5.75,14.8]:
			var p := Vector3(side*dx,60.,17.179)
			pipe(p,p+Vector3.UP*8.96,0.134,red_paint if dx==5.34 else steel)
		cable(Vector3(side*5.33,68.1,17.45),Vector3(side*14.81,67.89,17.42),1.06)
		var sign_x := side*10.5
		block(Vector3(sign_x,65.54,17.17),Vector3(4.55,0.18,0.48),steel)
		for k in 7:
			block(Vector3(sign_x+0.57*(k-3),66.3,17.045),Vector3(0.058,1.43,0.09),nickel,0.)
		var b := Basis(Vector3.UP,side*PI*0.5)
		var j := Vector3(side*17,60,side*4.91)
		for dx: float in [-1.06,1.06]:
			block(j+b*Vector3(dx,1.62,0.07),Vector3(0.265,3.24,0.19),steel,0.018,b)
		block(j+b*Vector3(0,3.31,0.084),Vector3(2.46,0.23,0.23),m["hazard"],0.,b)
		block(j+b*Vector3(0,3.55,0.1),Vector3(1.92,0.091,0.12),amber,0.,b)
		for z: float in [-12.,0.,12.]:
			vent(Vector3(side*17.,64.13,z),b,3.6,1.63)
		pipe(Vector3(side*17.24,67.74,-16.7),Vector3(side*17.24,67.74,16.7),0.18,red_paint)
		# Travelling crane rails and cross braces outside the roof breach.
		for z: float in [-14.,12.5]:
			var c := Vector3(0,68.5,z)
			block(c+Vector3.RIGHT*side*8.0,Vector3(16.,0.18,0.31),steel)
			block(c+Vector3.RIGHT*side*8.0-Vector3.UP*1.34,Vector3(16.,0.16,0.29),steel)
			for k in 8:
				var a := c+Vector3(side*k*2.,-1.34*(k%2),0.)
				beam(a,a+Vector3(side*2.,1.34*(2*(k%2)-1),0.),0.083,0.115,nickel,0.)
	# Hanging cables meet the surviving pulley instead of ending in air.
	var hub := Vector3(8.6,65.8,-1.)
	rod(hub-Vector3.RIGHT*0.91,hub+Vector3.RIGHT*0.93,0.41,steel)
	for j in 12:
		var d := Vector3(0,sin(j*PI/6.),cos(j*PI/6.))
		rod(hub-Vector3.RIGHT*0.204,hub+d*1.51-Vector3.RIGHT*0.204,0.084,nickel)
	for tip: Vector3 in [Vector3(4.6,66,-4.6),Vector3(5.,66,-4.2),Vector3(-8.,66,7.5)]:
		cable(hub,tip,0.39)
		rod(tip,tip+Vector3.UP*0.086,0.108,steel)

func shaft() -> void:
	for i in 3:
		var r := 0.086 if i!=0 else 0.13
		var p := Vector3(-1.46+i*0.41,0,-11.804)
		pipe(p,p+Vector3.UP*59.42,r,red_paint if i==0 else steel)
		var q := Vector3(11.772,0,10.9-i*0.44)
		pipe(q,q+Vector3.UP*59.42,r,steel if i==0 else red_paint)
	for j in 10:
		var y := j*6.0
		for side: float in [-1.,1.]:
			var p := Vector3(side*5.4,y+3.18,-11.98)
			vent(p,Basis.IDENTITY,2.85,1.24)
			block(p+Vector3.UP*0.878,Vector3(2.85,0.05,0.08),teal)
		block(Vector3(-1.08,y+1.,-11.65),Vector3(1.44,0.11,0.128),nickel)
		block(Vector3(11.626,y+1.,10.44),Vector3(0.123,0.142,1.38),nickel)
		var width := 21. if j%2==0 else 16.0
		var b := Basis.IDENTITY if j%2==0 else Basis(Vector3.UP,PI*0.5)
		var o := Vector3(0,y-0.239,9.03) if j%2==0 else Vector3(-9.035,y-0.239,1.03)
		if j==0: continue
		block(o,Vector3(width,0.086,0.093),nickel,0.,b,false)
		for k in 7:
			var q := o+b.x*width*((k+0.5)/7.-0.5)
			block(q,Vector3(0.85,0.047,0.114),amber,0.,b,false)
		if j%2==0:
			var q := Vector3(9.076,y-0.245,1.0)
			block(q,Vector3(0.194,0.112,15.92),steel)
			for k in 6:
				block(q+Vector3.BACK*(k*2.61-6.5),Vector3(0.223,0.06,0.77),amber,0.,b,false)
			vent(Vector3(11.97,y+7.39,2.19),Basis(Vector3.UP,-PI*0.5),6.34,1.66)
			cable(Vector3(11.85,y+6.,6.2),Vector3(11.85,y+6.,-5.8),0.69)
	for side: float in [-1.,1.]:
		pipe(Vector3(side*5.72,0.,11.65),Vector3(side*5.72,11.7,11.65),0.172,red_paint)
		for j in 4:
			var p := Vector3(side*4.996,1.+j*1.93,11.52)
			block(p,Vector3(1.159,0.46,0.21),steel)
			block(p-Vector3.BACK*0.122,Vector3(0.43,0.118,0.075),red)

func hall() -> void:
	for side: float in [-1.,1.]:
		for j in 3:
			var p := Vector3(side*(4.61+0.41*j),8.82,13.6)
			pipe(p,p+Vector3.BACK*22.4,0.15,red_paint if j==1 else steel)
		for k in 5:
			var z := 15.6+4.*k
			var p := Vector3(side*5.44,6.76,z)
			block(p,Vector3(0.38,0.68,0.86),steel)
			block(p-Vector3.RIGHT*side*0.214,Vector3(0.089,0.26,0.58),white,0.)
			beam(p+Vector3.UP*0.4,p+Vector3(-side*1.37,2.65,0.),0.26,0.352,steel)
			vent(Vector3(side*5.96,5.16,z+2.0),Basis(Vector3.UP,-side*PI*0.5),2.86,1.42)
		for k in 3:
			var base := Vector3(side*4.2,0.0,19.6+6.*k)
			block(base+Vector3(0,0.73,0),Vector3(2.67,0.16,3.25),teal)
			block(base+Vector3(-side*1.32,0.47,0),Vector3(0.075,0.154,2.64),nickel)
			block(base+Vector3(-side*1.33,0.47,0),Vector3(0.083,0.097,1.46),red if k==1 else amber,0.)
			for j: float in [-1.,1.]:
				var stem := base+Vector3(-1.19*side,2.62,j*0.8)
				block(stem,Vector3(0.28,0.33,0.42),steel)
				rod(stem-Vector3.BACK*0.246,stem+Vector3.BACK*0.246,0.122,red_paint)
				rod(stem-Vector3.BACK*0.26,stem+Vector3.BACK*0.26,0.067,nickel)
				rod(stem,base+Vector3(-1.15*side,2.62,j*1.4),0.064,steel)
				pipe(base+Vector3(0.96*side,0.78,j*1.24),base+Vector3(0.96*side,3.41,j*1.24),0.096,nickel)
				cable(base+Vector3(0.96*side,3.41,j*1.24),stem,0.86+0.23*j)
			block(base+Vector3(-side*2.,0.006,0),Vector3(0.103,0.011,4.1),cream,0.,Basis.IDENTITY,false)
	# Concentric plates in the same frame as the inner rolling door.
	var b := Basis(Vector3.UP,0.35)
	var face := Vector3(4.3,3.3,35.1)-b.z*0.442
	for ring: Array in [[3.23,0.07,nickel],[3.04,0.133,steel],[2.67,0.152,teal],[1.94,0.187,steel],[0.98,0.32,nickel],[0.73,0.41,dark],[0.52,0.43,red_paint]]:
		rod(face,face-b.z*float(ring[1]),ring[0],ring[2],-1,36)
	for j in 24:
		var a := j*PI/12.
		var d := b*Vector3(cos(a),sin(a),0)
		rod(face+d*2.866,face+d*2.866-b.z*0.204,0.081,nickel,-1,6)
		if j%2==0:
			block(face+d*1.741-b.z*0.202,Vector3(1.65,0.217,0.135),steel,0.027,b*Basis(Vector3.BACK,a))
			block(face+d*2.345-b.z*0.277,Vector3(0.32,0.098,0.034),amber,0.,b*Basis(Vector3.BACK,a))

func console(xf: Transform3D, screen: Material, light: Material, rim: Material) -> void:
	# The original steel backing is on the aisle side of the tilted screen.
	var o := xf.origin+xf.basis.z*0.042
	block(o,Vector3(1.55,0.541,0.03),screen,0.008,xf.basis,false)
	for j in 11:
		var h := 0.042+rng.randf()*0.26
		block(o+xf.basis*Vector3(-0.657+0.059*j,-0.16+h*0.5,0.022),Vector3(0.032,h,0.008),crt,0.,xf.basis,false)
	for j in 6:
		var l := rng.randf_range(0.15,0.61)
		block(o+xf.basis*Vector3(0.064+l*0.5,0.184-j*0.042,0.024),Vector3(l,0.014,0.008),crt,0.,xf.basis,false)
	for j in 8:
		block(o+xf.basis*Vector3(0.098+0.078*j,-0.149,0.029),Vector3(0.054,0.045,0.025),light if j%3==0 else rim,0.,xf.basis,false)
