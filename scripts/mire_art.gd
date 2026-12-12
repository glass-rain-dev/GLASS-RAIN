extends "res://scripts/map_art.gd"
# The Mire's stilt village. All coordinates are local to the bend or platform
# being built. No separate layout to maintain for the flooded causeway.
const FINISH = preload("res://scripts/mire.gdshader")
var rope := Build.mat({albedo_color = Color("ac8652"), roughness = 0.86})
var reed := Build.mat({albedo_color = Color("936236"), roughness = 0.94})
var copper := Build.mat({albedo_color = Color("b5793e"), metallic = 0.54, roughness = 0.46})
var iron := Build.mat({albedo_color = Color("302a24"), metallic = 0.52, roughness = 0.42})
var cloth := Build.mat({albedo_color = Color("9c3924"), roughness = 0.85})
var petals := Build.mat({albedo_color = Color("fff2ce"), roughness = 0.64})
var pad := Build.mat({albedo_color = Color("6c8338"), roughness = 0.46})
var waterline: float

static func finish(kind: int, height: float, storm: bool, value := 1.0) -> ShaderMaterial:
	return surface(FINISH, {kind = kind, grain = Tex.masonry_grain(), waterline = height,
		rain = float(storm), value = value})

func plank(size: Vector3, local: Transform3D, m: Material) -> void:
	var xf := kit.frame * local
	var t := kit._tool(m, xf.origin, true)
	var dir := xf.basis.x if size.x > size.z else xf.basis.z
	t.set_uv(Vector2(dir.x, dir.z).normalized())
	t.set_uv2(Vector2(rng.randf(), rng.randf()) * 5.0)
	FortKit._chamfer(t, size * 0.5, 0.012, xf)
	var span := maxf(size.x, size.z)
	if span < 0.55: return
	for side: float in [-1.0, 1.0]:
		var p := local.origin + local.basis.y * 0.034
		p += (local.basis.x if size.x > size.z else local.basis.z) * (side * (span * 0.5 - 0.135))
		rod(p, p + local.basis.y * 0.005, 0.017, iron, 0.013, 6, false)

func lash(p: Vector3, radius: float, dir := Vector3.UP) -> void:
	for i in 4:
		var o := p + dir * ((i - 1.5) * 0.036)
		rod(o - dir * 0.017, o + dir * 0.017, radius + 0.017, rope if i != 2 else reed, -1, 9, false)

func lantern(at: Vector3, out: Vector3, p: Vector3) -> void:
	lash(at + Vector3.UP * 1.85, 0.053)
	rod(at + Vector3.UP * 1.91, at + Vector3.UP * 2.25 + out * 0.35, 0.019, iron)
	rod(p + Vector3.UP * 0.04, p + Vector3.UP * 0.13, 0.167, copper, 0.065)
	rod(p + Vector3.UP * 0.13, p + Vector3.UP * 0.166, 0.075, iron)
	rod(p + Vector3.DOWN * 0.25, p + Vector3.DOWN * 0.31, 0.124, copper, 0.051)
	block(p + Vector3.DOWN * 0.136, Vector3(0.193,0.016,0.193), copper, 0.0, Basis.IDENTITY, false)

func roots(plate: Transform3D, r: float, wood: Material) -> void:
	for i in 17:
		var a := i * TAU / 17.0
		var dir := Vector3(cos(a),0,sin(a))
		var knee := plate * (dir * r * 0.71 + Vector3.UP * 0.34)
		rod(plate.origin, knee, 0.108, wood, 0.066, 6)
		for j in 2:
			var d := dir.rotated(Vector3.UP, rng.randf_range(-0.33, 0.33))
			rod(knee, plate * (d*r*rng.randf_range(1.0,1.23)+Vector3.UP*rng.randf_range(0.21,0.72)), 0.066, wood, 0.012, 6)

func lilies(p: Vector3) -> void:
	p.y = waterline
	for i in 9:
		var a := rng.randf()*TAU
		var r := rng.randf_range(0.08,0.25)
		var o := p + Vector3(cos(a),0,sin(a))*rng.randf_range(0.39,1.32)
		o.y += 0.008 + i*0.002
		rod(o - Vector3.UP*0.022,o,r,pad,-1,10,false)
		if i % 4 != 0: continue
		for j in 8:
			var b := j*TAU/8.0
			var d := Vector3(cos(b),0,sin(b))
			rod(o+d*0.017,o+Vector3.UP*(0.058+0.028*(j%2))+d*0.084,0.033,petals,0.005,5,false)
		rod(o,o+Vector3.UP*0.045,0.026,rope)

func basket(p: Vector3, radius: float) -> void:
	var h := radius * 1.38
	rod(p,p+Vector3.UP*h,radius*0.74,reed,radius,12)
	for k in 6:
		var f := (k+0.6)/6.0
		var o := p+Vector3.UP*(h*f)
		rod(o,o+Vector3.UP*0.023,radius*(0.74+0.26*f)+0.009,rope,-1,12,false)
	rod(p+Vector3.UP*h,p+Vector3.UP*(h+0.006),radius*0.92,iron,-1,12,false)
	for j in 8:
		var d := Vector3(cos(j*PI/4.0),0,sin(j*PI/4.0))
		rod(p+d*radius*0.74,p+Vector3.UP*(h+0.016)+d*radius,0.011,reed,-1,4,false)

# Tarred seine drying on a wall. Float line sags between the two nails.
func seine(p: Vector3, right: Vector3, span: float) -> void:
	var prev: Array[Vector3] = []
	for i in 17:
		var f := i/16.0
		var o := p + right*span*f - Vector3.UP*(0.23*sin(PI*f))
		if i % 2 == 0:
			rod(o-right*0.04,o+right*0.04,0.044,reed,-1,6,false)
		var row: Array[Vector3] = []
		for j in 7:
			var q := o - Vector3.UP*(0.156*j) + right*(0.04*(j%2))
			if j > 0: rod(row[j-1],q,0.006,rope,-1,4,false)
			if i > 0: rod(prev[j],q,0.013 if j==0 else 0.006,rope,-1,4,false)
			row.append(q)
		prev = row

func house(xf: Transform3D, lamp: Vector3, wood: Material) -> void:
	var save := kit.frame
	kit.frame = save*xf
	for sign_x: float in [-1.0,1.0]:
		block(Vector3(0.4+sign_x*0.55,1.02,-1.669),Vector3(0.102,2.04,0.105),wood)
		block(Vector3(-1.585,1.45,0.2+sign_x*0.45),Vector3(0.11,0.8,0.094),wood)
		block(Vector3(-1.585,1.45+sign_x*0.35,0.2),Vector3(0.14,0.075,0.98),wood)
		for z: float in [-1.92,1.92]:
			beam(Vector3(0.0,3.106,z),Vector3(sign_x*1.9,2.402,z),0.09,0.135,wood)
			beam(Vector3(sign_x*1.54,2.0,z*0.84),Vector3(sign_x*1.84,2.42,z),0.071,0.071,wood)
		for k in 5:
			block(Vector3(sign_x*0.95,2.813,-1.78+0.89*k),Vector3(2.05,0.047,0.044),iron,0.005,Basis(Vector3.BACK,-sign_x*0.36))
	for y: float in [0.14,2.33]:
		block(Vector3(1.58,y,0),Vector3(0.06,0.12,3.2),wood)
		block(Vector3(0,y,1.68),Vector3(3.12,0.12,0.06),wood)
	block(Vector3(-1.56,1.45,0.2),Vector3(0.06,0.69,0.04),wood)
	block(Vector3(-1.56,1.45,0.2),Vector3(0.06,0.043,0.89),wood)
	block(Vector3(0.4,2.06,-1.67),Vector3(1.32,0.13,0.124),wood)
	for k in 4:
		block(Vector3(0,2.58+k*0.089,-1.668),Vector3(0.69-k*0.096,0.053,0.08),iron)
	seine(Vector3(-1.35,1.81,-1.734), Vector3.RIGHT, 0.89)
	basket(Vector3(-1.0,0.01,-1.981),0.28)
	basket(Vector3(-0.51,0.01,-1.891),0.19)
	# Hooks and coiled line, drying floats inside the shack.
	for k in 5:
		var q := Vector3(0.92,1.92,0.9-k*0.35)
		rod(q,q+Vector3.UP*0.94,0.011,rope)
		rod(q-Vector3.UP*0.14,q,0.067,cloth if k%2==0 else rope,0.11)
		rod(q,q+Vector3.UP*0.09,0.11,rope,0.053)
	kit.frame = save
	rod(lamp+Vector3.UP*0.132,lamp+Vector3.UP*0.195,0.118,copper,0.056)
	rod(lamp-Vector3.UP*0.1,lamp-Vector3.UP*0.152,0.11,iron,0.067)
	for sx: float in [-1.,1.]:
		for sz: float in [-1.,1.]:
			block(lamp+Vector3(sx*0.066,0,sz*0.066),Vector3(0.018,0.216,0.018),iron,0.)

func lookout(p: Vector3) -> void:
	for side: float in [-1.,1.]:
		var prev := p+Vector3(-3.5,2.56,side*3.5)
		lash(prev,0.07)
		lash(prev+Vector3.RIGHT*7.,0.07)
		for j in range(1,15):
			var q := p+Vector3(-3.5+j*0.5,2.56-0.36*sin(PI*j/14.),side*3.5)
			rod(prev,q,0.018,rope,-1,5,false)
			if j%4 != 0:
				var d := (q-prev)*0.22
				var u := Vector3(0.035,-rng.randf_range(0.17,0.35),0.057)
				beam(prev+d,q-d,0.035,0.05,cloth,0.)
				rod(prev.lerp(q,0.5),prev.lerp(q,0.5)+u,0.084,cloth if j%3 else rope,0.009,4,false)
			prev = q
		basket(p+Vector3(3.13,0.01,side*2.21),0.32)
		basket(p+Vector3(3.15,0.01,side*1.63),0.224)
	var hub := p+Vector3.UP*2.12
	rod(hub,hub+Vector3.UP*0.19,0.151,copper,0.038)
	rod(hub-Vector3.UP*0.24,hub-Vector3.UP*0.28,0.12,iron,0.072)

func capital(p: Vector3, height: float, r: float, stone: Material) -> void:
	for y: float in [0.08, height-0.13]:
		rod(p+Vector3.UP*(y-0.08),p+Vector3.UP*(y+0.07),r*1.17,stone,r*1.13,14)
		rod(p+Vector3.UP*(y+0.071),p+Vector3.UP*(y+0.12),r*1.07,copper,-1,14)
	for j in 12:
		var a := j*TAU/12.0
		var q := p+Vector3(sin(a)*r,height-0.33,cos(a)*r)
		block(q,Vector3(0.097,0.16,0.051),stone,0.012,Basis(Vector3.UP,a)*Basis(Vector3.BACK,0.785))

# A stone mantle, a broken sun wheel with hanging votives and a stepped base.
func shrine(o: Vector3, stone: Material) -> void:
	for h: float in [0.1,0.585]:
		block(o+Vector3.UP*h,Vector3(1.626,0.127,1.626),stone,0.031)
		block(o+Vector3.UP*(h+0.076),Vector3(1.558,0.026,1.558),copper,0.007)
	var hub := o+Vector3(0,2.14,0.298)
	for i in 24:
		var a := TAU*i/24.
		var d := Vector3(cos(a),sin(a),0)
		var b := a+TAU/24.
		var e := Vector3(cos(b),sin(b),0)
		if i==1 or i==8 or i==10: continue
		rod(hub+d*0.644,hub+e*0.644,0.043,copper,-1,6)
		rod(hub+d*0.501,hub+e*0.501,0.026,copper,-1,6)
		rod(hub+d*0.484,hub+d*(0.746+0.14*(i%2)),0.047,copper,0.004,6)
		if i in [0,12,14,22]:
			rod(hub+d*0.72,hub+d*0.72+Vector3.DOWN*0.445,0.013,copper)
			rod(hub+d*0.72+Vector3.DOWN*0.45,hub+d*0.72+Vector3.DOWN*0.61,0.039,cloth,0.071)
	rod(hub+Vector3.DOWN*0.56,hub,0.068,copper)
	for side: float in [-1.,1.]:
		var hand := o+Vector3(side*0.081,1.367,-0.41)
		var elbow := o+Vector3(side*0.47,1.29,-0.21)
		rod(o+Vector3(side*0.34,1.85,0),elbow,0.18,stone,0.151)
		rod(elbow,hand,0.154,stone,0.094)
		for k in 4:
			rod(o+Vector3(side*(0.074+k*0.088),1.4,-0.27),o+Vector3(side*(0.08+k*0.104),0.73,-0.435),0.081,stone,0.102)
		rod(o+Vector3(side*0.36,1.93,-0.26),o+Vector3(0,1.48,-0.39),0.044,copper,0.024)
		rod(o+Vector3(side*0.24,2.42,-0.224),o+Vector3(0,2.26,-0.351),0.053,stone,0.064)
	rod(o+Vector3(0,1.49,-0.405),o+Vector3(0,1.344,-0.42),0.081,cloth,0.035)
	# Nail heads and a toothed copper fillet around the altar.
	for side: float in [-1.,1.]:
		for j in 7:
			var p := o+Vector3(j*0.2-0.6,0.39,side*0.749)
			block(p,Vector3(0.114,0.114,0.036),copper,0.008,Basis(Vector3.BACK,PI/4.))
