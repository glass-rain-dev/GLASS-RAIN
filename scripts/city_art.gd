extends "res://scripts/map_art.gd"
# City street fittings. Local frames come from the actual tram, shopfronts,
# coach and tent builders, including the carriage's lean and the broken bays.
const Hud = preload("res://scripts/hud.gd")
const SKIN = preload("res://scripts/city_skin.gdshader")
const SHOPS := ["METRO", "LIDO", "OPTIC", "CAFE", "HOTEL", "CENTRAL", "POST", "ARCADE", "CINEMA", "BOOKS", "FLORA", "DELI"]
var m: Dictionary
var level: Node
var steel: Material
var lamp: Material
var dark: Material
var glass: Material
var amber := Build.mat({albedo_color = Color("faba5c"), emission_enabled = true, emission = Color("ffb248"), emission_energy_multiplier = 2.8})
var green := Build.mat({albedo_color = Color("2a9985"), emission_enabled = true, emission = Color("48f8c3"), emission_energy_multiplier = 1.85})
var pale := Build.mat({albedo_color = Color("dae0d5"), roughness = 0.44})
var silver := Build.mat({albedo_color = Color("a1acb6"), metallic = 0.49, roughness = 0.334})
var navy := Build.mat({albedo_color = Color("163461"), roughness = 0.431})
var teal := Build.mat({albedo_color = Color("197064"), roughness = 0.471})
var ochre := Build.mat({albedo_color = Color("df8626"), roughness = 0.414})
var cardinal := Build.mat({albedo_color = Color("962c29"), roughness = 0.454})

func prepare(parent: Node, mats: Dictionary, storm: bool) -> void:
	level = parent
	m = mats
	steel = m["steel"]
	lamp = m["lamp"]
	dark = m["dark"]
	for i in 5:
		var key: String = ["asphalt","brick","brick2","glass","vehicle_glass"][i]
		m[key] = surface(SKIN,{mode = i,storm = float(storm),grain = Tex.masonry_grain()})
	glass = m["vehicle_glass"]
	m["glass2"] = surface(SKIN,{mode = 3, storm = float(storm), grain = Tex.masonry_grain(), tint = Color("afe6cb")})

func sign_text(words: String, at: Vector3, b: Basis, height: float, tint := Color("fff3ce"), distance := 74.0) -> void:
	var label := Label3D.new()
	Build.props(label, {text = words, font = Hud.display(2), font_size = 80, pixel_size = height/80.,
		outline_size = 0, modulate = tint, double_sided = false, visibility_range_end = distance,
		visibility_range_end_margin = 5., transform = kit.frame*Transform3D(b,at)})
	level.add_child(label)

func shop(at: Vector3, b: Basis, w: float, sd: int) -> void:
	if w<4.3: return
	var i := posmod(sd, SHOPS.size())
	var mat: Material = [teal,cardinal,navy,teal][i%4]
	var length := minf(w-0.18,8.0)
	var c := at + b*Vector3(0,3.962,0.151)
	block(c,Vector3(w-0.06,0.54,0.078),mat,0.012,b,false)
	block(c+b.y*0.26,Vector3(w-0.06,0.037,0.121),silver,0.,b,false)
	sign_text(SHOPS[i],c+b.z*0.052,b,minf(0.515,length/9.))
	var right := 1.0 if posmod(sd,2) else -1.0
	var q := at+b*Vector3((w*0.5-0.4)*right,4.64,0.99)
	var side := b*Basis(Vector3.UP,PI*0.5)
	block(q,Vector3(1.66,0.8,0.178),mat,0.055,side,false)
	for f: float in [-1.,1.]:
		var face := side if f>0.0 else side*Basis(Vector3.UP,PI)
		sign_text(SHOPS[i],q+face.z*0.103,face,0.317)
		block(q+b.y*0.365*f,Vector3(1.48,0.027,0.201),amber if i%3 else green,0.,side,false)
		block(q+b*Vector3(0,0.23*f,-0.91),Vector3(0.067,0.066,0.37),steel,0.,b,false)
	# Rainwater down the solid pier, clear of the display glass.
	var foot := at + b*Vector3(-right*(w*0.5-0.161),0.26,0.12)
	rod(foot,foot+Vector3.UP*9.92,0.071,steel,-1,6,false)
	for j in 4:
		var p := foot+Vector3.UP*(0.45+j*2.93)
		rod(p,p+Vector3.UP*0.068,0.095,silver,-1,6,false)

func mullions(o: Vector3, b: Basis, w: float, h: float) -> void:
	block(o,Vector3(0.056,h,0.064),steel,0.,b,false)
	block(o+b.y*h*0.224,Vector3(w,0.057,0.067),steel,0.,b,false)
	if h>2.2:
		for f: float in [-1.,1.]:
			block(o+b.x*(w*0.47*f),Vector3(0.079,h,0.075),silver,0.,b,false)
			block(o+b*Vector3(0.138*f,-0.25,0.082),Vector3(0.031,0.42,0.066),silver,0.,b,false)

func tram(xf: Transform3D) -> void:
	var save := kit.frame
	kit.frame = xf
	var yellow: Material = m["tram"]
	for s: float in [-1.,1.]:
		var side := Basis(Vector3.UP,s*PI*0.5)
		block(Vector3(1.213*s,2.5,0),Vector3(0.031,0.923,12.81),glass,0.)
		block(Vector3(1.212*s,1.81,0),Vector3(0.042,0.182,13.43),pale)
		block(Vector3(1.213*s,0.631,0),Vector3(0.042,0.197,13.43),navy)
		for j in 13:
			var z := (j-6)*1.064
			block(Vector3(1.229*s,2.497,z),Vector3(0.067,1.035,0.093),yellow)
			if j<12:
				block(Vector3(1.24*s,2.71,z+0.532),Vector3(0.042,0.047,1.017),steel,0.)
		for z: float in [-4.79,2.66]:
			block(Vector3(s*1.251,1.772,z),Vector3(0.06,2.521,1.316),dark)
			for f: float in [-1.,1.]:
				var door := Vector3(s*1.288,1.765,z+f*0.308)
				block(door,Vector3(0.056,2.408,0.572),ochre)
				block(door+Vector3(0.039*s,0.44,0),Vector3(0.035,1.265,0.439),glass,0.014)
				block(door+Vector3(0.055*s,-0.385,-f*0.127),Vector3(0.046,0.259,0.035),silver)
			block(Vector3(1.265*s,0.493,z),Vector3(0.208,0.069,1.4),steel)
			block(Vector3(1.276*s,3.117,z),Vector3(0.049,0.054,1.064),amber,0.)
		for z: float in [-5.19,-3.83,3.83,5.19]:
			var axle := Vector3(0.83*s,0.372,z)
			rod(axle,axle+Vector3.RIGHT*0.26*s,0.401,dark,-1,14)
			rod(axle,axle+Vector3.RIGHT*0.285*s,0.246,silver,-1,10)
			rod(axle,axle+Vector3.RIGHT*0.31*s,0.131,steel,-1,8)
		block(Vector3(s*1.249,1.291,-0.92),Vector3(0.098,0.625,4.61),navy)
		sign_text("07    CENTRAL",Vector3(s*1.311,1.29,-0.92),side,0.586)
		for k in 10:
			block(Vector3(s*1.207,1.22,4.13+k*0.122),Vector3(0.032,0.386,0.065),steel,0.)
		block(Vector3(0,2.551,6.43*s),Vector3(2.23,0.931,0.083),glass)
		block(Vector3(0,2.459,6.504*s),Vector3(0.064,0.942,0.083),silver)
		block(Vector3(0,3.114,6.64*s),Vector3(1.84,0.36,0.158),dark)
		sign_text("OUT OF SERVICE",Vector3(0,3.108,6.741*s),Basis.IDENTITY if s>0 else Basis(Vector3.UP,PI),0.19,Color("ffc258"))
		block(Vector3(0,0.615,s*6.767),Vector3(2.383,0.264,0.146),steel)
		for f: float in [-1.,1.]:
			var lamp_at := Vector3(0.821*f,1.19,6.731*s)
			rod(lamp_at,lamp_at+Vector3.BACK*0.098*s,0.197,steel)
			rod(lamp_at,lamp_at+Vector3.BACK*0.119*s,0.139,lamp if s>0. else m["beacon"],-1,12)
			block(Vector3(f*1.083,2.511,s*6.488),Vector3(0.126,1.05,0.199),yellow)
		var a := Vector3(0.42*s,3.366,-0.57)
		var bend := Vector3(s*0.42,3.952,-2.917)
		rod(a,bend,0.058,steel)
		rod(bend,a+Vector3.UP*0.905,0.044,silver)
		block(Vector3(0.63*s,3.481,2.21),Vector3(0.509,0.37,2.993),steel)
		for j in 8:
			block(Vector3(0.63*s,3.662,1.076+j*0.31),Vector3(0.495,0.037,0.091),dark,0.)
	block(Vector3(0,4.271,-0.57),Vector3(1.946,0.086,0.122),silver)
	kit.frame = save

func car(xf: Transform3D, paint: Material) -> void:
	var save := kit.frame
	kit.frame = xf
	for side: float in [-1.,1.]:
		block(Vector3(0,0.463,2.188*side),Vector3(1.83,0.119,0.124),steel)
		block(Vector3(0,0.693,2.192*side),Vector3(0.391,0.14,0.046),pale)
		block(Vector3(0,0.699,2.221*side),Vector3(0.287,0.064,0.014),navy,0.)
		block(Vector3(0.814*side,1.17,0.145),Vector3(0.056,0.484,0.109),paint)
		block(Vector3(0.827*side,0.963,0.185),Vector3(0.048,0.039,2.173),silver,0.)
		block(Vector3(0.928*side,0.667,0.),Vector3(0.028,0.039,4.21),steel,0.)
		block(Vector3(0.918*side,1.031,-0.791),Vector3(0.256,0.107,0.181),paint,0.035)
		for e: float in [-1.,1.]:
			block(Vector3(0.923*side,0.833,0.477*e+0.483),Vector3(0.04,0.043,0.156),silver,0.)
			var p := Vector3(0.964*side,0.33,1.42*e)
			rod(p,p+Vector3.RIGHT*side*0.018,0.158,silver,-1,10,false)
			rod(p,p+Vector3.RIGHT*side*0.023,0.082,steel,-1,6,false)
	for k in 4:
		block(Vector3(0,0.84+k*0.04,-2.19),Vector3(0.71,0.023,0.035),steel,0.)
	kit.frame = save

func baggage(xf: Transform3D, kind: int) -> void:
	var save := kit.frame
	kit.frame = xf
	for side: float in [-1.,1.]:
		if kind==0:
			block(Vector3(0,0.32+side*0.17,0),Vector3(0.451,0.041,0.251),steel,0.008)
			block(Vector3(side*0.114,0.33,0.121),Vector3(0.035,0.564,0.017),silver,0.)
		elif kind==1:
			block(Vector3(0.173*side,0.121,0),Vector3(0.038,0.25,0.449),steel,0.006)
			block(Vector3(0.173*side,0.248,0.078),Vector3(0.054,0.013,0.051),silver,0.)
		elif kind==2:
			var o := Vector3(0.188*side,0.16,0)
			rod(o,o+Vector3.RIGHT*0.036,0.18,steel,-1,10,false)
		elif kind==6:
			for end: float in [-1.,1.]:
				rod(Vector3(side*0.232,0.134,0.305*end),Vector3(side*0.232,0.51,-0.27*end),0.021,silver)
			block(Vector3(side*0.254,0.68,0),Vector3(0.018,0.046,0.754),pale,0.)
			rod(Vector3(0.24*side,0.8,0.34),Vector3(0.24*side,0.92,-0.25),0.032,silver)
	if kind==1:
		block(Vector3(0,0.101,-0.246),Vector3(0.201,0.034,0.066),dark)
		block(Vector3(-0.043,0.244,0.038),Vector3(0.092,0.011,0.154),pale,0.,Basis(Vector3.UP,0.35),false)
	kit.frame = save

func tent(xf: Transform3D, w: float, depth: float, aid: bool) -> void:
	var save := kit.frame
	kit.frame = xf
	var hw := w*0.5
	var hd := depth*0.5
	var border := cardinal if aid else navy
	for s: float in [-1.,1.]:
		block(Vector3(0,0.394,s*(hd+0.02)),Vector3(w,0.326,0.051),border,0.)
		for j in 4:
			var x := lerpf(-hw,hw,j/3.)
			var p := Vector3(x,0,s*(hd+0.067))
			rod(p,p+Vector3.UP*1.96,0.043,steel)
			rod(p+Vector3.UP*1.96,Vector3(x,3.34,0),0.052,silver)
			if j==0 or j==3:
				rod(p+Vector3.UP*1.86,p+Vector3.BACK*s*0.598,0.017,pale)
		rod(Vector3(-hw,1.91,s*hd),Vector3(hw,1.91,s*hd),0.063,border)
		block(Vector3(hw+0.056,0.914,s*0.62),Vector3(0.115,1.83,0.146),border)
		rod(Vector3(hw+0.079,1.82,s*hd),Vector3(hw+0.079,3.239,0),0.051,border)
	var b := Basis(Vector3.UP,PI*0.5)
	block(Vector3(hw+0.094,2.12,0),Vector3(1.99,0.593,0.096),border,0.012,b)
	sign_text("FIRST AID" if aid else "TRANSIT",Vector3(hw+0.151,2.11,0),b,0.341)
	block(Vector3(hw+0.129,1.773,0),Vector3(1.25,0.055,0.081),lamp,0.,b)
	kit.frame = save

func garage(lv: float) -> void:
	var b := Basis(Vector3.UP,-PI*0.5)
	for k in 3:
		var y := k*lv
		var color: Material = [teal,ochre,navy][k]
		for x: float in [12.3,19.3,26.6,33.8,39.7]:
			for z: float in [8.3,14.2,22.,29.7]:
				var p := Vector3(x,y+1.29,z)
				block(p,Vector3(0.641,0.887,0.641),color)
				block(p-Vector3.UP*0.37,Vector3(0.649,0.039,0.649),pale,0.)
				if x<13.:
					sign_text("0%d"%(k+1),p-Vector3.RIGHT*0.338,b,0.354)
		for z: float in [18.3,25.56]:
			for x: float in [15.8,23.,30.,36.6]:
				block(Vector3(x,y+lv-0.341,z),Vector3(2.8,0.12,0.338),steel)
				block(Vector3(x,y+lv-0.405,z),Vector3(2.42,0.044,0.201),lamp if rng.randf()>0.24 else dark,0.)
		for z: float in [15.5,23.6]:
			for j in 10:
				block(Vector3(13.44+2.72*j,y+(0.11 if k==0 else 0.009),z+2.37),Vector3(0.085,0.012,4.747),pale,0.,Basis.IDENTITY,false)
		block(Vector3(11.96,y+lv+0.522,19),Vector3(0.09,0.243,21.93),color)
		block(Vector3(26,y+lv+0.522,30.026),Vector3(27.92,0.243,0.084),color)
	block(Vector3(11.81,4.,11.29),Vector3(5.222,1.027,0.25),navy,0.033,b)
	sign_text("P    /    PARKING",Vector3(11.663,4.,11.29),b,0.626)
	block(Vector3(11.711,3.321,11.29),Vector3(4.37,0.074,0.115),green,0.01,b)
	for j in 3:
		var y := j*3.8
		for x: float in [-25.7,-20.3,-15.1,-10.3]:
			block(Vector3(x,y+1.684,6.3),Vector3(0.598,0.772,0.598),teal)
			block(Vector3(x,y+1.976,6.3),Vector3(0.602,0.062,0.602),pale,0.)
		for z: float in [6.39,12.88,19.58]:
			rod(Vector3(-25.78,y+3.365,z),Vector3(-10.31,y+3.365,z),0.078,cardinal)
		for x: float in [-21.5,-12.97]:
			block(Vector3(x,y+3.446,13.1),Vector3(1.97,0.102,0.291),steel)
			block(Vector3(x,y+3.381,13.1),Vector3(1.79,0.041,0.203),lamp if x<-20. else dark)

func span(p: Vector3, lean: float) -> Vector3:
	return p+Basis(Vector3.BACK,lean)*Vector3.UP*7.11

func wires(a: Vector3, b: Vector3) -> void:
	var prev := a
	for k in range(1,9):
		var t := k/8.
		var q := a.lerp(b,t)-Vector3.UP*(sin(PI*t)*0.342)
		rod(prev,q,0.027,steel,-1,5,false)
		prev = q
	for end: Vector3 in [a,b]:
		rod(end,end+Vector3.UP*0.382,0.097,dark)
		rod(end+Vector3.UP*0.25,end+Vector3.UP*0.285,0.149,pale)
	var hub := (a+b)*0.5-Vector3.UP*0.342
	rod(hub,hub-Vector3.UP*0.261,0.068,steel)
	for s: float in [-1.,1.]:
		var c := a.lerp(b,0.5+s*0.314)
		rod(c+Vector3.UP*0.3,c-Vector3.UP*1.53,0.038,steel)
		c.y -= 1.0
		block(c,Vector3(0.472,1.188,0.35),dark)
		for j in 3:
			var p := c+Vector3.UP*(0.352-j*0.35)
			rod(p-Vector3.BACK*0.207,p+Vector3.BACK*0.207,0.139,m["beacon"] if j==0 else steel,-1,10,false)
