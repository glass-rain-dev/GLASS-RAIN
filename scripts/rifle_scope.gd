extends "res://scripts/view_parts.gd"
# Compact fixed-power prism scope. The bore flares towards the objective,
# leaving a clear cone from the eye through the front of the hood.
const Glass = preload("res://scripts/rifle_glass.gdshader")
const EYE_RADIUS := 32.0
const LENS_Z := 0.052

func install(mount: Node3D, materials: Dictionary) -> ShaderMaterial:
	var body := fit(mount, housing, materials)
	body.set_instance_shader_parameter("ocular", Vector2(LENS_Z, EYE_RADIUS * 0.001))
	var lens := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * (EYE_RADIUS * 0.002)
	var glass := ShaderMaterial.new()
	glass.shader = Glass
	disc.material = glass
	lens.mesh = disc
	lens.position.z = LENS_Z
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(lens)
	return glass

func housing() -> void:
	# Cast housing, with a flared sun hood and a short ocular neck.
	_turn("oxide",Vector3.ZERO,[Vector3(52,-109,0),Vector3(56,-109,0.15),
		Vector3(57,-108,0.82),Vector3(57,-88,0.04),Vector3(56,-86,0.61),
		Vector3(54,-85,0.16),Vector3(47,-46,0.07),Vector3(46,-41,0.39),
		Vector3(46,9,0.06),Vector3(44,15,0.63),Vector3(39,21,0.29),
		Vector3(37,21,-0.3),Vector3(37,35,-0.06)],Basis.IDENTITY,64)
	# Annular baffles cut the internal reflection at grazing angles.
	_turn("bore",Vector3.ZERO,[Vector3(EYE_RADIUS,52,0),Vector3(35,28,0),
		Vector3(37,26,0),Vector3(37,13,0),Vector3(39,12,0),Vector3(39,0,0),
		Vector3(41,-2,0),Vector3(43,-29,0),Vector3(44,-35,0),
		Vector3(49.5,-88,0),Vector3(52,-109,0)],Basis.IDENTITY,80)
	_turn("dark",Vector3.ZERO,[Vector3(37,23,0),Vector3(39,24,0.45),
		Vector3(39.5,26,0.21),Vector3(39.5,32,0.08),Vector3(37,33,0.65),
		Vector3(37,35,-0.4),Vector3(39,36,0.4),Vector3(39,44,0.14)],Basis.IDENTITY,64)
	# Soft rolled eyecup and inset retaining ring.
	_turn("rubber",Vector3.ZERO,[Vector3(39,38,0),Vector3(40.5,39,0.32),
		Vector3(41,41,0.09),Vector3(41,54,0.04),Vector3(42,55,0.16),
		Vector3(42,59,0.04),Vector3(41.5,60,0.24),Vector3(40,61,0.35),
		Vector3(38,61,0.1),Vector3(36,60,0.16),Vector3(35,57,0.1),
		Vector3(35,54,-0.29)],Basis.IDENTITY,80)
	_turn("dark",Vector3.ZERO,[Vector3(35.1,54,0),Vector3(34.7,54.6,0.41),
		Vector3(32.6,54.6,0.05),Vector3(EYE_RADIUS,54,0.53),
		Vector3(EYE_RADIUS,51.9,-0.6)],Basis.IDENTITY,80)
	for s in [-1,1]:
		_block("bore",Vector3(s*33.65,0,54.61),Vector3(2.14,3.35,0.2))
	_base()
	_adjuster(UP)
	_adjuster(SIDE)
	# The flat on the left of the prism housing carries the retaining screw.
	_profile("oxide",[Vector2(-25,-50),Vector2(9,-50),Vector2(17,-40),Vector2(17,-12),
		Vector2(8,3),Vector2(-18,6),Vector2(-32,-13)],-49.6,-45.8,1.28,SIDE)
	_turn("dark",Vector3(-49.5,1,-29),[Vector3(10,0,0),Vector3(9.5,1.35,0.6),
		Vector3(8,1.35,0.12),Vector3(7.4,0.48,-0.6),Vector3(0.01,0.48,-0.4)],Basis(Vector3.UP,-PI/2))
	_pin("oxide",Vector3(-49.9,1,-29),6.3,Basis(Vector3.UP,-PI/2))
	_block("bore",Vector3(-50.8,1,-29),Vector3(0.32,1.63,8.6),0.12,Basis(Vector3.RIGHT,0.42))
	# Raised channel over the sloping bell with a protective spine.
	_profile("oxide",[Vector2(53,-92),Vector2(60,-92),Vector2(61,-84),
		Vector2(56,-49),Vector2(50,-36),Vector2(46,-35),Vector2(47,-56)],-7,7,1.45,SIDE)
	_block("dark",Vector3(0,58.8,-68),Vector3(6,4.6,44),1.6,Basis(Vector3.RIGHT,0.143))

func _base() -> void:
	# Dovetail clamp wraps the teeth on the flat-top receiver.
	_profile("dark",[Vector2(-23,-69),Vector2(-18,-69),Vector2(-15,-64),
		Vector2(15,-64),Vector2(18,-69),Vector2(23,-69),Vector2(23,-56),
		Vector2(18,-52),Vector2(-18,-52),Vector2(-23,-56)],-83,33,1.1)
	_profile("oxide",[Vector2(-55,-81),Vector2(-50,-78),Vector2(-47,-55),
		Vector2(-42,9),Vector2(-54,30)],-16,16,1.6,SIDE)
	for s: float in [-1,1]:
		var axis := Basis(Vector3.UP,s*PI*0.5)
		# Broad cheeks blend the foot into the casting.
		_profile("oxide",[Vector2(-55,-68),Vector2(-48,-74),Vector2(-46,-54),
			Vector2(-43,-35),Vector2(-38,0),Vector2(-54,23)],s*20-7,s*20+7,1.8,SIDE)
		for z in [-57,10]:
			var p := Vector3(s*22,-60,z)
			_turn("oxide",p,[Vector3(8,0,0),Vector3(8,3,0.16),Vector3(7.5,4,0.6),
				Vector3(6,4,-0.32)],axis)
			_turn("steel",p,[Vector3(6,3,0),Vector3(6,7,0.13),Vector3(5,8,0.95),
				Vector3(0.01,8,0.09)],axis,6)
			_block("bore",p+axis.z*8,Vector3(8.6,1.8,0.3),0.1,axis)
		_pin("dark",Vector3(s*27,-49,-42),3.5,axis)

func _adjuster(axis: Basis) -> void:
	var p := Vector3(0,0,-14)
	_turn("oxide",p,[Vector3(19,42.5,0),Vector3(19,47,0.18),Vector3(17,49,0.64),
		Vector3(14,49,0.02),Vector3(14,53,-0.45)],axis,36)
	_turn("dark",p,[Vector3(14,51,0),Vector3(16,51,0.23),Vector3(16,53,0.57),
		Vector3(15.4,54,-0.07),Vector3(15.4,62,0.11),Vector3(14,63.5,0.62),
		Vector3(12,63.5,0.14),Vector3(11,62.6,-0.22),Vector3(0.01,62.6,0)],axis,36)
	for i in 24:
		var orient := axis * Basis(Vector3.BACK,TAU*i/24)
		_block("dark",p+orient*Vector3(15.65,0,57.5),Vector3(1.4,2.4,8.5),0.39,orient)
