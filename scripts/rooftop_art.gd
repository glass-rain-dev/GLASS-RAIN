extends "res://scripts/map_art.gd"
# Details sit on the roofs, not on the navigation region. Only keep the
# materials when the level is running. A failing bridge gets its own kit.
var steel := Build.mat({albedo_color = Color("637481"), roughness = 0.57, metallic = 0.48})
var shadow := Build.mat({albedo_color = Color("202535"), roughness = 0.62})
var paint := Build.mat({albedo_color = Color("d78435"), roughness = 0.46, metallic = 0.15})
var pearl := Build.mat({albedo_color = Color("b3cbd2"), emission_enabled = true, emission = Color("73acc7"), emission_energy_multiplier = 0.5})
var lamp := Build.mat({shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED, albedo_color = Color("ff8534")})
var stripe: Material

func finishes(deck: Material, brick: Material, storm: bool) -> Dictionary:
	var felt := preload("res://scripts/rooftop_deck.gdshader")
	var grain := Tex.masonry_grain()
	stripe = surface(felt, {grain = grain, rain = storm, stripe = true})
	return {
		deck: surface(felt, {grain = grain, rain = storm}),
		brick: surface(preload("res://scripts/catacomb_masonry.gdshader"), {grain = grain, rain = storm, course = 1})
	}

# Setbacks, observation galleries, masts and rooftop plant on two depth
# planes. The near ring leaves the playable roofs well clear of the flats.
func skyline() -> void:
	var windows := surface(preload("res://scripts/rooftop_skyline.gdshader"), {})
	for tier in 2:
		var count := 29 + 17 * tier
		for i in count:
			var a := TAU * (i + rng.randf_range(-0.14,0.14)) / count
			var r := rng.randf_range(114,143) if tier == 0 else rng.randf_range(183,243)
			var p := Vector3(cos(a),0,sin(a)) * r
			var w := rng.randf_range(14,25)
			var d := rng.randf_range(12,22)
			var h := rng.randf_range(-4,45) if tier == 0 else rng.randf_range(30,86)
			var spire := i % 6 == tier * 2
			if spire: h += 25
			block(p + Vector3.UP*(h-54)*0.5, Vector3(w,h+54,d), windows, 0.0, Basis.IDENTITY, false)
			for j in (3 if spire else (i % 3)):
				var rise := rng.randf_range(3,10)
				block(p + Vector3.UP*h, Vector3(w+0.7,1.2,d+0.7), shadow, 0.0, Basis.IDENTITY, false)
				w *= 0.73
				d *= 0.78
				block(p + Vector3.UP*(h+rise*0.5), Vector3(w,rise,d), windows, 0.0, Basis.IDENTITY, false)
				h += rise
			p.y = h
			if spire or i % 4 == 1:
				var up := Vector3.UP * (19.0 if spire else 8.0)
				rod(p,p+up,0.68,shadow,0.1,6,false)
				rod(p+up,p+up+Vector3.UP*0.65,0.29,lamp,-1,6,false)
				for side: float in [-1.0,1.0]:
					rod(p+Vector3.RIGHT*side*w*0.42,p+up*0.68,0.075,shadow,-1,4,false)
			else:
				for j in 3:
					block(p+Vector3((j-1)*w*0.27,0,1),Vector3(w*0.19,rng.randf_range(2,7),4),shadow,0.0,Basis.IDENTITY,false)

func tower(at: Vector3, w: float, d: float, main: bool) -> void:
	# Deep fascia, corner downpipes and shadow bands between banks of windows.
	if not main and at.y > 14: return # the cabin rises from the centre roof
	for k in 4:
		var b := Basis(Vector3.UP, k*PI*0.5)
		var width := w if k%2 == 0 else d
		var depth := d if k%2 == 0 else w
		var p := at + b.z * depth * 0.5
		block(p+Vector3.DOWN*0.47+b.z*0.21,Vector3(width+0.56,0.16,0.23),steel,0.015,b)
		block(p+Vector3.DOWN*0.61+b.z*0.12,Vector3(width+0.36,0.14,0.22),shadow,0.0,b)
		for floor_y: float in [0.45,6.9,13.35]:
			if floor_y > at.y-1.4: continue
			var lip := Vector3(p.x,floor_y,p.z) + b.z*0.11
			block(lip,Vector3(width+0.34,0.16,0.21),steel,0.0,b)
		for s: float in [-1.0,1.0]:
			var corner := p + b.x*(width*0.5 - 0.42)*s + b.z*0.16
			rod(corner-Vector3.UP*0.51,corner-Vector3.UP*25,0.123,steel)
			for j in 4:
				var clamp_pos := corner-Vector3.UP*(0.9+j*3.3)
				rod(clamp_pos,clamp_pos-Vector3.UP*0.12,0.154,shadow)
		if not main: continue
		# Recessed drain and service stripe inside the coping.
		var strip := p - b.z*0.86+Vector3.UP*0.025
		block(strip,Vector3(width-1.62,0.006,0.1),stripe,0.0,b,false)
		var drain := strip - b.z*0.59 - b.x*(width*0.5-2)
		block(drain,Vector3(0.74,0.014,0.48),shadow,0.0,b,false)
		for j in 9:
			block(drain+b.x*(j-4)*0.076+Vector3.UP*0.011,Vector3(0.034,0.018,0.46),steel,0.0,b,false)
	if not main: return
	var p := at+Vector3(0.36*w,0.2,0)
	for i in 5:
		var v := p + Vector3.BACK*d*(i-2)*0.145
		rod(v-Vector3.BACK*0.06,v+Vector3.BACK*0.06,0.17,paint)
	# Two parallel surface conduits from the plant to the riser.
	for i in 2:
		var a := at+Vector3(-0.25*w+0.21*i,0.068,-0.25*d)
		var bend := a + Vector3.BACK*(d*0.062+i*0.1)
		var end := Vector3(p.x,bend.y,bend.z)
		rod(a,bend,0.043,steel)
		rod(bend,end,0.043,steel)
		for j in 5:
			var v := bend.lerp(end,0.1+j*0.21)
			block(v,Vector3(0.075,0.108,0.12),shadow,0.006)

func plant(p: Vector3, size: Vector3) -> void:
	var top := p + Vector3.UP*(size.y*0.5)
	var r := minf(size.x,size.z)*0.36
	for i in 16:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16)
		var b := a.rotated(Vector3.UP,TAU/16)
		for f: float in [0.5,0.73,1.0]:
			var v := top + Vector3.UP*0.078
			rod(v+a*r*f,v+b*r*f,0.014,steel,-1,5,false)
	for side: float in [-1.0,1.0]:
		var v := p+Vector3.RIGHT*side*size.x*0.5
		block(v,Vector3(0.075,size.y*0.76,size.z*0.44),shadow)
		for i in 7:
			block(v+Vector3(side*0.046,(i-3)*0.097,0),Vector3(0.04,0.038,size.z*0.42),steel,0.005)
		block(v+Vector3(side*0.045,size.y*0.28,0),Vector3(0.035,0.064,size.z*0.38),paint)
		var label := p+Vector3(0.36,size.y*0.38,side*(size.z*0.5+0.01))
		block(label,Vector3(0.4,0.083,0.035),steel)
		block(label+Vector3(0.11,0,side*0.026),Vector3(0.084,0.042,0.02),pearl,0.003)

# A length of gantry. The end reflectors and bolt plates are built on the
# actual surviving rail sections, even when a storm cuts a gap mid-span.
func rail(p: Vector3, axis: Vector3, length: float) -> void:
	var b := Basis.looking_at(-axis)
	var n := ceili(length/2.35)
	block(p+Vector3.UP*0.52,Vector3(0.185,0.055,length),steel,0.012,b)
	for i in n+1:
		var u := float(i)/n
		var v := p + axis*(length-0.18)*(u-0.5)
		block(v,Vector3(0.196,1.07,0.13),steel,0.008,b)
		block(v+Vector3.UP*0.345,Vector3(0.206,0.15,0.144),paint,0.005,b)
		if i==0 or i==n:
			block(v+Vector3.UP*0.525,Vector3(0.22,0.083,0.165),lamp,0.01,b)
		elif i%2==0:
			block(v+Vector3.UP*0.53,Vector3(0.21,0.063,0.15),pearl,0.005,b)
		if i<n:
			var h := Vector3.UP*(0.4 if i%2==0 else -0.4)
			beam(v+h,v+axis*(length-0.18)/n-h,0.17,0.063,steel,0.004)

func span(a: Vector3,b: Vector3, ramp := false) -> void:
	var rot := Basis.looking_at(a-b)
	var centre := (a+b)*0.5
	var length := a.distance_to(b)
	var count := maxi(1,ceili(length/2.4))
	for s: float in [-1.0,1.0]:
		var p := centre + rot.x*1.036*s
		block(p-rot.y*0.33,Vector3(0.19,0.29,length),shadow,0.0,rot)
		block(p-rot.y*0.46,Vector3(0.25,0.065,length),steel,0.005,rot)
		for i in count:
			var v := p + rot.z*length*((i+0.5)/count-0.5)
			block(v+rot.y*0.009,Vector3(0.077,0.015,0.76*length/count),paint,0.003,rot)
			if ramp:
				var pole := v+rot.x*0.183*s
				rod(pole,pole+Vector3.UP*0.81,0.043,steel)
				rod(pole+Vector3.UP*0.62,pole+Vector3.UP*0.74,0.054,pearl)
		if ramp:
			block(p+rot.x*0.183*s+Vector3.UP*0.8,Vector3(0.13,0.041,length),paint,0.006,rot)
	for i in count+1:
		var v := a.lerp(b,lerpf(0.14/length,1.0-0.14/length,float(i)/count))
		block(v,Vector3(2.26,0.025,0.116),steel,0.003,rot)
		for s: float in [-1.0,1.0]:
			block(v+rot.x*s*0.93+rot.y*0.014,Vector3(0.061,0.02,0.06),shadow,0.003,rot,false)

func stair(v: Vector3, dir: float) -> void:
	block(v-Vector3.BACK*dir*0.538,Vector3(2.99,0.047,0.088),steel)
	for s: float in [-1.0,1.0]:
		block(v+Vector3(s*1.25,0,-dir*0.54),Vector3(0.38,0.053,0.094),paint)
		var p := v+Vector3(s*1.56,1.0,0)
		block(p,Vector3(0.155,0.05,1.14),steel)
		block(p-Vector3.BACK*dir*0.51,Vector3(0.165,0.06,0.105),pearl)

# A slotted bezel over the neon. Use the original light source behind
# the slots so all of the strips short out together.
func lightbox(p: Vector3, size: Vector3) -> void:
	var b := Basis(Vector3.UP, PI * 0.5 if size.x < size.z else 0.0)
	var w := maxf(size.x, size.z)
	for s: float in [-1.0, 1.0]:
		block(p + Vector3.UP * size.y * s * 0.49, Vector3(w + 0.12, 0.15, 0.42), steel, 0.02, b)
		block(p + b.x * s * w * 0.49, Vector3(w * 0.03, size.y, 0.4), shadow, 0.02, b)
		var side := p + b.z * s * 0.17
		for i in 3:
			block(side + Vector3.UP * size.y * (i - 1) * 0.23, Vector3(w, size.y * 0.13, 0.06), shadow, 0.005, b)
		for i in 5:
			block(side + b.x * w * (i - 2) * 0.14, Vector3(w * 0.081, size.y, 0.066), shadow, 0.005, b)

# Screen-printed emblems for the four generator signs. Keep the entire
# illustration in the existing emission map so it flickers and dies as one.
const TYPE := {
	"A":"0e11111f111111", "D":"1e11111111111e", "E":"1f10101e10101f", "G":"0f10101711110f",
	"I":"1f04040404041f", "L":"1010101010101f", "N":"11191915131311", "O":"0e11111111110e",
	"R":"1e11111e141211", "T":"1f040404040404", "V":"11111111110a04", "W":"1111111515150a",
	"Y":"11110a04040404"
}

static func poster(col: Color) -> ImageTexture:
	var name: String = "RELAY" if col.b<0.6 and col.g<0.5 else ("TIDE" if col.b>0.9 else ("GROVE" if col.g>0.9 else "DAWN"))
	var img := Image.create(512,256,false,Image.FORMAT_RGB8)
	var dusk := Color("0b1020")
	var ink := dusk.lerp(col,0.23)
	var ice := col.lerp(Color.WHITE,0.74)
	img.fill(dusk)
	for i in 2:
		img.fill_rect(Rect2i(11,12+i*229,490,3),col)
		img.fill_rect(Rect2i(11+i*487,12,3,230),col)
	for j in 10:
		img.fill_rect(Rect2i(216,50+j*16,263,2),ink)
	# Each word is paired with a small, different silhouette recognizable
	# even when the billboard is at the other end of the block.
	for y in range(-90,91):
		for x in range(-90,91):
			var v := Vector2(x,y)
			var r := v.length()
			if r>89: continue
			var c := col if r>85 else ink
			match name:
				"RELAY":
					if (absf(r-41)<5 or absf(r-62)<5) and abs(x)>abs(y)*0.85: c=col
					if r<18 or (y>12 and abs(x)<y*0.38 and y<67): c=ice
				"TIDE":
					if r<67: c=ice if y<0 else dusk
					if y>sin(x*0.055)*13-14 and r<73: c=col if fposmod(y-sin(x*0.055)*13+14,22)<12 else dusk
				"GROVE":
					var leaf := absf(v.x+v.y)*0.66
					var t := (v.x-v.y)*0.5
					if leaf < (1.-t*t/2500.)*37.: c=col if v.x+v.y>0 else ice
					if absf(v.x+v.y)<5 and t<30 and t>-56: c=dusk
				"DAWN":
					if r<65 and y<36: c=ice if y<0 else col
					if y>0 and y<54 and y%14<5: c=dusk
			img.set_pixel(115+x,128+y,c)
	var start := 350 - (name.length()*9-1)*3
	for i in name.length():
		var glyph: String = TYPE[name[i]]
		for row in 7:
			var bits := glyph.substr(2*row,2).hex_to_int()
			for j in 5:
				if bits & (16 >> j):
					img.fill_rect(Rect2i(start+i*54+j*9,83+row*12,10,13),ice)
	img.fill_rect(Rect2i(220,192,199,6),col)
	for i in 4:
		img.fill_rect(Rect2i(428+13*i,192,8,6),ice)
	for y in range(0,256,4):
		img.fill_rect(Rect2i(0,y,512,1),dusk)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
