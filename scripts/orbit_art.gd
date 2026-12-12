extends "res://scripts/map_art.gd"
# The fit-out in orbit only. The racks and the orbit controls occupy the
# original faces. No new bodies, and the landing pod build stays untouched.
const Pod = preload("res://scripts/droppod.gd")
const DECK = preload("res://scripts/orbit_deck.gdshader")
var slate := Build.mat({albedo_color = Color("344253"), metallic = 0.53, roughness = 0.39})
var smoke := Build.mat({albedo_color = Color("131b24"), metallic = 0.42, roughness = 0.61})
var ivory := Build.mat({albedo_color = Color("a5b3b8"), metallic = 0.43, roughness = 0.334})
var strap := Build.mat({albedo_color = Color("964328"), roughness = 0.843})
var seat := Build.mat({albedo_color = Color("322d29"), roughness = 0.89})
var gold := Build.mat({albedo_color = Color("dc862e"), metallic = 0.256, roughness = 0.41})
var blue := Build.mat({albedo_color = Color("5597ac"), emission_enabled = true, emission = Color("4dcae9"), emission_energy_multiplier = 1.7})
var warm := Build.mat({albedo_color = Color("f9a539"), emission_enabled = true, emission = Color("ff9d48"), emission_energy_multiplier = 1.8})

static func dress(pod: Node3D) -> void:
	var batch := FortKit.new(pod)
	var art := new(batch, 307)
	art.cabin()
	batch.commit(pod)
	batch.body.queue_free()

# Display type follows the face rather than pivoting over an adjacent shelf.
# Leave the full offer text intact for the prompt and the later state changes.
static func fit(tag: Label3D) -> void:
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.width = 486.0
	var size := tag.font.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER,
		tag.width, tag.font_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	tag.pixel_size = minf(1.354/tag.width,0.699/maxf(1.0,size.y))

func cabin() -> void:
	var deck := surface(DECK, {grain = Tex.masonry_grain()})
	kit.cyl(3.594/cos(PI/8.),3.594/cos(PI/8.),0.014,Transform3D(Basis(Vector3.UP,PI/8.),Vector3.UP*(Pod.DECK+0.027)),deck,false,8,false)
	var up := Vector3.UP
	var c := up*(Pod.DECK+Pod.ROOM_H)
	for spec: Array in [[0.993,0.059,smoke],[0.885,0.093,slate],[0.702,0.099,ivory],[0.635,0.107,smoke],[0.229,0.171,slate],[0.102,0.182,blue]]:
		rod(c,c-up*float(spec[1]),spec[0],spec[2],-1,32,false)
	for j in 24:
		var a := j*TAU/24.
		var p := c-up*0.122+Vector3(sin(a),0,cos(a))*0.431
		block(p,Vector3(0.038,0.026,0.413),slate,0.,Basis(Vector3.UP,a+0.176),false)
	for i in 8:
		kit.frame = Pod._face_xf(i*PI/4.,Pod.A-0.05,0.,Pod.DECK)
		# Ceiling cladding and corner channels stop short of the alarm ring.
		block(Vector3(0,3.841,-0.706),Vector3(0.151,0.089,1.088),slate)
		block(Vector3(0,3.833,-1.403),Vector3(1.731,0.091,0.102),slate)
		block(Vector3(0,3.841,-1.987),Vector3(0.097,0.081,1.034),ivory)
		block(Vector3(0,3.639,-0.12),Vector3(2.777,0.259,0.251),slate)
		block(Vector3(0,3.618,-0.256),Vector3(2.549,0.066,0.029),smoke)
		block(Vector3(0,3.629,-0.279),Vector3(0.999,0.032,0.024),ivory)
		for side: float in [-1.,1.]:
			var x := 1.398*side
			block(Vector3(x,1.927,-0.011),Vector3(0.118,3.773,0.127),slate)
			for h: float in [0.18,1.023,2.831,3.436]:
				block(Vector3(x,h,-0.048),Vector3(0.151,0.159,0.143),ivory)
				block(Vector3(x,h,-0.125),Vector3(0.064,0.066,0.026),smoke,0.006)
		if i==0: hatch()
		elif i==4: seats()
		else: bay()
	kit.frame = Transform3D.IDENTITY

func bay() -> void:
	block(Vector3(0,1.46,0.0),Vector3(1.757,2.751,0.075),slate,0.031)
	for side: float in [-1.,1.]:
		var x := 0.786*side
		block(Vector3(x,1.46,-0.087),Vector3(0.084,2.579,0.133),ivory,0.012)
		for y: float in [0.36,0.853,1.041,1.803,2.482,2.65]:
			rod(Vector3(x,y,-0.146),Vector3(x,y,-0.172),0.024,smoke,-1,6,false)
		beam(Vector3(0.501*side,0.571,-0.117),Vector3(0.501*side,0.889,-0.422),0.061,0.069,slate)
		block(Vector3(side*0.84,1.45,-0.063),Vector3(0.043,2.713,0.09),gold)
	block(Vector3(0,0.461,-0.121),Vector3(1.264,0.383,0.053),slate)
	for i in 17:
		block(Vector3((i-8)*0.067,0.461,-0.155),Vector3(0.041,0.232,0.024),smoke,0.006,Basis(Vector3.BACK,0.19),false)
	block(Vector3(0,2.159,-0.122),Vector3(1.436,0.764,0.037),smoke)
	for y: float in [1.775,2.536]:
		block(Vector3(0,y,-0.145),Vector3(1.404,0.022,0.035),slate,0.)
	for k in 6:
		block(Vector3(0.09*k-0.225,0.751,-0.127),Vector3(0.056,0.024,0.053),ivory if k<4 else gold,0.,Basis.IDENTITY,false)
	for y: float in [3.008,3.171,3.334]:
		block(Vector3(0,y,-0.04),Vector3(1.652,0.109,0.09),slate,0.014)
		block(Vector3(0,y,-0.091),Vector3(1.493,0.041,0.024),smoke,0.)

func hatch() -> void:
	for s: float in [-1.,1.]:
		block(Vector3(s*0.98,1.45,0.005),Vector3(0.172,2.763,0.114),slate)
		block(Vector3(s*0.902,1.45,-0.06),Vector3(0.051,2.592,0.033),gold)
		for y: float in [0.316,1.484,2.476]:
			block(Vector3(s*0.961,y,-0.056),Vector3(0.227,0.16,0.098),ivory)
			rod(Vector3(s*0.961,y,-0.114),Vector3(s*0.961,y,-0.136),0.052,smoke,-1,6,false)
		beam(Vector3(0.,1.331,0.015),Vector3(s*0.828,2.152,0.015),0.093,0.089,slate)
		beam(Vector3(0.,1.331,0.015),Vector3(s*0.828,0.514,0.015),0.093,0.089,slate)
	var p := Vector3(0.,1.331,-0.011)
	for spec: Array in [[0.432,0.044,smoke],[0.354,0.082,ivory],[0.298,0.096,slate],[0.207,0.113,smoke]]:
		rod(p,p-Vector3.BACK*float(spec[1]),spec[0],spec[2],-1,12,false)
	for i in 2:
		for s: float in [-1.,1.]:
			beam(Vector3(0,1.448-i*0.126,-0.139),Vector3(s*0.116,1.372-i*0.126,-0.139),0.022,0.032,warm,0.)
	# The original light and button stay uncovered.
	for k in 3:
		block(Vector3(-1.381+k*0.082,1.259,-0.093),Vector3(0.047,0.094,0.044),ivory,0.006)
	for j in 17:
		block(Vector3((j-8)*0.107,0.129,-0.019),Vector3(0.06,0.133,0.051),gold,0.,Basis(Vector3.BACK,0.52),false)

func seats() -> void:
	for x: float in [-0.8,0.,0.8]:
		block(Vector3(x,0.56,-0.328),Vector3(0.701,0.109,0.536),seat,0.039)
		block(Vector3(x,1.591,-0.113),Vector3(0.517,0.29,0.136),seat,0.034)
		block(Vector3(x,0.879,-0.164),Vector3(0.192,0.145,0.055),ivory)
		block(Vector3(x,0.879,-0.194),Vector3(0.102,0.078,0.031),strap)
		for s: float in [-1.,1.]:
			beam(Vector3(x+s*0.175,1.491,-0.131),Vector3(x+s*0.055,0.912,-0.158),0.068,0.036,strap)
			block(Vector3(x+s*0.295,1.163,-0.096),Vector3(0.044,1.136,0.084),slate)
			block(Vector3(x+s*0.26,0.261,-0.296),Vector3(0.084,0.423,0.153),slate)
	for s: float in [-1.,1.]:
		block(Vector3(s*1.142,2.749,-0.052),Vector3(0.088,1.063,0.118),slate)
		block(Vector3(0,2.75+s*0.49,-0.052),Vector3(2.244,0.083,0.118),slate)
		block(Vector3(s*1.14,2.75,-0.126),Vector3(0.021,0.343,0.032),blue,0.)
