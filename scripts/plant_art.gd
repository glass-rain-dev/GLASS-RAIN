extends "res://scripts/map_art.gd"
# The Plant. Dress the dark and storm-lit batches separately. The cloth pile
# uses the existing seeded layout and has no collision, as before.
const SKIN = preload("res://scripts/plant_skin.gdshader")
var m: Dictionary
var metal: Material
var black: Material
var brass: Material
var red: Material
var pads: Array[Transform3D] = []
var nickel := Build.mat({albedo_color = Color("97968b"), metallic = 0.54, roughness = 0.37})
var chalk := Build.mat({albedo_color = Color("d1c29c"), roughness = 0.89})
var webbing := Build.mat({albedo_color = Color("554139"), roughness = 0.82})
var glass := Build.mat({albedo_color = Color("15222c"), metallic = 0.36, roughness = 0.21})

static func finish(kind: int, col: Color) -> ShaderMaterial:
	return surface(SKIN, {kind = kind, grain = Tex.masonry_grain(), colour = col})

func prepare(mats: Dictionary) -> void:
	m = mats
	metal = m["steel"]
	black = m["steel_dark"]
	brass = m["yellow"]
	red = m["red"]

func mattress(xf: Transform3D) -> void:
	var p := xf.origin
	p.y = 0.091
	for other in pads:
		var dist := Vector2(other.origin.x-p.x,other.origin.z-p.z).length()
		if dist<1.04: p.y = minf(0.413,maxf(p.y,other.origin.y+0.155))
	xf.origin = p
	pads.append(xf)
	block(p,Vector3(1.9,0.18,0.9),m["mattress"],0.046,xf.basis)
	for y: float in [-0.054,0.054]:
		block(xf*Vector3(0,y,0),Vector3(1.912,0.015,0.91),chalk,0.004,xf.basis,false)
	for i in 5:
		for side: float in [-1.,1.]:
			var at := xf*Vector3(i*0.36-0.72,0.09,side*0.18)
			rod(at,at+xf.basis.y*0.004,0.018,webbing,-1,6,false)

func blanket(xf: Transform3D, material: Material, layer: int) -> void:
	var st := kit._tool(material,xf.origin,false)
	var grid: Array[Vector3] = []
	const NX := 17
	const NZ := 14
	for j in NZ:
		for i in NX:
			var x := (i-8)*0.1
			var z := (j-6.5)*0.1
			var p := xf*Vector3(x+0.018*sin(11.*z),0.,z+0.033*cos(x*8.3))
			var height := 0.
			for pad in pads:
				var q := pad.basis.transposed()*(p-pad.origin)
				var d := maxf(absf(q.x)-0.95,absf(q.z)-0.45)
				var y := pad.origin.y+0.1+pad.basis.x.y*q.x+pad.basis.z.y*q.z
				height = maxf(height, y*(1.-smoothstep(-0.045,0.34,d)))
			p.y = height+0.035+0.0055*layer+0.022*sin(21.*x+3.*z)+0.014*cos(11.*z+x*8.4)
			grid.append(p)
			if i==0 or j==0: continue
			var k := grid.size()-1
			for idx: Array in [[k-NX-1,k-NX,k-1],[k-1,k-NX,k]]:
				var a := grid[idx[0]]
				var b := grid[idx[1]]
				var c := grid[idx[2]]
				var n := (c-a).cross(b-a).normalized()
				FortKit._tri(st,a,b,c,n,n,n,Vector3.UP)
				if i==1 or j==1 or i==NX-1 or j==NZ-1:
					FortKit._tri(st,a,b,c,-n,-n,-n,Vector3.DOWN)
			if i==NX-1 or i==1:
				rod(grid[k-NX],p,0.008,webbing,-1,4,false)
			if j==NZ-1 or j==1:
				rod(grid[k-1],p,0.007,chalk,-1,4,false)

func roll_ends(xf: Transform3D) -> void:
	for side: float in [-1.,1.]:
		var p := xf.origin+xf.basis.y*side*0.38
		rod(p,p+xf.basis.y*side*0.036,0.327,webbing,-1,14,false)
		var end := xf.origin+xf.basis.y*side*0.602
		rod(end,end+xf.basis.y*side*0.01,0.075,webbing,-1,10,false)
		var last := end
		for i in 40:
			var a := i*0.44
			var q := end+(xf.basis.x*cos(a)+xf.basis.z*sin(a))*(0.059+i*0.0064)
			rod(last,q,0.009,chalk,-1,4,false)
			last = q

func load_straps(at: Vector3, height: float, roll: float, room: float) -> void:
	var base := at+Vector3.UP*0.13
	if roll>=0.6 and roll<0.76:
		for x: float in [-0.25,0.25]:
			for z: float in [-0.25,0.25]:
				for f: float in [0.21,0.79]:
					var p := base+Vector3(x,minf(0.86,room)*f,z)
					rod(p,p+Vector3.UP*0.031,0.237,metal,-1,12,false)
	elif roll<0.6 or roll>=0.9:
		var half := 0.484 if roll<0.6 else 0.464
		for side: float in [-1.,1.]:
			if roll<0.36:
				block(base+Vector3(side*half,height*0.151,0.24),Vector3(0.014,0.093,0.163),chalk,0.,Basis.IDENTITY,false)
				continue
			block(base+Vector3(0,height*0.5,side*0.261),Vector3(half*2.+0.014,height+0.012,0.051),webbing,0.,Basis.IDENTITY,false)
			block(base+Vector3(side*half,height*0.6,0),Vector3(0.013,0.167,0.228),chalk,0.,Basis.IDENTITY,false)
			block(base+Vector3(side*(half+0.01),height*0.594,0),Vector3(0.015,0.063,0.151),metal,0.,Basis.IDENTITY,false)
			if roll>=0.9:
				beam(base+Vector3(side*0.469,0,-0.372),base+Vector3(side*0.469,height,0.372),0.079,0.065,m["pallet"],0.0)

func heater(xf: Transform3D, kind: int) -> void:
	var save := kit.frame
	kit.frame = xf
	match kind:
		0:
			for z: float in [-0.558,0.569]:
				for j in 7:
					var y := (j-3)*0.057
					var w := sqrt(0.043-y*y)
					rod(Vector3(-w,0.56+y,z),Vector3(w,0.56+y,z),0.009,black,-1,5,false)
				rod(Vector3(0,0.348,z),Vector3(0,0.772,z),0.014,metal)
			for z: float in [-0.39,0.27]:
				rod(Vector3(0,0.56,z),Vector3(0,0.56,z+0.046),0.26,metal,-1,16,false)
			block(Vector3(0,0.234,-0.454),Vector3(0.38,0.149,0.044),black)
			for x: float in [-0.13,0.11]:
				rod(Vector3(x,0.245,-0.478),Vector3(x,0.245,-0.517),0.041,nickel)
		1:
			for j in 8:
				var d := Vector3(cos(j*PI/4.),0,sin(j*PI/4.))
				rod(d*0.166+Vector3.UP*1.785,d*0.166+Vector3.UP*2.379,0.011,metal,-1,5,false)
			for y: float in [0.21,0.89,1.79,2.287]:
				rod(Vector3.UP*y,Vector3.UP*(y+0.033),0.249 if y<1. else 0.179,nickel,-1,16,false)
			rod(Vector3.UP*2.314,Vector3.UP*2.341,0.548,black,-1,20,false)
		2:
			var b := Basis(Vector3.RIGHT,deg_to_rad(28.))
			for i in 8:
				var p := Vector3.UP*1.78+b*Vector3(i*0.077-0.27,0,-0.071)
				block(p,Vector3(0.038,0.258,0.026),black,0.,b,false)
			beam(Vector3(-0.38,1.69,0),Vector3(0.38,1.69,0),0.054,0.08,metal)
	kit.frame = save

func machine(z: float) -> void:
	for side: float in [-1.,1.]:
		for j in 28:
			var p := Vector3(8.27+j*0.55,1.978,z+side*1.858)
			rod(p,p+Vector3.UP*0.081,0.064,nickel,-1,6,false)
		for j in 4:
			var x := 8.9+j*4.5
			var p := Vector3(x,0.58,z+side*1.86)
			block(p,Vector3(1.227,0.29,0.253),metal)
			block(p+Vector3.UP*0.624,Vector3(0.246,1.033,0.182),m["turbine"])
		var feed := Vector3(8.12,1.18,z+side*2.)
		rod(feed,feed+Vector3.RIGHT*15.27,0.077,nickel)
		for j in 8:
			var p := feed+Vector3.RIGHT*(j*2.+0.45)
			rod(p,p+Vector3.RIGHT*0.112,0.117,black)
			rod(p,p-Vector3.BACK*0.25*side,0.055,metal)
		var o := Vector3(27,1.984,z+side*1.723)
		block(o,Vector3(4.446,1.551,0.112),black)
		for j in 22:
			block(o+Vector3(j*0.195-2.05,0,0.073*side),Vector3(0.091,1.401,0.096),nickel,0.,Basis.IDENTITY,false)
		for j in 3:
			var p := Vector3(25.5+j*1.4,2.98,z+side*1.753)
			block(p,Vector3(1.33,0.273,0.127),metal)
			block(p+Vector3.BACK*side*0.072,Vector3(0.391,0.045,0.023),m["gauge"],0.,Basis.IDENTITY,false)
	for sec: Vector3 in [Vector3(8,12.5,1.3),Vector3(12.5,18,1.55),Vector3(18,23.5,1.8)]:
		for k in 3:
			var x := lerpf(sec.x,sec.y,(k+0.5)/3.)
			var p := Vector3(x,1.9,z)
			rod(p,p+Vector3.RIGHT*0.117,sec.z+0.051,m["turbine"],-1,28)
			for j in 11:
				var a := PI*(j+1)/12.
				var q := p+Vector3(0,sin(a),cos(a))*(sec.z+0.033)
				rod(q,q+Vector3.RIGHT*0.144,0.061,nickel,-1,6,false)
	for j in 9:
		var p := Vector3(10.89+j*2.8,9,z)
		rod(p,p+Vector3.RIGHT*0.142,0.501,metal,-1,14,false)
	for j in 5:
		var p := Vector3(9.5,3.85+j*1.121,z)
		rod(p,p+Vector3.UP*0.084,0.466,black,-1,16,false)
	for j in 11:
		var p := Vector3(34.8,9,-42.+j*2.88)
		rod(p,p+Vector3.BACK*0.186,0.591,metal,-1,16,false)

func hall() -> void:
	for x: float in [19.4,21.0]:
		for j in 24:
			var p := Vector3(x,13.09,-44.96+j*1.46)
			block(p,Vector3(0.91,1.15,0.085),metal,0.,Basis.IDENTITY,false)
			if j%4==0: block(p-Vector3.UP*0.615,Vector3(0.5,0.093,0.413),m["amber"])
		var p := Vector3(x,14.02,-45.)
		rod(p,p+Vector3.BACK*34.,0.051,brass)
		for j in 15:
			block(p+Vector3(0,-0.184,j*2.413),Vector3(0.046,0.464,0.046),brass,0.)
	for z: float in [-35.,-19.]:
		for s: float in [-1.,1.]:
			block(Vector3(3.80,4.04,z+3.23*s),Vector3(0.33,8.08,0.32),metal)
		block(Vector3(3.79,8.14,z),Vector3(0.34,0.37,6.85),metal)
		block(Vector3(3.59,8.14,z),Vector3(0.108,0.12,3.71),m["lamp"])
	# High wall runs along both long aisles, with strapped supports.
	for x: float in [-39.61,3.59]:
		for j in 3:
			var p := Vector3(x,8.65+j*0.439,-45.8)
			rod(p,p+Vector3.BACK*49.6,0.15,red if j==0 else nickel,-1,12)
			for i in 12:
				var q := p+Vector3.BACK*(i*4.+2.)
				rod(q,q+Vector3.BACK*0.123,0.191,metal,-1,12,false)
				if j==2: block(q+Vector3.UP*0.616,Vector3(0.054,1.157,0.074),metal,0.)

func breach() -> void:
	# Frosted steel flashing, exposed fixings and a lit return round the opening.
	for x: float in [19.766,26.234]:
		block(Vector3(x,3.26,4.543),Vector3(0.274,6.52,0.228),metal)
		for j in 7:
			var p := Vector3(x,j*0.955+0.39,4.674)
			block(p,Vector3(0.35,0.152,0.058),nickel,0.009)
			rod(p,p+Vector3.BACK*0.061,0.052,black,-1,6,false)
		var p := Vector3(x,4.61,4.76)
		block(p,Vector3(0.33,0.711,0.32),black)
		block(p+Vector3.BACK*0.18,Vector3(0.188,0.538,0.084),m["amber"])
		for j in 4:
			block(p+Vector3(0,-0.22+j*0.143,0.243),Vector3(0.26,0.022,0.03),black,0.,Basis.IDENTITY,false)
	block(Vector3(23,6.733,4.511),Vector3(6.953,0.259,0.34),metal)
	for i in 3:
		var p := Vector3(5.3,7.39-i*0.195,4.529)
		rod(p,p+Vector3.RIGHT*30.,0.068,red if i==0 else nickel,-1,8,false)
		for k in 9:
			var q := p+Vector3.RIGHT*(k*3.4+1.)
			rod(q,q+Vector3.RIGHT*0.081,0.089,black)
	for x: float in [-32.,-20.,-8.]:
		var p := Vector3(x,7.76,4.61)
		block(p,Vector3(5.56,0.365,0.461),metal)
		block(p-Vector3.UP*0.202,Vector3(2.97,0.085,0.336),m["cold_lamp"])
		for s: float in [-1.,1.]:
			block(p+Vector3(s*2.68,-0.32,-0.092),Vector3(0.135,0.973,0.75),black)

func truck(xf: Transform3D) -> void:
	var save := kit.frame
	kit.frame = xf
	block(Vector3(3.709,2.35,0),Vector3(0.024,0.83,2.071),glass)
	for k in 6:
		block(Vector3(3.91,1.0+k*0.078,0),Vector3(0.047,0.039,1.43),nickel)
	for side: float in [-1.,1.]:
		block(Vector3(2.84,2.35,side*1.155),Vector3(1.44,0.814,0.049),glass,0.018)
		block(Vector3(2.29,1.649,side*1.173),Vector3(0.257,0.053,0.073),nickel)
		block(Vector3(3.328,2.332,side*1.182),Vector3(0.053,0.866,0.041),black)
		block(Vector3(3.91,1.29,side*0.91),Vector3(0.04,0.195,0.277),chalk)
		block(Vector3(-3.79,1.0,side*0.91),Vector3(0.075,0.146,0.333),m["alarm"] if side>0. else red)
		block(Vector3(-2.2+side*0.791,1.807,0),Vector3(0.108,1.211,2.029),webbing,0.)
		for x: float in [2.6,-1.6,-2.9]:
			var p := Vector3(x,0.5,side*1.151)
			rod(p,p+Vector3.BACK*side*0.074,0.277,metal,-1,12)
			rod(p,p+Vector3.BACK*side*0.112,0.162,nickel,-1,8)
			rod(p,p+Vector3.BACK*side*0.143,0.097,black,-1,8)
	kit.frame = save

func office(xf: Transform3D) -> void:
	var save := kit.frame
	kit.frame = xf
	for j in 3:
		var p := Vector3(0.569,0.13+j*0.218,0.38)
		block(p,Vector3(0.364,0.201,0.036),metal,0.007)
		block(p+Vector3.BACK*0.038,Vector3(0.144,0.034,0.04),nickel)
	for j in 4:
		block(Vector3(0.118,0.766+0.009*j,0.006),Vector3(0.209,0.007,0.29),m["paper"],0.,Basis(Vector3.UP,rng.randf_range(0.,0.39)),false)
	rod(Vector3(-0.612,0.764,0.202),Vector3(-0.612,0.906,0.202),0.067,chalk)
	rod(Vector3(-0.612,0.906,0.202),Vector3(-0.612,0.907,0.202),0.054,webbing)
	kit.frame = save
