extends Node3D
# Daybreak from his own eyes. A skinned waist and legs in player space,
# wearing the same armour as the story model. Only the boots query the
# world. The camera, capsule, aim and weapon rig are independent of the pose.

const Soldier = preload("res://scripts/soldier.gd")
const Bot = preload("res://scripts/bot.gd")
const Finish = preload("res://scripts/view_finish.gd")
const Armour = preload("res://scripts/player_body.gdshader")

static var _mesh: ArrayMesh
var _sk: Skeleton3D
var _shadows: Array[MeshInstance3D] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _floor_y: Array[float] = [0.0,0.0]
var _up: Array[Vector3] = [Vector3.UP,Vector3.UP]
var _stride := Vector3.ZERO
var _pace := 0.0
var _air := 0.0
var _slide := 0.0
var _phase := 0.0
var _turn := 0.0
var _last_yaw := 0.0
var _lead := 1.0
var _breath := 0.0

func build(player: CharacterBody3D, layer: int) -> void:
	name = "DaybreakBody"
	visible = false
	var b := Soldier.new()
	if not _mesh:
		b.daybreak_legs()
		_details(b)
		var surfaces := b.finish()
		var tx := Bot._rig_textures()
		var mats := {
			"plate": _material(tx.plate,"303237",3.1,0.52,0.34),
			"suit": _material(tx.cloth,"25262a",5.0,0.87,0.0),
			"boot": _material(tx.leather,"242528",4.0,0.67,0.0),
			"rubber": _material(tx.leather,"191a1c",6.0,0.81,0.0),
			"steel": _material(tx.gunmetal,"43464a",3.4,0.43,0.55),
		}
		_mesh = ArrayMesh.new()
		for slot in surfaces:
			var index := _mesh.get_surface_count()
			_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces[slot])
			_mesh.surface_set_material(index,mats[slot])
	_sk = b.skeleton()
	add_child(_sk)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.layers = layer
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sk.add_child(body)
	_ray.collision_mask = 1
	_ray.exclude = [player.get_rid()] as Array[RID]
	# A soft contact under each sole. Only on a surface the boot can reach.
	var patch := QuadMesh.new()
	patch.size = Vector2(0.32,0.54)
	patch.orientation = PlaneMesh.FACE_Y
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_texture = Bot._blob_tex
	shade.albedo_color = Color(0,0,0,0.72)
	patch.material = shade
	for i in 2:
		var shadow := MeshInstance3D.new()
		shadow.mesh = patch
		shadow.layers = layer
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shadows.append(shadow)
		add_child(shadow)

func _material(tx: Dictionary, tint: String, scale_uv: float, rough: float, metal: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Armour
	mat.set_shader_parameter("grain",tx.albedo)
	mat.set_shader_parameter("relief",tx.normal)
	mat.set_shader_parameter("wear",Finish.patina())
	mat.set_shader_parameter("dye",Color(tint))
	mat.set_shader_parameter("scale_uv",scale_uv)
	mat.set_shader_parameter("rough",rough)
	mat.set_shader_parameter("metal",metal)
	return mat

# The belt continues up and back under the eye. The waist ends behind the
# near edge of the view even at full downward pitch.
func _details(b: Soldier) -> void:
	var p := {Soldier.PELVIS:1.0}
	b.body(Soldier.PELVIS)
	b.tube("suit",[Vector3(0,0.835,0.015),Vector3(0,0.91,0),Vector3(0,1.0,0),
		Vector3(0,1.07,0.033),Vector3(0,1.2,0.112),Vector3(0,1.38,0.254)],
		[Vector2(0.078,0.077),Vector2(0.163,0.11),Vector2(0.178,0.113),
		Vector2(0.164,0.106),Vector2(0.172,0.117),Vector2(0.19,0.13)],
		Vector3.FORWARD,[p,p,p,p,p,p],2.5,true,true,20)
	b.band("boot",Vector3(0,0.957,0),Vector3.UP,Vector2(0.19,0.128),0.06,Vector3.FORWARD,p,2.7)
	b.rbox("steel",Vector3(0.089,0.05,0.032),Vector3(0,0.954,-0.139),Vector3.ZERO,5.0)
	b.rbox("rubber",Vector3(0.053,0.021,0.009),Vector3(0,0.954,-0.156),Vector3.ZERO,5.0)
	# Curved front lames overlapping from above, rolled over at the lip.
	for i in 4:
		var t := i*0.066
		var centre := Vector3(0,1.044+t,0.039+t*0.64)
		var axis := Vector3(0,1,0.64)
		var r := Vector2(0.174+0.03*t,0.131)
		b.tube("plate",[centre-axis*0.041,centre-axis*0.035,centre-axis*0.026,centre+axis*0.032,centre+axis*0.043],
			[r*0.91,r*0.986,r,r*0.941,r*0.91],Vector3.FORWARD,[p,p,p,p,p],3.3,false,false,24)
		# The centre rib and flush fasteners follow the curve of each plate.
		var face := Vector3(0,0.64,-1).normalized()
		b.rbox("plate",Vector3(0.034,0.074,0.018),centre+face*0.127,Vector3(28,0,0),3.2)
		for s: float in [-1.0,1.0]:
			var pin := centre+Vector3(s*0.115,0,0)+face*0.117-axis*0.019
			b.cyl("rubber",0.012,0.012,0.016,pin,Vector3(-57,0,0))
			b.cyl("steel",0.007,0.007,0.018,pin,Vector3(-57,0,0))
	for signum: float in [-1.0,1.0]:
		var x := 0.095*signum
		var th := Soldier.THIGH_R if signum>0 else Soldier.THIGH_L
		var sh := th+1
		var ft := th+2
		b.body(Soldier.PELVIS)
		b.rbox("boot",Vector3(0.025,0.074,0.033),Vector3(x,0.955,-0.114),Vector3(0,-signum*22,0),4.0)
		b.rbox("plate",Vector3(0.048,0.123,0.155),Vector3(signum*0.18,0.919,0),Vector3(0,0,signum*7),3.6)
		# Thigh plate binding, strap keepers, overlapping floating knee guard.
		b.body(th)
		b.band("rubber",Vector3(x,0.798,0),Vector3.UP,Vector2(0.098,0.106),0.032,Vector3.FORWARD,{th:1.0},2.6)
		b.band("boot",Vector3(x,0.64,-0.006),Vector3.UP,Vector2(0.084,0.09),0.027,Vector3.FORWARD,{th:1.0},2.6)
		b.rbox("steel",Vector3(0.039,0.048,0.027),Vector3(x+signum*0.075,0.798,-0.068),Vector3(0,-signum*42,0),4.5)
		b.rbox("rubber",Vector3(0.13,0.104,0.085),Vector3(x,0.55,-0.046),Vector3.ZERO,2.8,{th:0.62,sh:0.38})
		# Keep the neoprene under the knee cop round at full flexion, when
		# the weighted cloth between the two bones folds down to a crease.
		b.ball("rubber",0.069,Vector3(x,0.512,-0.014))
		b.rbox("plate",Vector3(0.119,0.066,0.052),Vector3(x,0.571,-0.071),Vector3(9,0,0),3.5,{th:0.73,sh:0.27})
		b.body(sh)
		for s: float in [-1.0,1.0]:
			b.cyl("rubber",0.019,0.019,0.011,Vector3(x+s*0.074,0.516,-0.027),Vector3(0,0,90))
			b.cyl("steel",0.012,0.012,0.014,Vector3(x+s*0.076,0.516,-0.027),Vector3(0,0,90))
			b.cyl("rubber",0.005,0.005,0.004,Vector3(x+s*0.037,0.533,-0.097),Vector3(90,0,0))
		b.band("boot",Vector3(x,0.29,0.008),Vector3.UP,Vector2(0.069,0.078),0.025,Vector3.FORWARD,{sh:1.0})
		b.body(ft)
		for i in 3:
			b.rbox("rubber",Vector3(0.091,0.009,0.009),Vector3(x,0.123-i*0.005,-0.085-i*0.021),Vector3(-12,0,0),3.0)
		for i in 6:
			b.rbox("rubber",Vector3(0.124,0.021,0.028),Vector3(x,0.013,0.061-i*0.048),Vector3.ZERO,5.0)

# Shared by the step sound, the camera, the weapon and the legs. Above
# jogging speed gain ground by lengthening the stride more than the cadence.
static func stride_rate(speed: float, bob: float) -> float:
	var rate := 4.0+0.7*minf(speed,10.0)+0.32*clampf(speed-10.0,0.0,10.0)
	return rate*(1.0+0.019*sin(bob*0.5)+0.012*cos(bob))

# Fore/aft travel in half strides, sole lift in metres, and pitch in radians.
# Contact starts at the audible strike. Sweep back at ground speed, push
# off the toe and fold the heel high behind. The knee leads recovery, then
# the lower leg reaches past the hip and pulls back to meet the ground.
static func _cycle(phase: float, contact: float, drive: float) -> Vector3:
	var push := lerpf(0.38,0.91,drive)
	if phase<contact:
		var t := phase/contact
		var toe := 0.16*(1.0-smoothstep(0.0,0.31,t))-push*smoothstep(0.57,1.0,t)
		return Vector3(1.0-2.0*t,0.0,toe)
	var u := inverse_lerp(contact,1.0,phase)
	var recovery := smoothstep(0.115,0.86,u)
	var sweep := 1.0+(0.32*drive+0.09)*(1.0-pow(1.0-clampf(u/0.115,0.0,1.0),3.0))
	var extend := 1.0+(0.16*drive+0.06)*(1.0-pow(clampf((u-0.86)/0.14,0.0,1.0),3.0))
	var pitch := lerpf(-push,0.28,smoothstep(0.32,0.84,u))-0.12*smoothstep(0.86,1.0,u)
	var lift := lerpf(0.091,0.302,drive)*sin(PI*u)*(1.0-0.28*sin(PI*2.0*u))
	return Vector3(lerpf(-sweep,extend,recovery),lift,pitch)

func pose(delta: float, player: CharacterBody3D, grounded: bool, dip: float,
		bob: float, crouch: float, sliding: bool) -> void:
	var reset := not visible
	visible = true
	var speed := player.basis.inverse()*player.velocity
	speed.y = 0.0
	var pace := speed.length()
	var running := grounded and not sliding and pace>0.6
	var response := 1.0 if reset else 1.0-exp(-17.0*delta)
	var turn := 0.0 if reset else angle_difference(_last_yaw,player.rotation.y)
	_last_yaw = player.rotation.y
	_turn = 0.0 if reset else clampf((_turn-turn)*exp(-8.0*delta),-0.55,0.55)
	if running:
		_phase = fposmod(bob/TAU,1.0)
		_lead = 1.0 if _phase>0.5 else -1.0
		_pace = lerpf(_pace,pace,response)
	# Keep the last stride shape while settling. Switching straight to the
	# walking contact time on a sudden stop would snap a raised boot back.
	var drive := smoothstep(3.0,16.5,_pace)
	var reach := lerpf(0.205,0.404,drive)
	var step := speed.normalized()*smoothstep(0.55,3.5,pace) if running else Vector3.ZERO
	var transition := 1.0-exp(-10.0*delta) if sliding and not reset else response
	_stride = _stride.lerp(step,transition)
	_air = lerpf(_air,0.0 if grounded else 1.0,response)
	_slide = lerpf(_slide,1.0 if sliding else 0.0,transition)
	_breath += delta*2.4
	var weight := _stride.length()
	var effort := weight*(0.42+0.58*drive)
	# At speed both feet leave the ground. A full stride is two steps.
	var contact := clampf(2.0*reach*stride_rate(_pace,bob)/(TAU*maxf(_pace,0.5)),0.084,0.46)
	var a := TAU*_phase
	var sway := cos(a-0.58)*effort
	var load := cos(2.0*a-0.95)*effort
	var y := lerpf(0.802,0.49,crouch)-0.031*effort+dip*0.6
	y += 0.004*sin(_breath)-0.036*load
	# Keep the belt behind the eyes as the player leans over a stride.
	# The thighs can swing into view without the torso crowding the gun.
	var hips := Vector3(0.033*sway,lerpf(y,0.235,_slide),lerpf(0.473-0.041*effort,0.333,crouch))
	var yaw := _turn*0.66+0.18*cos(a+0.72)*effort
	var belt := Basis.from_euler(Vector3(0.25,yaw,-0.069*sway))
	_sk.set_bone_pose_position(Soldier.PELVIS,hips)
	_sk.set_bone_pose_rotation(Soldier.PELVIS,belt.get_rotation_quaternion())
	for i in 2:
		var signum := 1.0 if i==0 else -1.0
		var th := Soldier.THIGH_R if i==0 else Soldier.THIGH_L
		var hip: Vector3 = hips+belt*(Soldier.OFFSET[th] as Vector3)
		var phase := fposmod(_phase+0.5*i,1.0)
		var stride := _cycle(phase,contact,drive)
		var foot := Vector3(signum*(0.17+crouch*0.014),0.0,0.056+signum*0.055)
		var track := Vector3(signum*(0.152-0.047*drive),0,hips.z-0.052+signum*0.017)
		foot = foot.lerp(track,weight)+_stride*reach*stride.x
		foot.x = signum*clampf(foot.x*signum,0.069,0.52)
		var toe := stride.z*weight
		var sole := 0.2 if toe<0.0 else 0.09
		foot.y = weight*stride.y+maxf(0.0,sole*absf(sin(toe))-Soldier.ANKLE*(1.0-cos(toe)))
		if _air>0.001:
			var knee := smoothstep(-6.0,7.0,player.velocity.y)
			var ahead := _lead==signum
			var tuck := Vector3(signum*0.184,0.036,signum*0.09)
			tuck += Vector3(0.0,0.24,-0.19)*knee if ahead else Vector3(0,0.115,0.27)*knee
			foot = foot.lerp(tuck,_air)
			toe = lerpf(toe,-0.16-(0.08 if ahead else 0.49)*knee,_air)
		foot = foot.lerp(Vector3(signum*0.16,0.035,-0.453+0.05*signum),_slide)
		toe = lerpf(toe,0.94+0.1*signum,_slide)
		foot = Basis(Vector3.UP,_turn)*foot
		_leg(i,th,signum,hip,belt,foot,toe,crouch,grounded,response)

func _leg(i: int, th: int, side: float, hip: Vector3, belt: Basis, foot: Vector3, toe: float,
		crouch: float, grounded: bool, response: float) -> void:
	var height := 0.0
	var normal := Vector3.UP
	var contact := false
	if grounded:
		var at := to_global(Vector3(foot.x,0.0,foot.z))
		_ray.from = at+Vector3.UP*0.56
		_ray.to = at+Vector3.DOWN*0.55
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty() and hit.normal.y>0.65:
			height = clampf(hit.position.y-at.y,-0.46,0.44)
			normal = global_basis.inverse()*hit.normal
			contact = true
	_floor_y[i] = lerpf(_floor_y[i],height,response)
	_up[i] = _up[i].lerp(normal,response).normalized()
	var floor_basis := Basis(Quaternion(Vector3.UP,_up[i]))*Basis(Vector3.UP,_turn-side*(0.14+0.19*crouch))
	var ankle := foot+Vector3.UP*_floor_y[i]+floor_basis.y*Soldier.ANKLE
	var pole := belt*Vector3(side*(0.13+0.095*crouch),_slide*0.86,-1)
	var ik := Bot._two_bone(hip,ankle,Soldier.THIGH,Soldier.SHIN,pole,true)
	var thigh: Basis = ik[0]
	var shin: Basis = ik[1]
	var boot := floor_basis*Basis(Vector3.RIGHT,toe)
	_sk.set_bone_pose_rotation(th,(belt.inverse()*thigh).get_rotation_quaternion())
	_sk.set_bone_pose_rotation(th+1,(thigh.inverse()*shin).get_rotation_quaternion())
	_sk.set_bone_pose_rotation(th+2,(shin.inverse()*boot).get_rotation_quaternion())
	var shadow := _shadows[i]
	shadow.visible = contact and hip.distance_to(ankle)<0.91
	if shadow.visible:
		shadow.transform = Transform3D(floor_basis,Vector3(foot.x,height,foot.z)+floor_basis*Vector3(0,0.012,-0.045))
		shadow.transparency = smoothstep(0.0,0.21,foot.y)
