extends "res://scripts/view_parts.gd"
# Local millimetres, +Z towards the shoulder. Keep each moving group a single
# mesh, including the small steelwork. The offsets match the original hand rigs.
const LEFT := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)

func _outline(mat: String, xy: Array, lo: float, hi: float, bevel: float, axes := Basis.IDENTITY, origin := Vector3.ZERO) -> void:
	var path := PackedVector2Array()
	for i in range(0,xy.size(),2):
		path.append(Vector2(xy[i],xy[i+1]))
	_profile(mat,path,lo,hi,bevel,axes,1.0,origin)

func _pad(mat: String, p: Vector3, width: float, height: float, depth: float, cut: float, bevel: float, axes := Basis.IDENTITY) -> void:
	var x := width*0.5
	var y := height*0.5
	cut = minf(cut,minf(x,y)*0.92)
	var a := x-cut
	var b := y-cut
	_outline(mat,[-a,-y,a,-y,x,-b,x,b,a,y,-a,y,-x,b,-x,-b],-depth*0.5,depth*0.5,bevel,axes,p)

func _screw(p: Vector3, r: float, axes := Basis.IDENTITY, angle := 0.0) -> void:
	_pin("steel",p,r,axes)
	_block("recess",p+axes.z*0.87,Vector3(r*1.17,r*0.22,0.15),0.0,axes*Basis(Vector3.BACK,angle))

func _band(mat: String, p: Vector3, r: float, length: float, lip: float, axis := Basis.IDENTITY) -> void:
	var h := length*0.5
	var b := minf(lip*0.5,h*0.6)
	_turn(mat,p,[Vector3(r-lip,-h,0),Vector3(r-b,-h,-0.38),Vector3(r,-h+b,0.7),
		Vector3(r,h-b,0.02),Vector3(r-b,h,0.75),Vector3(r-lip,h,0.05)],axis)

func _slot(p: Vector3, w: float, h: float, axis := LEFT) -> void:
	_pad("dark",p,w+3,h+3,2.5,h*0.43,0.7,axis)
	_pad("recess",p+axis.z*1.24,w,h,0.2,h*0.39,0,axis)

func _drum(p: Vector3, r: float, width: float, axis: Basis) -> void:
	_band("oxide",p,r,width,r-0.1,axis)
	for k in 20:
		var b := axis*Basis(Vector3.BACK,k*PI/10.0)
		_block("dark",p+b.y*r,Vector3(r*0.135,1.15,width-2),0.36,b)
	_screw(p+axis.z*width*0.5,r*0.52,axis,0.38)

# Pressed magazines. Rib paths follow the bend in the shell. The floor plate
# and lips are separate from the wall and visible during the change.
func _box_mag(half_width: float, z: float, y: float, bend: float) -> void:
	var low := z-bend
	var mid := z-bend*0.28
	var mat := "oxide" if half_width > 20 else "dark"
	_outline(mat,[z-35,y, z+35,y, mid+35,y-111, low+34,y-205, low-34,y-188, mid-35,y-103],-half_width,half_width,2.4,LEFT)
	for side in [-1,1]:
		var x: float = half_width*side
		for dz in [-23,0,23]:
			_outline(mat,[z+dz-5,y-37,z+dz+5,y-37,mid+dz+6,y-107,low+dz+10,y-180,
				low+dz,y-178,mid+dz-5,y-107],x-1.8,x+1.8,1.4,LEFT)
		_pad("dark",Vector3(x,y-10,z),57,20,3,4,1,LEFT)
		_pad("oxide",Vector3(x*0.67,y+1,z+8),43,9,5,2,0.8,LEFT)
	_pad("recess",Vector3(0,y,z),half_width*1.38,61,1.2,4,0.45,UP)
	_block("dark",Vector3(0,y-202,low),Vector3(half_width*2+5,18,75),2.8,Basis(Vector3.RIGHT,0.28))
	_pad("oxide",Vector3(0,y-211,low-3),half_width*2-6,61,3,6,1,UP*Basis(Vector3.RIGHT,0.28))

func rifle_mag() -> void:
	_box_mag(25,-60,-40,44)

func compact_mag() -> void:
	_box_mag(19,-151,-10,39)

func top_rounds() -> void:
	for side in [-1,1]:
		var p := Vector3(7*side,side*1.8,0)
		_turn("brass",p,[Vector3(5,-16,0),Vector3(6,-12,0),Vector3(7,20,0),
			Vector3(6,21,0),Vector3(7,23,0),Vector3(0.1,23,0)],Basis.IDENTITY,14)
		_turn("copper",p,[Vector3(0.1,-30,0),Vector3(3,-26,0),Vector3(5,-16,0)],Basis.IDENTITY,12)

func rifle_upper() -> void:
	_outline("oxide",[-29,45,29,45,32,48,32,98,28,106,18,118,-18,118,-28,106,-32,98,-32,48],-240,160,2)
	_pad("dark",Vector3(0,83,158),65,69,10,14,1.6)
	for s in [-1,1]:
		_pad("dark",Vector3(s*32,94,-9),231,6,3,2,0.8,LEFT)
		_pad("oxide",Vector3(s*32,54,13),256,9,4,4,1.2,LEFT)
		_pad("oxide",Vector3(s*32,78,129),53,38,7,10,1.4,LEFT)
	_band("dark",Vector3(0,60,167),27,18,8)
	_band("oxide",Vector3(0,60,180),24,7,5)
	_pad("dark",Vector3(0,114,146),27,18,48,5,1.4)
	_outline("oxide",[-37,-10,-32,-15,-16,-14,-10,-9,12,-9,19,-14,32,-14,37,-9,36,2,
		12,3,9,0,-10,0,-20,6,-35,5],111,124,1.5,UP,Vector3(0,0,166))
	_pad("dark",Vector3(-28,117,178),21,12,7,3,1.2)
	for x in [-34,-30,-26,-22,20,24,28,32]:
		_block("oxide",Vector3(x,117,181.5),Vector3(1.5,9,1.5),0.5)
	_screw(Vector3(-22,124,168),4,UP,-0.6)
	_screw(Vector3(-35.5,78,130),5,LEFT,1.1)
	for i in 5:
		_slot(Vector3(-31.2,88,-210-54*i),33,12)
		_slot(Vector3(31.2,88,-210-54*i),12,33,SIDE)
	_pad("dark",Vector3(0,85,-479),65,66,10,11,1.5)
	_band("oxide",Vector3(0,85,-491),19,16,7)

func rifle_catch() -> void:
	_outline("oxide",[-39,13,-21,13,-21,26,-26,32,-25,43,-35,43,-36,32,-39,28],30,39,1,LEFT)
	_pad("dark",Vector3(-40,21,-30),19,16,5,4,0.9,LEFT)
	for i in 4:
		_block("steel",Vector3(-42.6,16+i*3,-30),Vector3(13,1.25,1.1),0.4,LEFT)
	_pin("steel",Vector3(-39,36,-30),3,LEFT)

func compact_upper() -> void:
	_outline("oxide",[-30,36,30,36,32,40,32,54,23,64,-23,64,-32,54,-32,40],-310,30,1.6)
	_pad("dark",Vector3(0,29,30),64,65,13,11,2)
	_pad("oxide",Vector3(0,28,37),54,55,6,9,1.3)
	_band("dark",Vector3(0,30,43),14,7,13.8)
	_screw(Vector3(0,30,46.5),9,Basis.IDENTITY,-0.43)
	for x in [-19,19]:
		_pin("steel",Vector3(x,14,40),4)
		_block("dark",Vector3(x,58,-142),Vector3(4,9,311),1)
	for i in 4:
		_slot(Vector3(-30,20,-170-i*35),22,8)
	# Dovetail, folded protective ears and an open U notch.
	_pad("dark",Vector3(0,72,0),48,11,27,3,1)
	_outline("oxide",[-20,75,20,75,18,95,15,102,10,102,10,88,7,84,-7,84,-10,88,-10,102,-15,102,-18,95],-4,7,0.9)
	for s in [-1,1]:
		_outline("dark",[-17,73,16,73,16,83,8,101,-4,104,-13,100],s*25-2.5,s*25+2.5,0.85,LEFT)
		_pin("steel",Vector3(s*14,92,7),2.4)
	_drum(Vector3(-30,79,0),8,8,LEFT)

func compact_handle() -> void:
	_pad("oxide",Vector3(-44,45,-115),15,10,29,3,0.8,LEFT)
	_pad("dark",Vector3(-61,45,-115),26,16,12,5,1.6,LEFT)
	_screw(Vector3(-67,45,-115),4.5,LEFT,0.2)
	for i in 4:
		_block("oxide",Vector3(-64+i*2.3,45,-102),Vector3(1.2,8,1.4),0.45)

# Anti-tank rifle. Leave the top of the action open between the two bridges:
# the polished bolt body can then actually withdraw from under the cartridge.
func heavy_receiver() -> void:
	var centre := Vector3(0,85,0)
	_band("oxide",centre+Vector3(0,0,-218),36,84,9)
	_band("oxide",centre+Vector3(0,0,70),36,260,9)
	for k in range(2,31):
		var a := TAU*float(k)/32
		var b := TAU*float(k+1)/32
		var v := Vector2(sin(a),cos(a))
		var w := Vector2(sin(b),cos(b))
		_profile("oxide",[v*36,w*36,w*27,v*27],-176,-60,0.0,Basis.IDENTITY,0.9,centre)
	# Flat walls and floor of the loading tray.
	for s in [-1,1]:
		_block("dark",Vector3(s*17,113,-118),Vector3(6,10,117),1.2)
		_block("steel",Vector3(s*15,118,-118),Vector3(2,1.5,117),0.5)
	_block("recess",Vector3(0,73,-118),Vector3(50,14,120))
	for z in [-252,-229,-183,-49,24,187]:
		_band("dark",Vector3(0,85,z),39,10,4)
	_band("steel",Vector3(0,85,198),35,6,6)
	_band("dark",Vector3(0,85,204),32,14,31.9)
	_band("oxide",Vector3(0,77,211),31,14,30.9)
	for i in 6:
		_band("oxide",Vector3(0,85,-289-17*i),34-i,6,7)
	# Offset sight, a fine square notch, windage wheel and elevation scale.
	_outline("dark",[-72,105,-38,105,-38,122,-42,131,-49,131,-49,120,-61,120,-61,131,-68,131,-72,122],-86,-75,1)
	_drum(Vector3(-77,113,-80),9,12,LEFT)
	for x in [-67,-64,-46,-43]:
		_block("steel",Vector3(x,115,-74.8),Vector3(0.85,4,0.5))
	_screw(Vector3(-55,111,-75),4,Basis.IDENTITY,-0.3)
	for z in [-570,-470]:
		_band("dark",Vector3(0,165,z),16,12,4)
		_screw(Vector3(-16,165,z),5,LEFT,0.7)
	_band("dark",Vector3(0,85,-1020),24,22,4)
	for z in [-1237,-1181,-1128]:
		_band("oxide",Vector3(0,85,z),38,8,3)

func heavy_body() -> void:
	_turn("steel",Vector3.ZERO,[Vector3(0.1,-175,0),Vector3(23,-175,-0.55),Vector3(26,-172,0.8),
		Vector3(26,-59,0.02),Vector3(24,-57,0.6),Vector3(24,12,-0.3)],Basis.IDENTITY,28)
	_pad("oxide",Vector3(0,24,-116),9,4,114,1.6,1)
	_band("dark",Vector3(0,0,-165),27,6,3)

func heavy_handle() -> void:
	_band("oxide",Vector3(-36,0,60),15,15,14.9,LEFT)
	_turn("steel",Vector3(-42,0,60),[Vector3(10,-2,0),Vector3(10,4,0.5),Vector3(7,8,0.4),
		Vector3(6,23,0.05),Vector3(9,36,0.55)],LEFT*Basis(Vector3.RIGHT,0.28))
	var centre := Vector3(-90,-12,60)
	_turn("oxide",centre,[Vector3(7,-20,0),Vector3(12,-16,0.7),Vector3(15,-10,0.28),Vector3(17,-2,0.1),
		Vector3(17,7,0.01),Vector3(15,12,0.15),Vector3(11,16,0.72),Vector3(0.1,16,0.03)],LEFT)
	for i in 4:
		_band("dark",centre+Vector3(4-3*i,0,0),17.6,1.7,1.6,LEFT)
	_screw(centre+Vector3(-16,0,0),7,LEFT,0.63)

# Both reflex sights retain their own optical centres, glass and reticles.
# A continuous folded hood leaves the glass open, with a raised edge at the rear.
func _hood(p: Vector3, half: float, height: float, depth: float) -> void:
	var shell := [-half-6,-height,-half-6,height-6,-half+4,height+5,half-4,height+5,
		half+6,height-6,half+6,-height,half,-height,half,height-8,half-7,height,
		-half+7,height,-half,height-8,-half,-height]
	_outline("dark",shell,-depth*0.5,depth*0.5,1.1,Basis.IDENTITY,p)
	_outline("oxide",shell,depth*0.5-6,depth*0.5+1,0.65,Basis.IDENTITY,p)
	for s in [-1,1]:
		_pin("steel",p+Vector3(s*(half+3),-height+6,depth*0.5+1),2)
		_pad("oxide",p+Vector3(s*(half+6),-height+6,0),depth*0.76,18,4,5,1,LEFT)

func feed_cover() -> void:
	_hood(Vector3(0,103,153),23,26,74)
	_pad("dark",Vector3(0,67,220),54,22,7,5,1.4)
	_drum(Vector3(-33,68,190),10,12,LEFT)
	_screw(Vector3(19,67,223.5),4.4,Basis.IDENTITY,-0.6)
	_screw(Vector3(-19,67,223.5),4.4,Basis.IDENTITY,0.75)
	_slot(Vector3(0,67,223.5),21,7,Basis.IDENTITY)
	for s in [-1,1]:
		_pad("oxide",Vector3(s*41,15,174),243,16,5,6,1.5,LEFT)
		for z in [84,195,274]:
			_pin("steel",Vector3(s*43.5,15,z),4.4,LEFT if s>0 else SIDE)
		# Underside guides and feed pawls come into view when the cover lifts.
		_pad("dark",Vector3(s*29,0,157),10,224,5,4,1,UP)
		_pad("steel",Vector3(s*21,-2,145),9,41,6,3,0.7,UP)
	_pad("oxide",Vector3(0,15,309),61,27,15,6,2)
	_pad("dark",Vector3(0,16,316),44,16,5,4,1)
	for x in range(-16,17,4):
		_block("oxide",Vector3(x,16,319),Vector3(1.7,12,1.8),0.45)

func pouch_clips() -> void:
	# The back of the pouch is seen from the shoulder. The top binding
	# and the snap on its overlapping flap follow the pouch in the hand.
	_pad("dark",Vector3(0,60,76),86,12,5,3,1)
	for x in [-30,30]:
		_screw(Vector3(x,60,78.5),4.7,Basis.IDENTITY,x*0.25)
	for z in [-45,45]:
		_pad("dark",Vector3(-50,-30,z),30,26,9,5,1.4,LEFT)
		_slot(Vector3(-55,-30,z),20,11)
		_block("oxide",Vector3(-57,-30,z),Vector3(3,5,27),1)
		_pin("steel",Vector3(-47,57,z),4,LEFT)
		_pad("dark",Vector3(0,75,z),90,22,6,4,1,UP)

func linked_round() -> void:
	_turn("brass",Vector3.ZERO,[Vector3(2.9,-12,0),Vector3(3,-8,0),Vector3(4.45,-5,0),
		Vector3(4.8,21,0),Vector3(4,22,0),Vector3(4,23,0),Vector3(4.85,23,0),
		Vector3(4.85,25,0),Vector3(4.35,25.5,0),Vector3(0.1,25.5,0)],Basis.IDENTITY,14)
	_turn("copper",Vector3.ZERO,[Vector3(0.15,-29,0),Vector3(2.1,-22,0),Vector3(2.85,-16,0),
		Vector3(2.85,-11,0)],Basis.IDENTITY,12)
	_pin("steel",Vector3(0,0,25.5),2)
	for z in [0,15]:
		_band("dark",Vector3(0,0,z),5.7,6,1.45)
	_block("dark",Vector3(0,4.9,7),Vector3(5,1.4,17),0.5)
	_pad("oxide",Vector3(-5.75,0,7),7,5,4,1,0.55,LEFT)

func launcher_frame() -> void:
	_hood(Vector3(0,173,-23),22,24,22)
	_drum(Vector3(-26,144,-24),9,12,LEFT)
	_pad("oxide",Vector3(0,146,7),38,15,16,4,1.3)
	_screw(Vector3(0,146,15),5,Basis.IDENTITY,-0.37)
	_pad("dark",Vector3(0,81,130),89,76,9,16,1.4)
	_pad("oxide",Vector3(0,80,135),67,62,10,16,2)
	_band("dark",Vector3(0,80,147),28,17,9)
	_band("steel",Vector3(0,80,159),24,6,5)
	for s in [-1,1]:
		_screw(Vector3(s*32,105,134.5),5,Basis.IDENTITY,s*0.8)
		_pin("steel",Vector3(s*30,56,134.5),4.5)
		_pad("dark",Vector3(s*49,51,60),93,11,6,4,1,LEFT)
	for z in [176,216,248]:
		_band("oxide",Vector3(0,80,z),21.2,6,2)
	for i in 6:
		_pad("dark",Vector3(-47,79,-330+i*30),17,49,8,7,1.25,LEFT)
		_pad("oxide",Vector3(-51,79,-330+i*30),11,41,4,5,1,LEFT)
	_band("oxide",Vector3(0,75,-384),39,22,6)
	_band("dark",Vector3(0,75,-451),36,14,3)

func cylinder() -> void:
	_band("oxide",Vector3(0,0,57),74,11,4)
	_band("dark",Vector3(0,0,-54),73.6,9,3)
	for i in 4:
		var b := Basis(Vector3.BACK,i*PI/2)
		_band("steel",b.y*44+Vector3(0,0,63),25,2.5,4)
		_pad("dark",b.y*72,28,73,4,8,1.3,b*UP)
		_slot(b.y*74,16,55,b*UP)
		_pin("steel",b.y*74+Vector3(0,0,42),4,b*UP)
		var spoke := b*Basis(Vector3.BACK,PI/4)
		_screw(spoke.y*55+Vector3(0,0,62.5),5, Basis.IDENTITY,i+0.6)

func extractor() -> void:
	_band("dark",Vector3(0,0,66),20,6,19.9)
	_screw(Vector3(0,0,69),11,Basis.IDENTITY,1.0)
	for i in 4:
		var b := Basis(Vector3.BACK,PI/4+i*PI/2)
		_pad("oxide",b.y*26+Vector3(0,0,66),15,31,5,5,1,b)

func launcher_head() -> void:
	_turn("brass",Vector3.ZERO,[Vector3(21,-5,0),Vector3(22.8,-4,0),Vector3(22.8,-1,0),
		Vector3(22,0,0),Vector3(19,0,0),Vector3(18,-0.75,0),Vector3(17,0,0),
		Vector3(8,0,0),Vector3(7,-0.8,0),Vector3(0.1,-0.8,0)],Basis.IDENTITY,32)
	_pin("steel",Vector3(0,0,-0.7),6.5)
	for i in 3:
		var b := Basis(Vector3.BACK,i*TAU/3)
		_pin("brass",b.y*12,1.7)

# The locked action ends at the standing breech. Keep the hinges and the
# fences on the stock, and the shell rims and extractor on the barrel group.
func action() -> void:
	_outline("oxide",[-163,14,-172,32,-170,55,-152,71,-89,71,-89,101,-75,112,18,112,
		43,89,45,26,35,8,-125,8],-49,49,5,LEFT)
	for s in [-1,1]:
		var x: float = s*49
		var out := LEFT if s < 0 else SIDE
		_outline("dark",[-127,47,-116,26,-86,20,-30,20,9,26,30,45,30,63,14,80,-55,84,
			-78,76,-100,68,-123,62],x-3,x+3,1.3,LEFT)
		_outline("oxide",[-119,48,-108,32,-85,25,-30,25,7,31,24,46,24,61,12,74,-54,78,
			-74,70,-100,62,-116,58],x-4.4,x+4.4,1.25,LEFT)
		for z in [-99,-52,7]:
			_screw(Vector3(s*53.4,47,z),6.6,out,z*0.62)
		_band("oxide",Vector3(s*53,70,-150),15,7,14.9,out)
		_screw(Vector3(s*56.5,70,-150),10,out,0.42)
		_band("dark",Vector3(s*26,92,-80),29,16,25)
		_band("steel",Vector3(s*27,85,-89),12,3,8,FRONT)
	_pad("oxide",Vector3(0,116,0),28,86,15,10,2,UP)
	_outline("oxide",[23,118,42,117,63,103,88,84,114,68,111,59,69,57,28,77],-11,11,2,LEFT)
	_pad("dark",Vector3(0,124,10),17,32,6,6,1.2,UP)
	for z in range(0,23,4):
		_block("oxide",Vector3(0,127,z),Vector3(14,1.5,1.6),0.45)
	_screw(Vector3(0,123.5,31),4.2,UP,0.48)
	_screw(Vector3(0,91,79),4.7,UP*Basis(Vector3.RIGHT,-0.64),-0.28)

func top_lever() -> void:
	_outline("oxide",[-10,-5,-9,7,-4,11,7,10,24,6,44,10,53,4,53,-5,46,-13,
		31,-11,17,-6,6,-8,-2,-11],5,17,1.6,UP)
	_pad("dark",Vector3(42,16,2),29,19,8,6,1.2,UP)
	for i in 6:
		_block("oxide",Vector3(32+i*4,20,2),Vector3(2,2,13),0.6)
	_screw(Vector3(0,17,0),7,UP,0.32)

func breech() -> void:
	_outline("oxide",[-49,-15,-34,-26,34,-26,49,-15,52,16,49,30,35,40,-35,40,-49,30,-52,16],-25,65,2.6)
	for s in [-1,1]:
		var p := Vector3(s*27,15,65)
		_band("steel",p,25,3.5,4.5)
		_band("dark",p+Vector3(0,0,-106),27,8,2)
		_pin("steel",Vector3(s*12,-12,65),4)
	for x in [-6,-3,0,3,6]:
		_block("dark",Vector3(x,62,-290),Vector3(1.45,0.9,549),0.35)

func shell_base() -> void:
	_band("brass",Vector3(0,0,68),21.4,6,21.3)
	_band("brass",Vector3(0,0,71),20,1.6,2)
	_pin("steel",Vector3(0,0,71),7.2)

# The guide and spring gate under the blade arm, local to the slit.
func guide() -> void:
	_outline("dark",[-23,-11,23,-11,30,-5,30,9,23,16,-23,16,-30,9,-30,-5],0,87,2)
	_pad("oxide",Vector3(0,0,0),58,21,6,5,1.1)
	_pad("recess",Vector3(0,0,-3),49,15,1.2,5,0.3)
	for side in [-1,1]:
		_pad("oxide",Vector3(side*29,2,52),83,13,6,5,1.1,LEFT)
		for z in [22,75]:
			_screw(Vector3(side*32,2,z),4,LEFT if side<0 else SIDE,side*0.62)

func shutter() -> void:
	_pad("oxide",Vector3(0,0,-4),48,8,3,2,0.65)
	_block("steel",Vector3(0,-3,-5.4),Vector3(38,1.3,0.9),0.3)
