extends "res://scripts/view_parts.gd"
# The pistol's visible action. +Z points back towards the player.

# The arched slide is one loft per side of the ejection port. Each cut
# narrows the actual flank between the rails and the upper shoulders.
static func _section(z: float, cut: float, taper: float, rake: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(-22,30.5),Vector2(22,30.5),Vector2(26.5,34),
			Vector2(27,37),Vector2(27-cut,40),Vector2(27-cut,62),Vector2(26.6,65),
			Vector2(25.5,68),Vector2(21,74),Vector2(17,77),Vector2(12,79),
			Vector2(9,79.8),Vector2(-9,79.8),Vector2(-12,79),Vector2(-17,77),
			Vector2(-21,74),Vector2(-25.5,68),Vector2(-26.6,65),Vector2(-27+cut,62),
			Vector2(-27+cut,40),Vector2(-27,37),Vector2(-26.5,34)]:
		var q := p.move_toward(Vector2(0,55),taper)
		ring.append(Vector3(q.x,q.y,z+rake*(p.y-52))*0.001)
	return ring

func _slide_end(nose: bool) -> void:
	var start := -293.0 if nose else -80.0
	var end := -135.0 if nose else -18.0
	var prev := _section(start,0,3.4 if nose else 0.7,0)
	_face("oxide",Array(prev),Vector3.FORWARD,0.11,0.76)
	var curr := _section(start+(5.0 if nose else 0.7),0,0,0)
	_join("oxide",prev,curr,0.76)
	prev = curr
	var count := 5 if nose else 7
	for i in count:
		var z := (-266.0 if nose else -73.0) + i*6.6
		for step: Vector4 in [Vector4(0,0,0.04,1),Vector4(0.84,1.55,0.65,0.78),
				Vector4(3.03,1.55,0.0,0.37),Vector4(4.1,0.0,0.8,0.85)]:
			curr = _section(z+step.x,step.y,0,0.16)
			for k in curr.size():
				var j := (k+1)%curr.size()
				var flank := k in [3,4,5,17,18,19]
				var n := (prev[j]-prev[k]).cross(curr[k]-prev[k]).normalized()
				_face("oxide",[prev[k],prev[j],curr[j],curr[k]],n,step.z if flank else 0.04,step.w if flank else 1.0)
			prev = curr
	curr = _section(end-(0.7 if nose else 2.75),0,0,0)
	_join("oxide",prev,curr,0.04)
	prev = curr
	curr = _section(end,0,0.7 if nose else 2.2,0)
	_join("oxide",prev,curr,0.75)
	_face("oxide",Array(curr),Vector3.BACK,0.02,0.69 if nose else 0.95)

func slide() -> void:
	_slide_end(true)
	_slide_end(false)
	# Left side of the window stays intact. The low right lip reveals
	# the barrel hood in battery and the feedway when the slide locks.
	_profile("oxide",[Vector2(-22,30.5),Vector2(22,30.5),Vector2(26.6,34),
		Vector2(27,37),Vector2(27,46),Vector2(24,49),Vector2(19,49),
		Vector2(16,42),Vector2(-10,42),Vector2(-13,46),Vector2(-13,78.4),
		Vector2(-17,77),Vector2(-21,74),Vector2(-25.5,68),Vector2(-26.6,65),
		Vector2(-27,62),Vector2(-27,36),Vector2(-26.5,34)],-136,-79,0.57)
	_block("recess",Vector3(2,42.2,-107),Vector3(24,0.95,53),0.16)
	# Extractor claw and retaining pin, right side.
	_profile("dark",[Vector2(50,-84),Vector2(60,-84),Vector2(61,-72),
		Vector2(59,-56),Vector2(53,-56),Vector2(52,-73)],25.4,28.1,0.63,SIDE)
	_pin("steel",Vector3(28.02,56,-64),2.15,SIDE)
	# Matte sighting plane, cut away with the port.
	_block("dark",Vector3(0,79.83,-208),Vector3(17.5,0.55,143),0.18)
	_block("dark",Vector3(0,79.83,-50),Vector3(17.5,0.55,57),0.18)
	for side: float in [-1,1]:
		_block("oxide",Vector3(side*9.3,79.82,-206),Vector3(0.9,0.6,140),0.2)
		_block("dark",Vector3(side*25.52,32.2,-159),Vector3(1.25,1.8,222),0.44)
	# Recessed rear insert, contoured slide rails and the firing pin bushing.
	_profile("recess",[Vector2(-13,34),Vector2(13,34),Vector2(15.5,39),Vector2(15.5,65),
		Vector2(12,71),Vector2(-12,71),Vector2(-15.5,65),Vector2(-15.5,39)],-19,-17.13,0.48)
	_profile("dark",[Vector2(-11.8,35),Vector2(11.8,35),Vector2(14,39),Vector2(14,64),
		Vector2(10.8,69.6),Vector2(-10.8,69.6),Vector2(-14,64),Vector2(-14,39)],-17.7,-15.83,0.66)
	_turn("oxide",Vector3(0,51,-15.9),[Vector3(6,0,0),Vector3(6,0.35,-0.6),Vector3(5.35,0.9,0.64),
		Vector3(3.2,0.9,0.09),Vector3(2.8,0.6,0.73),Vector3(2.8,0,-0.6)])
	_pin("steel",Vector3(0,51,-15.77),2.68)
	for side: float in [-1,1]:
		_pin("oxide",Vector3(side*19.2,51,-18.06),2.6)
		for level in [38,41,44,58,61,64]:
			_block("oxide",Vector3(side*8.3,level,-15.69),Vector3(7,1.1,0.85),0.24)
		for j in 4:
			_block("oxide",Vector3(side*19.3,58+j*2.35,-17.95),Vector3(5.8,0.84,0.55),0.16)
	_block("recess",Vector3(0,80.08,-64),Vector3(8.6,0.55,28),0.18)
	_sights()

func indicator() -> void:
	_profile("steel",[Vector2(-3,-3),Vector2(-3,0),Vector2(-2,0.6),Vector2(2,0.6),
		Vector2(3,0),Vector2(3,-3)],-24,1,0.46)
	_pin("dark",Vector3(0,0.57,-3),1.65,UP)

func _sights() -> void:
	# Rear dovetail and a low bridge. The inserts sit proud of the steel
	# by a fraction of a unit so they don't fight the back face in ADS.
	_profile("dark",[Vector2(-19.5,76),Vector2(19.5,76),Vector2(17.5,81),Vector2(-17.5,81)],-46,-25,0.6)
	_profile("dark",[Vector2(-18.5,79),Vector2(18.5,79),Vector2(18.5,90),
		Vector2(15.3,93.8),Vector2(6,93.8),Vector2(6,84.8),Vector2(4.5,83),
		Vector2(-4.5,83),Vector2(-6,84.8),Vector2(-6,93.8),Vector2(-15.3,93.8),
		Vector2(-18.5,90)],-41,-25,0.64)
	for s in [-1,1]:
		var p := Vector3(11.8*s,89,-25)
		_insert(p,2.0,"green")
		for j in 3:
			_block("dark",Vector3(11.6*s,81.5+j*1.42,-24.94),Vector3(11.4,0.7,0.68),0.17)
	_pin("oxide",Vector3(0,82.9,-34),2.35,UP)
	_profile("dark",[Vector2(-6.6,79),Vector2(6.6,79),Vector2(4.4,84),
		Vector2(4.4,93.6),Vector2(-4.4,93.6),Vector2(-4.4,84)],-281,-264,0.55)
	_insert(Vector3(0,90,-264),2.64,"amber")

func _insert(p: Vector3, r: float, mat: String) -> void:
	_turn("oxide",p,[Vector3(r+1,0,0),Vector3(r+0.84,0.55,0.66),
		Vector3(r,0.55,0),Vector3(r,0.1,-0.7)])
	_turn(mat,p,[Vector3(r,0.22,0),Vector3(0.01,0.22,0)])

func barrel() -> void:
	_turn("steel",Vector3(0,45,0),[Vector3(8.95,-309,0),Vector3(10,-310,0.8),
		Vector3(12.1,-310,0.13),Vector3(13,-308.7,0.66),Vector3(13,-126,0.05)],Basis.IDENTITY,40)
	_turn("recess",Vector3(0,45,0),[Vector3(0.01,-265,0),Vector3(8.95,-265,0),
		Vector3(8.95,-309,0)],Basis.IDENTITY,36)
	# Barrel hood bevels visible through the open top and right side.
	_profile("steel",[Vector2(-11.8,42),Vector2(19,42),Vector2(23.2,49),
		Vector2(23.2,65),Vector2(18,72),Vector2(12,77.9),Vector2(-11.8,77.9)],-133.6,-81.2,1.24, Basis.IDENTITY,0.86)
	_turn("recess",Vector3(0,55,-81.3),[Vector3(10.5,0,0),Vector3(10,0.34,0),Vector3(0.01,0.34,0)])

func hammer() -> void:
	_profile("oxide",[Vector2(-6,-4),Vector2(1,-7),Vector2(19,-5),
		Vector2(28,-2),Vector2(28,5),Vector2(16,5),Vector2(6,7),Vector2(-4,5)],-5.6,5.6,0.68,SIDE)
	_turn("oxide",Vector3(0,24,8),[Vector3(3,-6.4,0),Vector3(7,-6.4,0.1),
		Vector3(8,-5.6,0.83),Vector3(8,5.6,0.17),Vector3(7,6.4,0.82),
		Vector3(3,6.4,0.05),Vector3(3,-6.4,-0.57)],SIDE)
	# Thumb serrations follow the curve of the spur.
	for j in 7:
		var a := -0.6+j*0.24
		var tilt := Basis(Vector3.RIGHT,a)
		_block("dark",Vector3(0,24,8)+tilt.z*8,Vector3(11.6,0.78,0.89),0.19,tilt)

func frame() -> void:
	_profile("poly",[Vector2(-21,-10),Vector2(21,-10),Vector2(26,-3),
		Vector2(26,24),Vector2(22.5,29.25),Vector2(-22.5,29.25),Vector2(-26,24),Vector2(-26,-3)],-208,-35,1.9)
	_profile("poly",[Vector2(-15,-24),Vector2(15,-24),Vector2(22,-17),
		Vector2(24,16),Vector2(22,29.25),Vector2(-22,29.25),Vector2(-24,16),Vector2(-22,-17)],-289,-169,1.65)
	_block("dark",Vector3(0,29.2,-156),Vector3(44,2.7,259),0.71)
	for k in 4:
		_profile("poly",[Vector2(-19,-31),Vector2(19,-31),Vector2(23,-27),Vector2(19,-22),
			Vector2(-19,-22),Vector2(-23,-27)],-285+k*25,-269+k*25,0.96)
	# Recess under the hammer and the curved web of the backstrap.
	_profile("poly",[Vector2(-10,-51),Vector2(0,-10),Vector2(12,0),Vector2(17,8),
		Vector2(22,9),Vector2(21,-13),Vector2(26,-27),Vector2(26,-42)],-17,17,1.4,SIDE)
	for s: float in [-1,1]:
		var axis := Basis(Vector3.UP,s*PI*0.5)
		_block("poly",Vector3(16*s,15,-26),Vector3(13,26,27),2.35)
		_pin("steel",Vector3(s*26,-0.1,-144),5.4,axis)
		_pin("dark",Vector3(s*26,11,-49),3.4,axis)
		_pin("dark",Vector3(s*26,13,-171),3.2,axis)
	_profile("oxide",[Vector2(17,-81),Vector2(24,-76),Vector2(25,-49),
		Vector2(19,-47)],-30.7,-25,0.8,SIDE)
	for j in 5:
		_block("steel",Vector3(-30.75,21,-57-j*3.6),Vector3(0.77,4.4,1.39),0.19)
	_pin("oxide",Vector3(-26,1,-75),6,Basis(Vector3.UP,-PI*0.5))
	# Continuous rounded guard with the front relieved for the support hand.
	_profile("poly",[Vector2(-8,-84),Vector2(-21,-86),Vector2(-32,-93),Vector2(-36,-100),
		Vector2(-36,-135),Vector2(-33,-142),Vector2(-27,-145),Vector2(-5,-147),
		Vector2(-5,-155),Vector2(-29,-153),Vector2(-38,-149),Vector2(-44,-137),
		Vector2(-44,-97),Vector2(-41,-88),Vector2(-24,-76),Vector2(-8,-74)],-12,12,1.24,SIDE)

func stop() -> void:
	_profile("oxide",[Vector2(-4,-48),Vector2(4,-48),Vector2(6,-41),
		Vector2(4,3),Vector2(-4,5)],-2,3,0.69,SIDE)
	_block("steel",Vector3(-3,0,-4),Vector3(6.6,7.1,17),0.95)
	for j in 4:
		_block("oxide",Vector3(-6.38,0,-10+j*3.8),Vector3(0.59,5.9,1.6),0.22)

func trigger() -> void:
	_profile("dark",[Vector2(1,-6),Vector2(-7,-2),Vector2(-13,-1),Vector2(-19,-5),
		Vector2(-22,-12),Vector2(-25,-12),Vector2(-24,-3),Vector2(-16,5),
		Vector2(-6,6),Vector2(1,3)],-4.2,4.2,0.72,SIDE)

func grip() -> void:
	_profile("poly",[Vector2(-15,-42),Vector2(-23,-38),Vector2(-28,-26),Vector2(-28,22),
		Vector2(-22,31),Vector2(-14,35),Vector2(14,35),Vector2(22,31),
		Vector2(28,22),Vector2(28,-26),Vector2(23,-38),Vector2(15,-42)],-157,9,2.5,UP)
	var panel := [Vector2(-141,-19),Vector2(-133,-25),Vector2(-47,-25),
		Vector2(-25,-14),Vector2(-20,20),Vector2(-37,28),Vector2(-134,28),Vector2(-141,23)]
	for s: float in [-1,1]:
		_profile("grip",panel,s*28.5-2,s*28.5+2,1.12,SIDE)
		for y in [-35,-128]:
			_pin("dark",Vector3(s*30.45,y,10),4.4,Basis(Vector3.UP,s*PI*0.5))
	_block("grip",Vector3(0,-88,41),Vector3(29,105,6),2.1)
	for i in 13:
		_block("poly",Vector3(0,-61-i*6.45,-35),Vector3(26,2.8,3.2),1.0)
	_profile("poly",[Vector2(-19,-47),Vector2(-31,-37),Vector2(-31,21),
		Vector2(-23,30),Vector2(23,30),Vector2(31,21),Vector2(31,-37),
		Vector2(19,-47)],-163,-148,2.9,UP)

func magazine() -> void:
	_block("oxide",Vector3(0,-96,10),Vector3(42,139,49),3)
	_block("dark",Vector3(0,-26.1,10),Vector3(29,4,40),1.1)
	for s: float in [-1,1]:
		var axis := Basis(Vector3.UP,s*PI*0.5)
		_block("oxide",Vector3(s*11,-21,17),Vector3(6,13,29),1.6)
		_block("steel",Vector3(s*9,-15,17),Vector3(6,3,30),0.7)
		_block("oxide",Vector3(s*21,-96,-3),Vector3(3,110,5.4),1.23)
		for i in 7:
			_turn("dark",Vector3(s*21,-47-i*15.7,21),[Vector3(3.2,0,0),
				Vector3(2.8,0.42,0.84),Vector3(2.4,0.12,-0.76),Vector3(0.01,0.12,-0.84)],axis,12)
	_block("dark",Vector3(0,-170,10),Vector3(58,13,77),2.6)
	_block("grip",Vector3(0,-168,-23),Vector3(53,11,21),2.3)
	_pin("oxide",Vector3(0,-176.5,23),6,Basis(Vector3.RIGHT,PI*0.5))

func cartridge() -> void:
	_turn("brass",Vector3(0,-18,8),[Vector3(7.4,-10,0),Vector3(7.6,14,0),
		Vector3(6.4,15,0),Vector3(6.4,17,0),Vector3(7.8,17,0),Vector3(7.8,19,0),Vector3(0.01,19,0)])
	_turn("copper",Vector3(0,-18,8),[Vector3(0.01,-24,0),Vector3(3,-23,0),
		Vector3(5,-21,0),Vector3(6.6,-16,0),Vector3(7,-9,0)])
	_pin("steel",Vector3(0,-18,27),2.6)
