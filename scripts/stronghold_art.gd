extends "res://scripts/map_art.gd"
# Frost-split limestone, creeping ivy, and the remains of the gate lodge.
const STONE = preload("res://scripts/stronghold_stone.gdshader")
var limestone: Material
var granite: Material
var curtain: Material
var iron: Material
var wood: Material
var dark: Material
var ivy_mat := Build.mat({vertex_color_use_as_albedo = true, roughness = 0.88,
	cull_mode = BaseMaterial3D.CULL_DISABLED, backlight_enabled = true, backlight = Color(0.12,0.16,0.045)})
var finishes := {}

static func stone(kind: int, gale: bool) -> ShaderMaterial:
	return surface(STONE, {kind = kind, gale = gale, grain = Tex.masonry_grain()})

func build(level) -> void:
	var mats: Dictionary = level._fm
	limestone = stone(2, level._typhoon)
	granite = stone(5, level._typhoon)
	iron = level._mat_metal
	wood = level._mat_wood
	dark = mats["dark"]
	curtain = stone(0, level._typhoon)
	finishes[level._mat_stone] = curtain
	finishes[level._mat_keep] = stone(1, level._typhoon)
	finishes[mats["trim"]] = limestone
	finishes[mats["moss"]] = granite
	finishes[mats["rock"]] = granite
	for side: float in [-1.0,1.0]:
		_passage(side * 32, 92, 4, 8, 4)
		_passage(side * 28, 68, 8, 7, 3)
		_gate(92, 1.7, side, true)
		_gate(68, 1.4, side, false)
	# Blind arcades between the buttresses of the sealed north wall.
	# Some of the reveal stones have come away.
	for k in range(-4,5):
		var x := k * 12.0
		var lintel := Vector3(x, 8, 41.58)
		arch(Transform3D(Basis.IDENTITY, lintel), 4.22, 5.22, 0.49, 0.44, 19, limestone)
		arch(Transform3D(Basis.IDENTITY, lintel), 3.91, 4.88, 0.21, 0.22, 21, granite)
		for s: float in [-1.0,1.0]:
			var column := lintel + Vector3.RIGHT * s * 4.43
			for j in 12:
				if rng.randf() > 0.12:
					block(column - Vector3.UP * (0.335 + j * 0.6667), Vector3(0.54,0.645,0.45), limestone,0.039)
			block(column, Vector3(0.82,0.31,0.71), limestone,0.045)
		if k == 0: _oculus(lintel + Vector3(0,0.37,0.23),1.0,Basis.IDENTITY)
	# Lamps left in the passage, well over the walkable space.
	for x: float in [-32.0,32.0,-28.0,28.0]:
		var outer := absf(x) > 30
		var at := Vector3(x,6.45 if outer else 5.48,92 if outer else 68)
		rod(at + Vector3.UP * 0.25, at + Vector3.UP * 1.65,0.023,iron)
		rod(at - Vector3.UP * 0.31, at + Vector3.UP * 0.31,0.185,mats["glow"],0.17,10)
		for k in 4:
			var a := at + Vector3(cos(k * PI/2),0,sin(k * PI/2))*0.174
			rod(a - Vector3.UP * 0.34,a + Vector3.UP * 0.34,0.022,iron)
		rod(at + Vector3.UP * 0.31,at + Vector3.UP * 0.51,0.34,iron,0.12,10)
		rod(at - Vector3.UP * 0.42,at - Vector3.UP * 0.31,0.12,iron,0.24,10)
		var lamp: OmniLight3D = level._omni(at + Vector3.DOWN * 0.38, Color(1,0.58,0.24),11.0,11.0 if level._typhoon else 8.8)
		lamp.omni_attenuation = 0.88
		lamp.light_volumetric_fog_energy = 1.35

func breach(steps: Array) -> void:
	# Small fractured courses stay on the high shoulders, away from the
	# low central crossing. Clods of pale rubble show the fresh break.
	for part: Array in steps:
		var y: float = part[2]
		if y < 4.0: continue
		for k in 26:
			var x := rng.randf_range(part[0],part[1])
			var pos := Vector3(x,y,68.0+rng.randf_range(-1.4,1.4))
			var r := rng.randf_range(0.12,0.59)
			var rot := Basis.from_euler(Vector3(rng.randf_range(-0.6,0.6),rng.randf()*PI,0.29))
			block(pos,Vector3(r*1.7,r,r*1.12),limestone if k % 3 == 0 else granite,0.04,rot)
		var corner := Vector3(lerpf(part[0],part[1],0.5),y,68.85)
		rod(corner-Vector3.UP*0.42,corner+Vector3(0.58,1.24,0.4),0.12,wood,0.086)

# The open spans in the middle wall are two segments wide. A shallow
# barrel vault fills only the upper corners, leaving both aisles open.
func _passage(x: float, z: float, radius: float, height: float, depth: float) -> void:
	var rise := 3.05 if radius < 5.0 else 2.55
	var spring := Vector3(x, height - rise, z)
	var n := 21 if radius < 5.0 else 31
	for i in n:
		var a := Vector2.from_angle(PI * i / n) * Vector2(radius,rise)
		var b := Vector2.from_angle(PI * (i+1) / n) * Vector2(radius,rise)
		wedge(Transform3D(Basis.IDENTITY,spring),a,b,Vector2(b.x,rise+0.08),Vector2(a.x,rise+0.08),depth+0.025,granite)
	for s: float in [-1.0,1.0]:
		var at := spring + Vector3.BACK * (depth*0.5 + 0.08) * s
		arch(Transform3D(Basis.IDENTITY,at),radius-0.03,rise-0.03,0.69,0.52,n,limestone)
		arch(Transform3D(Basis.IDENTITY,at),radius+0.71,rise+0.71,0.19,0.37,n+4,granite)
		for sign_x: float in [-1.0,1.0]:
			var jamb := at + Vector3.RIGHT * sign_x * (radius+0.33)
			var h := spring.y / 9.0
			for i in 9:
				block(jamb - Vector3.UP * h * (0.5+i),Vector3(0.66,h-0.018,0.58 if i%2 else 0.49),limestone,0.034)
			block(jamb, Vector3(0.96,0.27,0.86),limestone,0.045)
		if radius < 5:
			for k in [-1,0,1]:
				var start := at + Vector3(k*1.47,rise+2.0,0)
				block(start + Vector3.UP*1.27,Vector3(0.97,2.55,0.21),dark)
				for j: float in [-1.0,1.0]:
					block(start+Vector3(j*0.6,1.3,0),Vector3(0.22,2.64,0.4),limestone)
				arch(Transform3D(Basis.IDENTITY,start+Vector3.UP*2.1),0.53,0.75,0.24,0.43,9,limestone)
			block(at+Vector3.UP*(rise+1.98),Vector3(5.28,0.27,0.72),limestone,0.043)

func _oculus(at: Vector3, r: float, b: Basis) -> void:
	rod(at-b.z*0.31,at+b.z*0.04,r,dark,r,24)
	for i in 2:
		arch(Transform3D(b*Basis(Vector3.BACK,i*PI),at),r,r,0.26,0.42,13,limestone)
	for i in 8:
		var spoke := b * Vector3(cos(PI*i/4),sin(PI*i/4),0)
		rod(at+b.z*0.12,at+b.z*0.12+spoke*r,0.048,granite)
	rod(at,at+b.z*0.22,0.23,limestone)

func _gate(z: float, half: float, side: float, outer: bool) -> void:
	var door := Vector3(0,0,z + side * half)
	var facing := Basis(Vector3.UP, 0.0 if side > 0 else PI)
	var top := 19.98 if outer else 14.98
	# Leave the old oak and iron in the lower opening. Above the relieving
	# arch the gatehouse continues in the same stone as its flanking towers.
	block(door + Vector3(0,(top+8.5)*0.5,side*0.085),Vector3(8.05,top-8.5,0.37),curtain,0.035)
	arch(Transform3D(facing,door+Vector3(0,5.05,side*0.35)),3.96,3.12,0.78,0.72,19,limestone)
	block(door + Vector3(0,9.16,side*0.32),Vector3(8.85,0.48,0.83),limestone,0.05)
	for x in range(-5,6):
		var px := x * 0.71
		var h := 0.6 + 3.1 * sqrt(1.0 - pow(px/4.0,2.0))
		block(door+Vector3(px,4.38+h*0.5,side*0.074),Vector3(0.661,h,0.16),wood)
	for y: float in [4.91,5.76,6.97]:
		var span := 3.9 if y < 6 else 2.91
		block(door+Vector3(0,y,side*0.21),Vector3(span*2,0.19,0.1),iron)
		for j in range(-4,5):
			var p := door + Vector3(j*span*0.22,y,side*0.22)
			rod(p,p+facing.z*0.111,0.068,iron,0.045,6)
	_oculus(door+Vector3(0,12.15,side*0.41),1.46,facing)
	if outer:
		for i in range(-2,3):
			var p := door+Vector3(i*1.47,16.49,side*0.32)
			block(p,Vector3(0.78,2.26,0.21),dark)
			arch(Transform3D(facing,p+Vector3.UP*0.94),0.44,0.57,0.23,0.35,7,limestone)
		block(door+Vector3(0,15.25,side*0.38),Vector3(8.0,0.28,0.8),limestone)

# Leaves on the actual wall plane. Omit any curtain that would be left
# hanging across the gale's breach or a wider middle gate.
func ivy(at: Vector3, out: Vector3, w: float, h: float) -> void:
	if absf(at.z-68.0)<2.3 and absf(absf(at.x)-28.0)<10.0: return
	for clip: AABB in kit.clip:
		if clip.grow(2.0).has_point(at): return
	var along := out.cross(Vector3.UP)
	var t := kit._tool(ivy_mat,at,false)
	for i in 6:
		var length := h * rng.randf_range(0.33,1.0)
		var p := at + along * w * (i/5.0-0.5)
		var tone := Color(0.09,0.135,0.036).lerp(Color(0.27,0.31,0.085),rng.randf())
		for j in ceili(length*4):
			var next := p + along*rng.randf_range(-0.1,0.1) - Vector3.UP*0.255
			var width := rng.randf_range(0.115,0.3) * (1.0 - 0.53 * j / (length*4))
			var center := p + out * rng.randf_range(0.016,0.13)
			t.set_color(tone.darkened(rng.randf_range(0.0,0.38)))
			var n := (out + Vector3.UP * 0.5).normalized()
			for s: float in [-1.0,1.0]:
				var tip := center + along * s * width + Vector3.DOWN * 0.088
				var base := p + along * s * 0.044 + Vector3.UP * 0.13
				FortKit._tri(t,center,base,tip,n,n,n,out)
				FortKit._tri(t,center,tip,next+out*0.07,n,n,n,out)
			p = next
